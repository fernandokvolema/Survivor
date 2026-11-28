class_name IslandGenerator
extends RefCounted
## Geração procedural da ilha — Etapa 2 (GDD §9).
## Parâmetros em data/biomes.json → "generation". Determinístico por seed.

var params: Dictionary = {}
var zones: Array = []
var island_size: float = 800.0
var _seed: int = 1337


func _init(generation: Dictionary, size_m: float, zone_list: Array = []) -> void:
	params = generation
	zones = zone_list
	island_size = size_m
	_seed = int(params.get("seed", 1337))


# ---------------------------------------------------------------------------
# Altura e bioma
# ---------------------------------------------------------------------------

func height_at(x: float, z: float) -> float:
	var island_r := island_size * 0.5
	var d := sqrt(x * x + z * z)
	var t := d / island_r

	# Máscara de terra: 1 no interior, descendo a zero na borda (t≈0.92)
	var land := 1.0 - smoothstep(0.6, 0.92, t)
	# Mar: fundo submerso além da linha d'água
	var sea := smoothstep(0.92, 1.12, t)

	# Colinas por ruído fractal
	var scale := float(params.get("noise_scale", 0.0045))
	var octaves := int(params.get("noise_octaves", 4))
	var n := fbm(x * scale, z * scale, octaves)
	var hills := n * float(params.get("height_scale", 42.0))

	# Maciço central (montanha)
	var m_radius := float(params.get("mountain_radius", 95.0))
	var mountain := float(params.get("mountain_height", 70.0)) * exp(-(d * d) / (2.0 * m_radius * m_radius))

	var h := land * (5.0 + hills + mountain) - sea * 14.0

	# Dunas/colinas suaves: limita alturas perto da borda (praia baixa)
	if t > 0.7:
		h = minf(h, 3.0 + (0.98 - t) * 25.0)

	# Pântano ao norte (z negativo): rebaixa para perto do nível da água
	if z < -100.0:
		var mask := smoothstep(100.0, 170.0, -z)
		if t > 0.2:
			mask *= 1.0 - smoothstep(0.7, 0.8, t)
		var swamped := 0.5 + n * 2.2
		h = lerp(h, swamped, mask)

	# Área de spawn plana
	var spawn: Dictionary = params.get("spawn", {})
	var sx := float(spawn.get("x", 0.0))
	var sz := float(spawn.get("z", 200.0))
	var ds := sqrt((x - sx) * (x - sx) + (z - sz) * (z - sz))
	var clear_r := float(spawn.get("clearing_radius", 24.0))
	var flat := float(spawn.get("flat_height", 8.0))
	if ds < clear_r:
		h = flat
	elif ds < clear_r * 2.0:
		h = lerp(flat, h, smoothstep(clear_r, clear_r * 2.0, ds))

	return h


func slope_degrees(x: float, z: float) -> float:
	var e := 2.0
	var dx := height_at(x + e, z) - height_at(x - e, z)
	var dz := height_at(x, z + e) - height_at(x, z - e)
	var grad := sqrt(dx * dx + dz * dz) / (2.0 * e)
	return rad_to_deg(atan(grad))


func biome_at(x: float, z: float) -> String:
	var island_r := island_size * 0.5
	var t := sqrt(x * x + z * z) / island_r
	for zone: Dictionary in zones:
		var ring: Array = zone.get("ring", [0.0, 1.0])
		if t >= float(ring[0]) and t <= float(ring[1]):
			if str(zone.get("direction", "")) == "north" and z >= -100.0:
				continue
			return str(zone.get("id", ""))
	# Fallbacks fora das faixas (cantos submersos / transição)
	if t > 0.85:
		return "praia"
	return "floresta"


# ---------------------------------------------------------------------------
# Ruído fractal (determinístico)
# ---------------------------------------------------------------------------

func fbm(x: float, z: float, octaves: int) -> float:
	var total := 0.0
	var amp := 1.0
	var freq := 1.0
	var norm := 0.0
	for i in octaves:
		total += _value_noise(x * freq, z * freq) * amp
		norm += amp
		amp *= 0.5
		freq *= 2.0
	return total / norm


