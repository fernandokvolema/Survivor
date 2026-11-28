extends SceneTree
## Sonda pré-fix: mede o FRONT (ARRAY_NORMAL = -right-hand) de cada malha
## contra a direção "para fora"/"para cima" esperada.


func _initialize() -> void:
	var gen_script: GDScript = load("res://scripts/world/island_generator.gd")
	var biomes: Dictionary = {}
	var f := FileAccess.open("res://data/biomes.json", FileAccess.READ)
	if f:
		biomes = JSON.parse_string(f.get_as_text())
	var gen = gen_script.new(biomes.get("generation", {}),
		float(biomes.get("island", {}).get("size_m", 800)),
		biomes.get("zones", []))

	# Ilha: front deve apontar +Y
	var mesh: ArrayMesh = gen.build_mesh()
	var a: Array = mesh.surface_get_arrays(0)
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var up := 0
	for n in nrm:
		if n.y > 0.01:
			up += 1
	print("ILHA front-up: %d/%d" % [up, nrm.size()])

	for prop_id: String in ["cristal", "rocha", "arbusto", "arvore_morta", "pinheiro", "palmeira", "carvalho"]:
		var pm: ArrayMesh = gen.build_prop_mesh(prop_id)
		var pa: Array = pm.surface_get_arrays(0)
		var pn: PackedVector3Array = pa[Mesh.ARRAY_NORMAL]
		var pv: PackedVector3Array = pa[Mesh.ARRAY_VERTEX]
		var center := Vector3.ZERO
		var mn := Vector3(INF, INF, INF)
		var mx := Vector3(-INF, -INF, -INF)
		for v in pv:
			center += v
			mn = mn.min(v)
			mx = mx.max(v)
		center /= maxf(1.0, float(pv.size()))
		var outw := 0
		var inw := 0
		for i in range(0, pv.size(), 3):
			var c: Vector3 = (pv[i] + pv[i + 1] + pv[i + 2]) / 3.0
			var nn: Vector3 = (pn[i] + pn[i + 1] + pn[i + 2]) / 3.0
			var d: float = nn.dot(c - center)
			if d > 0.001:
				outw += 1
			elif d < -0.001:
				inw += 1
		print("%-12s front-outward=%-4d inward=%-4d tri=%-4d center=%s" % [
			prop_id, outw, inw, pv.size() / 3, center])
	quit()
