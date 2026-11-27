extends Node
## SaveSystem — persistência da run em user://run_save.json (GDD §4 e §13 etapa 13).

const SAVE_PATH := "user://run_save.json"


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_run(extra: Dictionary = {}) -> bool:
	var payload := {
		"version": 1,
		"timestamp": Time.get_unix_time_from_system(),
		"day": GameState.current_day,
		"phase": GameState.phase,
		"xp": GameState.xp,
		"level": GameState.level,
		"is_alive": GameState.is_alive,
		"inventory": extra.get("inventory", {}),
		"base": extra.get("base", {}),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: não foi possível gravar %s (erro %d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	return true


func load_run() -> Dictionary:
	if not has_save():
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("SaveSystem: falha ao abrir %s" % SAVE_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}


func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