func _value_noise(x: float, z: float) -> float:
	var ix := floori(x)
	var iz := floori(z)
	var fx := x - float(ix)
	var fz := z - float(iz)
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uz := fz * fz * (3.0 - 2.0 * fz)
	var a := _cell_hash(ix, iz)
	var b := _cell_hash(ix + 1, iz)
	var c := _cell_hash(ix, iz + 1)
	var d := _cell_hash(ix + 1, iz + 1)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uz)


func _cell_hash(ix: int, iz: int) -> float:
	var n := ix * 374761393 + iz * 668265263 + _seed * 1442695041
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	n = n & 0x7fffffff
	return float(n) / float(0x7fffffff)


# ---------------------------------------------------------------------------
# Mesh da ilha (flat-shaded, cor por vértice)
# ---------------------------------------------------------------------------

func build_mesh() -> ArrayMesh:
	var res := int(params.get("resolution", 160))
	var half := island_size * 0.5
	var step := island_size / float(res)

	# Grade de alturas calculada uma única vez
	var heights := PackedFloat32Array()
	heights.resize((res + 1) * (res + 1))
	for iz in res + 1:
		for ix in res + 1:
			var x := -half + ix * step
			var z := -half + iz * step
			heights[iz * (res + 1) + ix] = height_at(x, z)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # flat shading: normais por face (não suavizadas)
	for iz in res:
		for ix in res:
			var x0 := -half + ix * step
			var z0 := -half + iz * step
			var x1 := x0 + step
			var z1 := z0 + step
			var h00 := heights[iz * (res + 1) + ix]
			var h10 := heights[iz * (res + 1) + ix + 1]
			var h01 := heights[(iz + 1) * (res + 1) + ix]
			var h11 := heights[(iz + 1) * (res + 1) + ix + 1]
			var a := Vector3(x0, h00, z0)
			var b := Vector3(x1, h10, z0)
			var c := Vector3(x0, h01, z1)
			var d := Vector3(x1, h11, z1)
			# Godot: winding horário = front face (front = −right-hand)
			for p: Vector3 in [a, b, c, b, d, c]:
				var slope := _slope_from_grid(p.x, p.z, heights, res, half, step)
				st.set_color(_vertex_color(p.x, p.z, p.y, slope))
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()


func _slope_from_grid(x: float, z: float, heights: PackedFloat32Array, res: int, half: float, step: float) -> float:
	var ix := clampi(int(round((x + half) / step)), 1, res - 1)
	var iz := clampi(int(round((z + half) / step)), 1, res - 1)
	var dx := (heights[iz * (res + 1) + ix + 1] - heights[iz * (res + 1) + ix - 1]) / (2.0 * step)
	var dz := (heights[(iz + 1) * (res + 1) + ix] - heights[(iz - 1) * (res + 1) + ix]) / (2.0 * step)
	var grad := sqrt(dx * dx + dz * dz)
	return rad_to_deg(atan(grad))


func _vertex_color(x: float, z: float, h: float, slope: float) -> Color:
	var palette: Dictionary = params.get("palette", {})
	var col := _palette_color(palette, biome_at(x, z), Color(0.35, 0.5, 0.3))

	# Rocha nas encostas íngremes
	var rock := _palette_color(palette, "montanha", Color(0.5, 0.5, 0.52))
	col = col.lerp(rock, smoothstep(28.0, 42.0, slope))

	# Areia perto da água (e fundo submerso arenoso)
	var sand := _palette_color(palette, "praia", Color(0.87, 0.77, 0.55))
	if h < 3.0:
		col = col.lerp(sand, 1.0 - smoothstep(0.8, 3.0, h))
	if h < -2.0:
		var deep := _palette_color(palette, "submerso", Color(0.68, 0.62, 0.45))
		col = col.lerp(deep, smoothstep(-2.0, -8.0, h))

	# Variação sutil por célula (evita cor chapada)
	var jitter := (_cell_hash(floori(x * 0.4), floori(z * 0.4)) - 0.5) * 0.1
	if jitter >= 0.0:
		col = col.lightened(jitter)
	else:
		col = col.darkened(-jitter)
	return col


