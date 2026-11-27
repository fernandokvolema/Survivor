extends GutTest
## Testes do autoload GameState e do SaveSystem — Etapa 0 do roadmap.


func before_each() -> void:
	GameState.is_alive = true
	GameState.xp = 0
	GameState.level = 1
	GameState.current_day = 1


func test_load_all_data() -> void:
	GameState.load_all_data()
	assert_gt(GameState.items.size(), 0, "itens devem carregar")
	assert_gt(GameState.recipes.size(), 0, "receitas devem carregar")
	assert_gt(GameState.enemies.size(), 0, "inimigos devem carregar")
	assert_gt(GameState.waves.size(), 0, "ondas devem carregar")
	assert_gt(GameState.building_pieces.size(), 0, "peças devem carregar")
	assert_gt(GameState.biomes.size(), 0, "biomas devem carregar")


func test_getters() -> void:
	GameState.load_all_data()
	assert_gt(GameState.get_item("wood").size(), 0, "get_item(wood)")
	assert_gt(GameState.get_enemy("slime").size(), 0, "get_enemy(slime)")
	assert_gt(GameState.get_building_piece("wall_wood").size(), 0, "get_building_piece(wall_wood)")
	assert_eq(GameState.get_item("id_inexistente").size(), 0, "id desconhecido retorna vazio")


func test_recipes_by_station() -> void:
	GameState.load_all_data()
	var free_recipes: Array = GameState.get_recipes_for(null)
	var forge_recipes: Array = GameState.get_recipes_for("forge")
	assert_gt(free_recipes.size(), 0, "deve haver receitas sem estação")
	assert_gt(forge_recipes.size(), 0, "deve haver receitas de forja")
	for recipe: Dictionary in forge_recipes:
		assert_eq(str(recipe.get("station", "")), "forge", "filtro por estação incorreto")


func test_add_xp_levels_up() -> void:
	# Lambdas capturam primitivos por valor: usar Dictionary (referência) como caixa.
	var seen := {"leveled": false}
	var on_leveled := func(_new_level: int) -> void:
		seen["leveled"] = true
	EventBus.leveled_up.connect(on_leveled)
	GameState.add_xp(GameState.xp_for_next_level())
	EventBus.leveled_up.disconnect(on_leveled)
	assert_true(seen["leveled"], "ganhar XP suficiente deve subir de nível")
	assert_eq(GameState.level, 2, "nível deve ser 2 após primeiro level up")


func test_kill_player_ends_run() -> void:
	var seen := {"ended": false}
	var on_ended := func(victory: bool, _day: int) -> void:
		seen["ended"] = not victory
	EventBus.run_ended.connect(on_ended)
	GameState.kill_player()
	EventBus.run_ended.disconnect(on_ended)
	assert_false(GameState.is_alive, "jogador deve morrer")
	assert_eq(GameState.phase, GameState.Phase.GAME_OVER, "fase deve ser GAME_OVER")
	assert_true(seen["ended"], "run_ended deve emitir com derrota")


func test_save_and_load_roundtrip() -> void:
	SaveSystem.clear_save()
	assert_false(SaveSystem.has_save(), "não deve haver save após clear")

	GameState.current_day = 3
	GameState.xp = 120
	GameState.level = 4
	var ok := SaveSystem.save_run({"inventory": {"wood": 10}, "base": {"pieces": 5}})
	assert_true(ok, "save_run deve retornar true")
	assert_true(SaveSystem.has_save(), "arquivo de save deve existir")

	var data: Dictionary = SaveSystem.load_run()
	assert_eq(int(data.get("day", -1)), 3, "day deve persistir")
	assert_eq(int(data.get("xp", -1)), 120, "xp deve persistir")
	assert_eq(int(data.get("level", -1)), 4, "level deve persistir")
	var inventory: Dictionary = data.get("inventory", {})
	assert_eq(int(inventory.get("wood", -1)), 10, "inventário deve persistir")

	SaveSystem.clear_save()
	assert_false(SaveSystem.has_save(), "clear_save deve remover o arquivo")
