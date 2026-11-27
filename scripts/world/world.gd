extends Node3D
## Mundo — Etapa 2 (GDD §9): ilha procedural com biomas, colisão,
## vegetação em MultiMesh e ponto de spawn do jogador.

var generator: IslandGenerator


func _ready() -> void:
	var biomes: Dictionary = GameState.biomes
	if biomes.is_empty():
		GameState.load_all_data()
		biomes = GameState.biomes

	var island: Dictionary = biomes.get("island", {})
	var generation: Dictionary = biomes.get("generation", {})
	var size_m := float(island.get("size_m", 800))

	generator = IslandGenerator.new(generation, size_m, biomes.get("zones", []))

	_build_island()
	_scatter_props()
	_place_spawn()


func _build_island() -> void:
	var mesh := generator.build_mesh()

	var island_node := MeshInstance3D.new()
	island_node.name = "Island"
	island_node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	# Normais por face já vêm da mesh (unindexed + generate_normals) = flat shading
	island_node.material_override = mat
	add_child(island_node)

	var body := StaticBody3D.new()
	body.name = "IslandCollision"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)


func _scatter_props() -> void:
	var placements: Dictionary = generator.scatter_props()
	for prop_id: String in placements:
		var transforms: Array = placements[prop_id]
		if transforms.is_empty():
			continue
		var mesh := generator.build_prop_mesh(prop_id)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Props_%s" % prop_id
		mmi.multimesh = mm
		add_child(mmi)


func _place_spawn() -> void:
	var spawn: Dictionary = generator.params.get("spawn", {})
	var marker := get_node_or_null("PlayerSpawn")
	if marker:
		marker.position = Vector3(
			float(spawn.get("x", 0.0)),
			float(spawn.get("flat_height", 8.0)) + 0.3,
			float(spawn.get("z", 200.0))
		)