func _palette_color(palette: Dictionary, key: String, fallback: Color) -> Color:
	var value: Variant = palette.get(key, null)
	if value is Array and (value as Array).size() >= 3:
		var arr: Array = value
		return Color(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


# ---------------------------------------------------------------------------
# Distribuição de props (árvores, pedras, cristais…)
# ---------------------------------------------------------------------------

func scatter_props() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed + 777
	var props_cfg: Dictionary = params.get("props", {})
	var spawn: Dictionary = params.get("spawn", {})
	var clear_r := float(spawn.get("clearing_radius", 24.0)) + 6.0
	var sx := float(spawn.get("x", 0.0))
	var sz := float(spawn.get("z", 200.0))
	var half := island_size * 0.5 - 10.0
	var result := {}

	for prop_id: String in props_cfg:
		var cfg: Dictionary = props_cfg[prop_id]
		var count := int(cfg.get("count", 0))
		var zone_ids: Array = cfg.get("zones", [])
		var max_slope := float(cfg.get("max_slope", 30.0))
		var scale_range: Array = cfg.get("scale", [1.0, 1.0])
		var transforms: Array = []
		var attempts := 0
		var max_attempts := count * 15 + 50

		while transforms.size() < count and attempts < max_attempts:
			attempts += 1
			var x := rng.randf_range(-half, half)
			var z := rng.randf_range(-half, half)
			if not zone_ids.has(biome_at(x, z)):
				continue
			var ds := sqrt((x - sx) * (x - sx) + (z - sz) * (z - sz))
			if ds < clear_r:
				continue
			var h := height_at(x, z)
			if h < 0.6:
				continue
			if slope_degrees(x, z) > max_slope:
				continue
			var s := rng.randf_range(float(scale_range[0]), float(scale_range[1]))
			var rot := rng.randf_range(0.0, TAU)
			var basis := Basis(Vector3.UP, rot).scaled(Vector3(s, s, s))
			transforms.append(Transform3D(basis, Vector3(x, h, z)))

		result[prop_id] = transforms
	return result


# ---------------------------------------------------------------------------
# Meshes de props (low-poly, procedurais)
# ---------------------------------------------------------------------------

func build_prop_mesh(prop_id: String) -> ArrayMesh:
	match prop_id:
		"pinheiro":
			return _build_pine()
		"carvalho":
			return _build_oak()
		"palmeira":
			return _build_palm()
		"arvore_morta":
			return _build_dead_tree()
		"rocha":
			return _build_rock()
		"arbusto":
			return _build_bush()
		"cristal":
			return _build_crystal()
	return _build_rock()


func _mat(color: Color, roughness: float = 0.9, emissive: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	# As primitivas pintam via cores por vértice (SurfaceTool.set_color)
	m.vertex_color_use_as_albedo = true
	if emissive != Color.BLACK:
		m.emission_enabled = true
		m.emission = emissive
		m.emission_energy_multiplier = 1.6
	return m


func _build_pine() -> ArrayMesh:
	var bark := Color(0.42, 0.3, 0.18)
	var leaf := Color(0.16, 0.4, 0.2)
	var leaf2 := Color(0.2, 0.46, 0.22)
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_add_cylinder(st, 0.18, 2.2, 0.0, bark, 6, Transform3D.IDENTITY)
	_add_cone(st, 1.7, 2.6, 1.6, leaf, 6, Transform3D.IDENTITY)
	_add_cone(st, 1.25, 2.2, 3.1, leaf2, 6, Transform3D.IDENTITY)
	_add_cone(st, 0.8, 1.8, 4.5, leaf, 6, Transform3D.IDENTITY)
	st.generate_normals()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	mesh.surface_set_material(0, _mat(Color.WHITE))
	return mesh


func _build_oak() -> ArrayMesh:
	var bark := Color(0.45, 0.33, 0.2)
	var leaf := Color(0.28, 0.52, 0.24)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_add_cylinder(st, 0.26, 2.6, 0.0, bark, 6, Transform3D.IDENTITY)
	_add_sphere(st, 1.75, 3.5, leaf, 6, 4)
	st.generate_normals()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	mesh.surface_set_material(0, _mat(Color.WHITE))
	return mesh


func _build_palm() -> ArrayMesh:
	var bark := Color(0.55, 0.44, 0.28)
	var leaf := Color(0.24, 0.55, 0.26)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_add_cylinder(st, 0.15, 3.6, 0.0, bark, 6, Transform3D.IDENTITY)
	_add_cone(st, 2.0, 1.0, 3.5, leaf, 7, Transform3D.IDENTITY)
	st.generate_normals()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	mesh.surface_set_material(0, _mat(Color.WHITE))
	return mesh


func _build_dead_tree() -> ArrayMesh:
	var bark := Color(0.4, 0.36, 0.32)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_add_cylinder(st, 0.2, 3.4, 0.0, bark, 5, Transform3D.IDENTITY)
	var branch1 := Transform3D(Basis(Vector3(0, 0, 1), 0.9), Vector3(0.4, 2.6, 0.0))
	_add_cylinder(st, 0.09, 1.6, 0.0, bark, 4, branch1)
	var branch2 := Transform3D(Basis(Vector3(1, 0, 0), -0.8), Vector3(-0.3, 2.9, 0.2))
	_add_cylinder(st, 0.08, 1.3, 0.0, bark, 4, branch2)
	st.generate_normals()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	mesh.surface_set_material(0, _mat(Color.WHITE))
	return mesh


func _build_rock() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rock := Color(0.47, 0.46, 0.48)
	var corners := [
		Vector3(-1.0, -0.5, -0.8), Vector3(1.0, -0.5, -0.7),
		Vector3(1.1, -0.5, 0.8), Vector3(-0.9, -0.5, 0.9),
		Vector3(-0.7, 0.7, -0.5), Vector3(0.6, 0.8, -0.6),
		Vector3(0.8, 0.6, 0.6), Vector3(-0.6, 0.5, 0.7),
	]
	# desloca vértices de forma determinística
	for i in corners.size():
		var j := _cell_hash(i * 13 + 5, i * 7 + 11) - 0.5
		corners[i] = (corners[i] as Vector3) * Vector3(1.0 + j * 0.25, 1.0 + j * 0.3, 1.0 + j * 0.25)
	var quads := [
		[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7],
		[4, 5, 6, 7], [3, 2, 1, 0],
	]
	for q: Array in quads:
		var p0: Vector3 = corners[q[0]]
		var p1: Vector3 = corners[q[1]]
		var p2: Vector3 = corners[q[2]]
		var p3: Vector3 = corners[q[3]]
		# Dois triângulos na mesma diagonal (p1-p3), front = −right-hand p/ fora
		for p: Vector3 in [p0, p1, p3, p1, p2, p3]:
			st.set_color(rock)
			st.add_vertex(p)
	st.generate_normals()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	mesh.surface_set_material(0, _mat(Color.WHITE, 0.95))
	return mesh


func _build_bush() -> ArrayMesh:
	var leaf := Color(0.24, 0.44, 0.2)
	var leaf2 := Color(0.3, 0.5, 0.25)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_add_sphere(st, 0.65, 0.55, leaf, 5, 3)
	_add_sphere(st, 0.5, 0.75, leaf2, 5, 3)
	st.generate_normals()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	mesh.surface_set_material(0, _mat(Color.WHITE))
	return mesh


func _build_crystal() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var crystal := Color(0.62, 0.4, 0.95)
	_add_octahedron(st, 0.45, 1.6, 0.0, crystal)
	_add_octahedron(st, 0.3, 1.0, 0.1, crystal)
	st.generate_normals()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	mesh.surface_set_material(0, _mat(Color(0.8, 0.6, 1.0), 0.2, Color(0.5, 0.2, 0.9)))
	return mesh


# --- primitivas auxiliares -------------------------------------------------

func _add_cylinder(st: SurfaceTool, radius: float, height: float, y0: float, color: Color, segments: int, xform: Transform3D) -> void:
	var prev := Vector3.ZERO
	for i in segments + 1:
		var ang := TAU * float(i) / float(segments)
		var p := Vector3(cos(ang) * radius, y0, sin(ang) * radius)
		if i > 0:
			_emit_quad(st, xform * prev, xform * p,
				xform * Vector3(p.x, y0 + height, p.z), xform * Vector3(prev.x, y0 + height, prev.z), color)
		prev = p
	# tampa superior (apontada para +Y)
	var top_center := xform * Vector3(0.0, y0 + height, 0.0)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := xform * Vector3(cos(a0) * radius, y0 + height, sin(a0) * radius)
		var p1 := xform * Vector3(cos(a1) * radius, y0 + height, sin(a1) * radius)
		for p: Vector3 in [top_center, p0, p1]:
			st.set_color(color)
			st.add_vertex(p)


func _add_cone(st: SurfaceTool, radius: float, height: float, y0: float, color: Color, segments: int, xform: Transform3D) -> void:
	var apex := xform * Vector3(0.0, y0 + height, 0.0)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := xform * Vector3(cos(a0) * radius, y0, sin(a0) * radius)
		var p1 := xform * Vector3(cos(a1) * radius, y0, sin(a1) * radius)
		for p: Vector3 in [p0, p1, apex]:
			st.set_color(color)
			st.add_vertex(p)
		# base (apontada para -Y)
		var center := xform * Vector3(0.0, y0, 0.0)
		for p: Vector3 in [center, p1, p0]:
			st.set_color(color)
			st.add_vertex(p)


func _add_sphere(st: SurfaceTool, radius: float, y_center: float, color: Color, segments: int, rings: int) -> void:
	for r in rings:
		var phi0 := PI * float(r) / float(rings)
		var phi1 := PI * float(r + 1) / float(rings)
		for i in segments:
			var th0 := TAU * float(i) / float(segments)
			var th1 := TAU * float(i + 1) / float(segments)
			var v00 := _sphere_point(radius, y_center, phi0, th0)
			var v01 := _sphere_point(radius, y_center, phi0, th1)
			var v10 := _sphere_point(radius, y_center, phi1, th0)
			var v11 := _sphere_point(radius, y_center, phi1, th1)
			if r > 0:
				for p: Vector3 in [v00, v10, v11]:
					st.set_color(color)
					st.add_vertex(p)
			if r < rings - 1:
				for p: Vector3 in [v00, v11, v01]:
					st.set_color(color)
					st.add_vertex(p)


func _sphere_point(radius: float, y_center: float, phi: float, theta: float) -> Vector3:
	return Vector3(
		sin(phi) * cos(theta) * radius,
		cos(phi) * radius * 0.85 + y_center,
		sin(phi) * sin(theta) * radius
	)


func _add_octahedron(st: SurfaceTool, radius: float, height: float, y0: float, color: Color) -> void:
	var top := Vector3(0.0, y0 + height, 0.0)
	var bottom := Vector3(0.0, y0, 0.0)
	var ring := [
		Vector3(radius, y0 + height * 0.45, 0.0),
		Vector3(0.0, y0 + height * 0.45, radius),
		Vector3(-radius, y0 + height * 0.45, 0.0),
		Vector3(0.0, y0 + height * 0.45, -radius),
	]
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		for p: Vector3 in [a, b, top]:
			st.set_color(color)
			st.add_vertex(p)
		for p: Vector3 in [b, a, bottom]:
			st.set_color(color)
			st.add_vertex(p)


func _emit_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	# Ordem horária vista de fora (Godot: front face = winding horário, front = −right-hand)
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_color(color)
		st.add_vertex(p)
