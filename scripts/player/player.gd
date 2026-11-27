extends CharacterBody3D
## Jogador — Etapa 1 refinada (GDD §5): movimento com aceleração, coyote time,
## jump buffer, bob de caminhada, squash de aterrissagem, FOV na corrida e
## ataque corpo a corpo. Balanceamento sempre em data/player.json via GameState.

const SPRINT_KEY := KEY_SHIFT
const BASE_MESH_Y := 0.85

var config: Dictionary = {}
var movement: Dictionary = {}
var cam_cfg: Dictionary = {}
var max_health: float = 100.0
var health: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var _stamina_regen_cooldown: float = 0.0
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _attack_cooldown: float = 0.0
var _bob_phase: float = 0.0
var _was_on_floor: bool = false
var _swing_tween: Tween

@onready var camera_arm: SpringArm3D = $CameraArm
@onready var camera: Camera3D = $CameraArm/Camera
@onready var body_mesh: MeshInstance3D = $MeshInstance
@onready var sword_pivot: Node3D = $SwordPivot


func _ready() -> void:
	config = GameState.get_player_config()
	movement = config.get("movement", {})
	cam_cfg = config.get("camera", {})
	max_health = float(config.get("health_max", 100.0))
	health = float(config.get("health", 100.0))
	max_stamina = float(config.get("stamina_max", 100.0))
	stamina = float(config.get("stamina", 100.0))

	camera_arm.spring_length = float(cam_cfg.get("arm_length", 3.5))
	camera.fov = float(cam_cfg.get("fov_normal", 70.0))
	camera.position = Vector3(
		float(cam_cfg.get("shoulder_offset", 0.55)),
		float(cam_cfg.get("height_offset", 0.15)),
		0.0
	)

	# Web: pointer lock exige gesto do usuário — capturar no primeiro clique.
	if OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	EventBus.health_changed.emit(health, max_health)
	EventBus.stamina_changed.emit(stamina, max_stamina)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif _attack_cooldown <= 0.0:
			_attack()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = float(config.get("mouse_sensitivity", 0.0028))
		rotate_y(-event.relative.x * sens)
		camera_arm.rotation.x = clampf(
			camera_arm.rotation.x - event.relative.y * sens,
			float(cam_cfg.get("pitch_min", -1.1)),
			float(cam_cfg.get("pitch_max", 0.55))
		)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = (
			Input.MOUSE_MODE_VISIBLE
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			else Input.MOUSE_MODE_CAPTURED
		)


func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	var on_floor := is_on_floor()

	# Gravidade
	if not on_floor:
		velocity.y -= float(config.get("gravity", 9.8)) * delta

	# Coyote time: janela para pular ao sair de uma plataforma
	if on_floor:
		_coyote = float(movement.get("coyote_time", 0.12))
	else:
		_coyote = maxf(_coyote - delta, 0.0)

	# Jump buffer: pular logo antes de aterrissar ainda conta
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = float(movement.get("jump_buffer_time", 0.12))
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = float(config.get("jump_velocity", 4.5))
		_jump_buffer = 0.0
		_coyote = 0.0

	# Movimento relativo à câmera
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	var wants_sprint := Input.is_key_pressed(SPRINT_KEY) and direction != Vector3.ZERO
	var sprinting := wants_sprint and stamina > 0.0
	_update_stamina(sprinting, delta)

	var speed: float = float(config.get("move_speed", 5.0))
	if sprinting:
		speed = float(config.get("sprint_speed", 7.0))

	var target_x := direction.x * speed
	var target_z := direction.z * speed
	var accel: float = float(movement.get("ground_accel", 14.0) if on_floor else movement.get("air_accel", 5.0))
	velocity.x = move_toward(velocity.x, target_x, accel * delta)
	velocity.z = move_toward(velocity.z, target_z, accel * delta)

	var fall_speed := velocity.y
	move_and_slide()

	# Aterrissagem: squash + feedback
	if on_floor and not _was_on_floor and fall_speed < -2.0:
		_land_squash()
	_was_on_floor = on_floor

	_update_visuals(on_floor, delta)

	# FOV dinâmico na corrida
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var fov_now := float(cam_cfg.get("fov_normal", 70.0))
	if sprinting and horizontal_speed > float(config.get("move_speed", 5.0)) + 0.5:
		fov_now = float(cam_cfg.get("fov_sprint", 78.0))
	camera.fov = lerpf(camera.fov, fov_now, 10.0 * delta)


func take_damage(amount: float) -> void:
	if amount <= 0.0 or health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	EventBus.player_damaged.emit(amount, self)
	EventBus.health_changed.emit(health, max_health)
	if health <= 0.0:
		GameState.kill_player()


func heal(amount: float) -> void:
	if amount <= 0.0:
		return
	health = minf(health + amount, max_health)
	EventBus.health_changed.emit(health, max_health)


func _attack() -> void:
	_attack_cooldown = float(config.get("attack_cooldown", 0.45))
	if _swing_tween and _swing_tween.is_running():
		_swing_tween.kill()
	sword_pivot.rotation.x = 0.55
	_swing_tween = create_tween()
	_swing_tween.tween_property(sword_pivot, "rotation:x", -2.3, 0.11) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_swing_tween.tween_property(sword_pivot, "rotation:x", 0.0, 0.15) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# Esfera de dano à frente do personagem
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = float(config.get("attack_range", 1.4))
	query.shape = sphere
	query.transform = global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, -0.7))
	query.collision_mask = 1
	query.exclude = [get_rid()]
	for hit: Dictionary in space.intersect_shape(query, 8):
		var collider: Variant = hit.get("collider")
		if collider is Node and (collider as Node).is_in_group("damageable") \
				and collider.has_method("take_damage"):
			collider.take_damage(float(config.get("attack_damage", 10.0)))


func _land_squash() -> void:
	var tw := create_tween()
	tw.tween_property(body_mesh, "scale", Vector3(1.12, 0.8, 1.12), 0.06)
	tw.tween_property(body_mesh, "scale", Vector3.ONE, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_visuals(on_floor: bool, delta: float) -> void:
	# Bob de caminhada
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var base_y := BASE_MESH_Y
	if on_floor and horizontal_speed > 0.5:
		_bob_phase += horizontal_speed * delta * 1.7
		var amp: float = float(movement.get("bob_amplitude", 0.035))
		body_mesh.position.y = base_y + sin(_bob_phase * 6.0) * amp
		body_mesh.rotation.z = sin(_bob_phase * 3.0) * 0.02
	else:
		body_mesh.position.y = lerpf(body_mesh.position.y, base_y, 10.0 * delta)
		body_mesh.rotation.z = lerpf(body_mesh.rotation.z, 0.0, 10.0 * delta)


func _update_stamina(sprinting: bool, delta: float) -> void:
	if sprinting:
		stamina = maxf(stamina - float(config.get("stamina_drain_per_second", 18.0)) * delta, 0.0)
		_stamina_regen_cooldown = float(config.get("stamina_regen_delay_seconds", 0.8))
	else:
		_stamina_regen_cooldown = maxf(_stamina_regen_cooldown - delta, 0.0)
		if _stamina_regen_cooldown <= 0.0:
			stamina = minf(stamina + float(config.get("stamina_regen_per_second", 14.0)) * delta, max_stamina)
	EventBus.stamina_changed.emit(stamina, max_stamina)
