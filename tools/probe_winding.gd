extends SceneTree
## Sonda de winding: lê ARRAY_NORMAL gerado pelo generate_normals e faz
## raios off-vertex (excluindo o jogador) de cima e de baixo.


func _initialize() -> void:
	var gen_script: GDScript = load("res://scripts/world/island_generator.gd")
	var biomes: Dictionary = {}
	var f := FileAccess.open("res://data/biomes.json", FileAccess.READ)
	if f:
		biomes = JSON.parse_string(f.get_as_text())
	var gen = gen_script.new(biomes.get("generation", {}),
		float(biomes.get("island", {}).get("size_m", 800)),
		biomes.get("zones", []))

	# 1) ARRAY_NORMAL da ilha (o que generate_normals realmente produziu)
	var mesh: ArrayMesh = gen.build_mesh()
	var arrays: Array = mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var up := 0
	var down := 0
	for i in normals.size():
		if normals[i].y > 0.01:
			up += 1
		elif normals[i].y < -0.01:
			down += 1
	print("ARRAY_NORMAL ilha: up=%d down=%d total=%d" % [up, down, normals.size()])
	# normais no spawn (vértice mais próximo de (0,8,200))
	var best := -1
	var best_d := INF
	for i in verts.size():
		var d: float = (verts[i] - Vector3(0, 8, 200)).length_squared()
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		print("normal no spawn: %s (vert=%s)" % [normals[best], verts[best]])

	# 2) Normais de um prop (pinheiro): outward vs inward
	var pm: ArrayMesh = gen.build_prop_mesh("pinheiro")
	var parrays: Array = pm.surface_get_arrays(0)
	var pnorm: PackedVector3Array = parrays[Mesh.ARRAY_NORMAL]
	var pvert: PackedVector3Array = parrays[Mesh.ARRAY_VERTEX]
	var center := Vector3.ZERO
	for v in pvert:
		center += v
	center /= maxf(1.0, float(pvert.size()))
	var outward := 0
	var inward := 0
	for i in range(0, pvert.size(), 3):
		var c: Vector3 = (pvert[i] + pvert[i + 1] + pvert[i + 2]) / 3.0
		var n: Vector3 = (pnorm[i] + pnorm[i + 1] + pnorm[i + 2]) / 3.0
		if n.dot(c - center) > 0.0:
			outward += 1
		elif n.dot(c - center) < 0.0:
			inward += 1
	print("pinheiro normais: outward=%d inward=%d (tri=%d)" % [outward, inward, pvert.size() / 3])

	# 3) Corpo de colisão só com a ilha (sem jogador no caminho)
	var body := StaticBody3D.new()
	body.name = "IsleCol"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	root.add_child(body)

	# 4) Guarda para a fase de física
	_probe_body = body
	_gen = gen
	_frame = 0


var _probe_body: StaticBody3D
var _gen
var _frame: int = 0


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var space: PhysicsDirectSpaceState3D = _probe_body.get_world_3d().direct_space_state
		# Off-vertex: grade tem passo 5m (x,z múltiplos de 5 a partir de -400);
		# (2.5, 197.5) fica no centro de uma célula. Spawn é plano y=8.0.
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(2.5, 60.0, 197.5), Vector3(2.5, -40.0, 197.5))
		var hit_up: Dictionary = space.intersect_ray(q)
		print("raio DE CIMA: ", hit_up if not hit_up.is_empty() else "SEM HIT")

		var q2 := PhysicsRayQueryParameters3D.create(
			Vector3(2.5, -40.0, 197.5), Vector3(2.5, 60.0, 197.5))
		var hit_dn: Dictionary = space.intersect_ray(q2)
		print("raio DE BAIXO: ", hit_dn if not hit_dn.is_empty() else "SEM HIT")

		# Capsule query na posição de repouso (centro y=8.85, bottom=8.0)
		var sq := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = 1.7
		sq.shape = cap
		sq.transform = Transform3D(Basis.IDENTITY, Vector3(0, 8.85, 197.5))
		var cres: Array = space.intersect_shape(sq, 8)
		print("capsule tocando chão (bottom=8.0): ", cres.size(), " hits")

		# 5) Queda de prova: CharacterBody caindo de y=12 em (0,200)
		var p := CharacterBody3D.new()
		var pc := CollisionShape3D.new()
		var pcap := CapsuleShape3D.new()
		pcap.radius = 0.35
		pcap.height = 1.7
		pc.shape = pcap
		pc.position = Vector3(0, 0.85, 0)
		p.add_child(pc)
		root.add_child(p)
		p.position = Vector3(0.0, 12.0, 200.0)
		_faller = p
		print("queda: iniciando em y=12.0")
	elif _frame <= 180 and _faller != null:
		_faller.velocity.y -= 9.8 * _delta
		_faller.move_and_slide()
		if _frame % 30 == 0:
			print("queda frame %d: y=%.4f on_floor=%s slides=%d" % [
				_frame, _faller.position.y, _faller.is_on_floor(),
				_faller.get_slide_collision_count()])
		if _faller.is_on_floor():
			print("queda: POUSOU y=%.4f floor_n=%s" % [
				_faller.position.y, _faller.get_floor_normal()])
			return true
		if _frame == 180:
			print("queda: NÃO POUSOU em 180 frames, y=%.4f" % _faller.position.y)
			return true
	elif _frame > 180:
		return true
	return false


var _faller: CharacterBody3D
