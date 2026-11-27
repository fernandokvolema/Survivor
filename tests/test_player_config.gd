extends GutTest
## Validação de data/player.json e do carregamento em GameState — Etapa 1 (GDD §5).


func before_each() -> void:
	GameState.load_all_data()


func test_player_json_has_required_fields() -> void:
	var file := FileAccess.open("res://data/player.json", FileAccess.READ)
	assert_not_null(file, "data/player.json deve existir")
	var cfg: Variant = JSON.parse_string(file.get_as_text())
	assert_typeof(cfg, TYPE_DICTIONARY, "player.json deve ser um objeto")
	for key: String in ["health", "health_max", "stamina", "stamina_max", "move_speed",
			"jump_velocity", "gravity", "stamina_drain_per_second", "stamina_regen_per_second",
			"mouse_sensitivity"]:
		assert_true(cfg.has(key), "player.json sem campo %s" % key)
		assert_gt(float(cfg[key]), 0.0, "%s deve ser > 0" % key)
	var cam: Dictionary = cfg.get("camera", {})
	assert_gt(cam.size(), 0, "player.json sem bloco camera")
	for key: String in ["arm_length", "shoulder_offset", "pitch_min", "pitch_max"]:
		assert_true(cam.has(key), "camera sem campo %s" % key)


func test_move_speed_matches_gdd() -> void:
	## GDD §5: velocidade de movimento inicial 5 m/s, corrida usa sprint_speed.
	var cfg: Dictionary = GameState.get_player_config()
	assert_eq(float(cfg.get("move_speed", 0)), 5.0, "move_speed inicial deve ser 5 (GDD §5)")
	assert_eq(float(cfg.get("stamina", 0)), 100.0, "stamina inicial deve ser 100 (GDD §5)")
	assert_gt(float(cfg.get("sprint_speed", 0)), float(cfg.get("move_speed", 0)),
		"sprint deve ser mais rápido que a caminhada")


func test_game_state_loads_player_config() -> void:
	assert_gt(GameState.get_player_config().size(), 0, "GameState deve carregar player.json")
