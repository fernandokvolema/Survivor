extends Node
## GameState — estado global da run.
## Regras: números de balanceamento SEMPRE vêm de data/*.json (GDD §12.3).

enum Phase { DAY, NIGHT_WARNING, NIGHT, BOSS, GAME_OVER }

const DATA := {
	"items": "res://data/items.json",
	"recipes": "res://data/recipes.json",
	"enemies": "res://data/enemies.json",
	"waves": "res://data/waves.json",
	"building_pieces": "res://data/building_pieces.json",
	"biomes": "res://data/biomes.json",
	"player": "res://data/player.json",
}

# Dados carregados do data/
var items: Dictionary = {}
var recipes: Array = []
var enemies: Dictionary = {}
var waves: Dictionary = {}
var building_pieces: Dictionary = {}
var biomes: Dictionary = {}
var player_config: Dictionary = {}

# Estado da run
var current_day: int = 1
var phase: Phase = Phase.DAY
var time_of_day: float = 0.0 ## 0.0 = amanhecer, 1.0 = fim da noite
var xp: int = 0
var level: int = 1
var is_alive: bool = true
var is_sealed_base: bool = false


func _ready() -> void:
	load_all_data()


func load_all_data() -> void:
	items = {}
	for entry: Dictionary in _load_json_array(DATA["items"]):
		items[str(entry.get("id", ""))] = entry
	recipes = _load_json_array(DATA["recipes"])
	enemies = {}
	for entry: Dictionary in _load_json_array(DATA["enemies"]):
		enemies[str(entry.get("id", ""))] = entry
	waves = _load_json_dict(DATA["waves"])
	building_pieces = {}
	for entry: Dictionary in _load_json_array(DATA["building_pieces"]):
		building_pieces[str(entry.get("id", ""))] = entry
	biomes = _load_json_dict(DATA["biomes"])
	player_config = _load_json_dict(DATA["player"])


func get_player_config() -> Dictionary:
	return player_config


func get_item(item_id: String) -> Dictionary:
	return items.get(item_id, {})


func get_enemy(enemy_id: String) -> Dictionary:
	return enemies.get(enemy_id, {})


func get_building_piece(piece_id: String) -> Dictionary:
	return building_pieces.get(piece_id, {})


func get_recipes_for(station: Variant) -> Array:
	## station: null (crafting livre) ou id de estação ("campfire", "workbench", "forge")
	var result: Array = []
	for recipe: Dictionary in recipes:
		if recipe.get("station", null) == station:
			result.append(recipe)
	return result


func start_run() -> void:
	current_day = 1
	phase = Phase.DAY
	time_of_day = 0.0
	xp = 0
	level = 1
	is_alive = true
	is_sealed_base = false
	EventBus.run_started.emit()
	EventBus.day_started.emit(current_day)


func advance_day() -> void:
	current_day += 1
	phase = Phase.DAY
	time_of_day = 0.0
	EventBus.day_started.emit(current_day)


func add_xp(amount: int) -> void:
	if not is_alive or amount <= 0:
		return
	xp += amount
	EventBus.xp_gained.emit(amount)
	while xp >= xp_for_next_level():
		xp -= xp_for_next_level()
		level += 1
		EventBus.leveled_up.emit(level)


func xp_for_next_level() -> int:
	## Fórmula simples de referência; ajustar via data/ quando existir tabela de níveis.
	return 50 + (level - 1) * 25


func kill_player() -> void:
	if not is_alive:
		return
	is_alive = false
	phase = Phase.GAME_OVER
	EventBus.player_died.emit()
	EventBus.run_ended.emit(false, current_day)


func _load_json_array(path: String) -> Array:
	var parsed: Variant = _parse_json(path)
	return parsed if parsed is Array else []


func _load_json_dict(path: String) -> Dictionary:
	var parsed: Variant = _parse_json(path)
	return parsed if parsed is Dictionary else {}


func _parse_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("GameState: falha ao abrir %s (erro %d)" % [path, FileAccess.get_open_error()])
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed == null:
		push_error("GameState: JSON inválido em %s" % path)
	return parsed
