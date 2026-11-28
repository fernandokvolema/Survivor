extends GutTest
## Geração da ilha — Etapa 2 (GDD §9).


func _generator() -> IslandGenerator:
	var biomes: Dictionary = GameState.biomes
	if biomes.is_empty():
		GameState.load_all_data()
		biomes = GameState.biomes
	var gen: Dictionary = biomes.get("generation", {})
	var size_m: float = float(biomes.get("island", {}).get("size_m", 800))
	return IslandGenerator.new(gen, size_m, biomes.get("zones", []))


func test_generation_data_exists() -> void:
	GameState.load_all_data()
	var gen: Dictionary = GameState.biomes.get("generation", {})
	assert_gt(gen.size(), 0, "biomes.json precisa do bloco generation")
	assert_has(gen, "seed", "generation sem seed")
	assert_has(gen, "spawn", "generation sem spawn")
	assert_gt(int(gen.get("resolution", 0)), 32, "resolution muito baixa")
	var props: Dictionary = gen.get("props", {})
	assert_gt(props.size(), 0, "generation sem props")


func test_height_is_deterministic() -> void:
	var a := _generator()
	var b := _generator()
	assert_eq(a.height_at(123.4, -56.7), b.height_at(123.4, -56.7),
		"mesma seed deve produzir a mesma altura")
	assert_eq(a.height_at(-200.0, 80.0), b.height_at(-200.0, 80.0),
		"determinismo também fora do centro")


func test_spawn_clearing_is_flat() -> void:
	var gen := _generator()
	var spawn: Dictionary = gen.params.get("spawn", {})
	var sx := float(spawn.get("x", 0.0))
	var sz := float(spawn.get("z", 200.0))
	var flat := float(spawn.get("flat_height", 8.0))
	var radius := float(spawn.get("clearing_radius", 24.0))
	for i in 12:
		var ang := TAU * float(i) / 12.0
		for r in [0.0, radius * 0.5, radius * 0.9]:
			var h := gen.height_at(sx + cos(ang) * r, sz + sin(ang) * r)
			assert_almost_eq(h, flat, 0.01, "spawn deve ser plano em r=%.1f" % r)


func test_mountain_is_taller_than_beach() -> void:
	var gen := _generator()
	var peak := gen.height_at(0.0, 0.0)
	var beach := gen.height_at(370.0, 0.0)
	assert_gt(peak, 40.0, "maciço central deve ser alto")
	assert_lt(beach, 8.0, "praia deve ser baixa")
	assert_gt(peak - beach, 30.0, "relevo deve ter contraste visível")


func test_biome_zones() -> void:
	var gen := _generator()
	assert_eq(gen.biome_at(0.0, 0.0), "montanha", "centro = montanha")
	assert_eq(gen.biome_at(0.0, 200.0), "floresta", "zona sul = floresta")
	assert_eq(gen.biome_at(370.0, 0.0), "praia", "borda = praia")
	assert_eq(gen.biome_at(0.0, -130.0), "pantano", "norte intermediário = pântano")


func test_props_scatter() -> void:
	var gen := _generator()
	var placements := gen.scatter_props()
	var total := 0
	var spawn: Dictionary = gen.params.get("spawn", {})
	var clear_r := float(spawn.get("clearing_radius", 24.0))
	var sx := float(spawn.get("x", 0.0))
	var sz := float(spawn.get("z", 200.0))
	var props_cfg: Dictionary = gen.params.get("props", {})

	for prop_id: String in placements:
		var transforms: Array = placements[prop_id]
		var cfg: Dictionary = props_cfg.get(prop_id, {})
		var expected := int(cfg.get("count", 0))
		assert_gte(transforms.size(), int(expected * 0.8),
			"%s: pelo menos 80%% do esperado (%d)" % [prop_id, expected])
		total += transforms.size()
		for t: Transform3D in transforms:
			var pos := t.origin
			assert_gt(pos.y, 0.5, "%s não pode nascer na água" % prop_id)
			var ds := Vector2(pos.x - sx, pos.z - sz).length()
			assert_gt(ds, clear_r, "%s não pode nascer no spawn" % prop_id)

	assert_gte(total, 1500, "ilha deve ter ~2000 instâncias de props (GDD §13 etapa 2)")


func test_scatter_is_deterministic() -> void:
	var a := _generator().scatter_props()
	var b := _generator().scatter_props()
	for prop_id: String in a:
		var ta: Array = a[prop_id]
		var tb: Array = b[prop_id]
		assert_eq(ta.size(), tb.size(), "%s: contagem deve ser determinística" % prop_id)
		if ta.size() > 0:
			assert_eq(ta[0], tb[0], "%s: primeiro transform deve ser idêntico" % prop_id)


func test_prop_meshes_build() -> void:
	var gen := _generator()
	for prop_id: String in ["pinheiro", "carvalho", "palmeira", "arvore_morta", "rocha", "arbusto", "cristal"]:
		var mesh := gen.build_prop_mesh(prop_id)
		assert_not_null(mesh, "mesh de %s" % prop_id)
		assert_gt(mesh.get_surface_count(), 0, "%s precisa de superfície" % prop_id)
		assert_gt(mesh.get_aabb().size.y, 0.2, "%s precisa ter altura" % prop_id)


func test_island_mesh_builds() -> void:
	var mesh := _generator().build_mesh()
	assert_not_null(mesh, "mesh da ilha deve existir")
	assert_eq(mesh.get_surface_count(), 1, "ilha = 1 superfície")
	assert_gt(mesh.get_aabb().size.x, 700.0, "ilha deve cobrir ~800m")


func test_island_normals_point_up() -> void:
	# Regressão do bug de winding: front = −right-hand (Godot CW). A ilha
	# (vista de cima) precisa de normais para cima — senão é culled por cima
	# e a colisão de face única só funciona de baixo (personagem atravessa).
	var a: Array = _generator().build_mesh().surface_get_arrays(0)
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	assert_gt(nrm.size(), 0, "ilha precisa de normais")
	var up := 0
	for n in nrm:
		if n.y > 0.0:
			up += 1
	assert_eq(up, nrm.size(), "100%% das normais da ilha devem apontar para cima (foram %d/%d)" % [up, nrm.size()])


func test_winding_matches_godot_convention() -> void:
	# Godot: winding horário = front face ⇒ generate_normals produz −right-hand.
	# Verifica ilha e cristal (convexo → referência externa confiável).
	var gen := _generator()
	var cases := {"ilha": gen.build_mesh(), "cristal": gen.build_prop_mesh("cristal")}
	for label: String in cases:
		var a: Array = (cases[label] as ArrayMesh).surface_get_arrays(0)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var center := Vector3.ZERO
		for v in verts:
			center += v
		center /= maxf(1.0, float(verts.size()))
		for i in range(0, verts.size(), 3):
			var rh: Vector3 = (verts[i + 1] - verts[i]).cross(verts[i + 2] - verts[i])
			if rh.length_squared() < 0.000001:
				continue
			var face_n: Vector3 = nrm[i]
			assert_lt(rh.dot(face_n), 0.0,
				"%s tri %d: normal deve ser −right-hand (Godot CW)" % [label, i / 3])
			if label == "cristal":
				var centroid: Vector3 = (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
				assert_gt(face_n.dot(centroid - center), 0.0,
					"%s tri %d: front deve apontar para fora" % [label, i / 3])
