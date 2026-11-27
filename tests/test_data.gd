extends GutTest
## Sanidade dos dados em data/*.json (GDD §16) — Etapa 0 do roadmap.


func _load_array(path: String) -> Array:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		fail_test("não foi possível abrir %s" % path)
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Array):
		fail_test("%s não contém um array JSON" % path)
		return []
	return parsed


func _load_dict(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		fail_test("não foi possível abrir %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		fail_test("%s não contém um objeto JSON" % path)
		return {}
	return parsed


func _item_ids() -> Dictionary:
	var ids := {}
	for item: Dictionary in _load_array("res://data/items.json"):
		ids[str(item.get("id", ""))] = true
	return ids


func test_items_are_valid() -> void:
	var items: Array = _load_array("res://data/items.json")
	assert_gt(items.size(), 0, "items.json não pode estar vazio")
	var seen := {}
	for item: Dictionary in items:
		var id: String = str(item.get("id", ""))
		assert_ne(id, "", "item sem id: %s" % str(item))
		assert_false(seen.has(id), "id duplicado em items.json: %s" % id)
		seen[id] = true
		assert_has(item, "name", "item %s sem name" % id)
		assert_has(item, "stack", "item %s sem stack" % id)
		assert_has(item, "category", "item %s sem category" % id)
		assert_gt(int(item.get("stack", 0)), 0, "stack inválido em %s" % id)


func test_recipes_reference_valid_items() -> void:
	var ids := _item_ids()
	var recipes: Array = _load_array("res://data/recipes.json")
	assert_gt(recipes.size(), 0, "recipes.json não pode estar vazio")
	var seen := {}
	for recipe: Dictionary in recipes:
		var id: String = str(recipe.get("id", ""))
		assert_false(seen.has(id), "id duplicado em recipes.json: %s" % id)
		seen[id] = true

		var output: String = str(recipe.get("output", ""))
		assert_true(ids.has(output), "output de %s não existe em items.json: %s" % [id, output])
		assert_gt(int(recipe.get("output_count", 0)), 0, "output_count inválido em %s" % id)

		var inputs: Dictionary = recipe.get("inputs", {})
		assert_gt(inputs.size(), 0, "receita %s sem inputs" % id)
		for input_id: String in inputs:
			assert_true(ids.has(input_id), "input de %s não existe em items.json: %s" % [id, input_id])
			assert_gt(float(inputs[input_id]), 0.0, "quantidade inválida de %s em %s" % [input_id, id])

		var station: Variant = recipe.get("station", null)
		if station != null:
			assert_true(ids.has(str(station)), "estação de %s não existe em items.json: %s" % [id, str(station)])


func test_enemies_are_valid() -> void:
	var ids := _item_ids()
	var enemies: Array = _load_array("res://data/enemies.json")
	assert_gt(enemies.size(), 0, "enemies.json não pode estar vazio")
	var seen := {}
	for enemy: Dictionary in enemies:
		var id: String = str(enemy.get("id", ""))
		assert_false(seen.has(id), "id duplicado em enemies.json: %s" % id)
		seen[id] = true
		assert_gt(float(enemy.get("hp", 0)), 0.0, "hp inválido em %s" % id)
		assert_gt(float(enemy.get("damage", 0)), 0.0, "damage inválido em %s" % id)
		assert_gt(float(enemy.get("speed", 0)), 0.0, "speed inválido em %s" % id)
		assert_between(int(enemy.get("min_day", 1)), 1, 10, "min_day fora de 1..10 em %s" % id)
		for drop: Dictionary in enemy.get("drops", []):
			var drop_id: String = str(drop.get("item", ""))
			assert_true(ids.has(drop_id), "drop de %s não existe em items.json: %s" % [id, drop_id])
			assert_between(float(drop.get("chance", 0)), 0.0, 1.0, "chance inválida (%s) em %s" % [drop_id, id])


func test_waves_cover_days_1_to_10() -> void:
	var waves := _load_dict("res://data/waves.json")
	var enemies := _item_ids_from("res://data/enemies.json")
	var days: Array = waves.get("days", [])
	assert_eq(days.size(), 10, "waves.json deve ter 10 dias")
	var index := 1
	for day_entry: Dictionary in days:
		assert_eq(int(day_entry.get("day", -1)), index, "dias fora de sequência em waves.json")
		index += 1
		var weights: Dictionary = day_entry.get("weights", {})
		assert_gt(weights.size(), 0, "dia %d sem pesos de spawn" % int(day_entry.get("day", 0)))
		for enemy_id: String in weights:
			assert_true(enemies.has(enemy_id), "inimigo %s do dia %d não existe em enemies.json" % [enemy_id, int(day_entry.get("day", 0))])
		if day_entry.has("boss"):
			assert_true(enemies.has(str(day_entry["boss"])), "boss do dia %d não existe em enemies.json" % index)

	var cycle: Dictionary = waves.get("cycle", {})
	assert_gt(float(cycle.get("day_seconds", 0)), 0.0, "cycle.day_seconds inválido")
	assert_gt(float(cycle.get("night_seconds", 0)), 0.0, "cycle.night_seconds inválido")
	assert_eq(int(cycle.get("days_to_win", 0)), 10, "cycle.days_to_win deve ser 10")

	var spawn: Dictionary = waves.get("spawn", {})
	assert_gt(int(spawn.get("max_simultaneous", 0)), 0, "spawn.max_simultaneous inválido")


func test_building_pieces_reference_items() -> void:
	var ids := _item_ids()
	var pieces: Array = _load_array("res://data/building_pieces.json")
	assert_gt(pieces.size(), 0, "building_pieces.json não pode estar vazio")
	for piece: Dictionary in pieces:
		var id: String = str(piece.get("id", ""))
		assert_true(ids.has(id), "peça %s não existe em items.json" % id)
		assert_gt(float(piece.get("hp", 0)), 0.0, "hp inválido em %s" % id)
		assert_ne(str(piece.get("support", "")), "", "peça %s sem regra de suporte" % id)
		var cost: Dictionary = piece.get("cost", {})
		assert_gt(cost.size(), 0, "peça %s sem custo" % id)
		for material: String in cost:
			assert_true(ids.has(material), "material %s do custo de %s não existe em items.json" % [material, id])
		var cell: Array = piece.get("cell", [])
		assert_eq(cell.size(), 3, "cell de %s deve ter 3 dimensões" % id)
		for axis: float in cell:
			assert_gt(axis, 0.0, "dimensão inválida em cell de %s" % id)


func test_biomes_reference_resources() -> void:
	var ids := _item_ids()
	var biomes := _load_dict("res://data/biomes.json")
	var zones: Array = biomes.get("zones", [])
	assert_eq(zones.size(), 4, "biomas devem ser 4 zonas (GDD §9)")
	var island: Dictionary = biomes.get("island", {})
	assert_gt(float(island.get("size_m", 0)), 0.0, "island.size_m inválido")
	for zone: Dictionary in zones:
		assert_has(zone, "id", "zona sem id")
		assert_has(zone, "ring", "zona %s sem ring" % str(zone.get("id", "")))
		for resource: String in zone.get("resources", []):
			assert_true(ids.has(resource), "recurso %s do bioma %s não existe em items.json" % [resource, str(zone.get("id", ""))])


func _item_ids_from(path: String) -> Dictionary:
	var ids := {}
	for entry: Dictionary in _load_array(path):
		ids[str(entry.get("id", ""))] = true
	return ids
