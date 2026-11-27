extends CharacterBody3D
## Jogador — Etapa 1 do roadmap (GDD §5): movimento, câmera de ombro, pulo e stamina.
## Números de balanceamento vêm de data/player.json via GameState.

const SPRINT_KEY := KEY_SHIFT

var config: Dictionary = {}
var max_health: float = 100.0
var health: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var _stamina_regen_cooldown: float = 0.0

@onready var camera_arm: SpringArm3D = $CameraArm
@onready var camera: Camera3D = $CameraArm/Camera


func _ready() -> void:
	config = GameState.get_player_config()
	max_health = float(config.get("health_max", 100.0))
	health = float(config.get("health", 100.0))
	max_stamina = float(config.get("stamina_max", 100.0))
	stamina = float(config.get("stamina", 100.0))

	var cam: Dictionary = config.get("camera", {})
	camera_arm.spring_length = float(cam.get("arm_length", 3.5))
	camera.position = Vector3(
		float(cam.get("shoulder_offset", 0.55)),
		float(cam.get("height_offset", 0.15)),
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
	var cam: Dictionary = config.get("camera", {})
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = float(config.get("mouse_sensitivity", 0.0028))
		rotate_y(-event.relative.x * sens)
		camera_arm.rotation.x = clampf(
			camera_arm.rotation.x - event.relative.y * sens,
			float(cam.get("pitch_min", -1.1)),
			float(cam.get("pitch_max", 0.55))
		)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = (
			Input.MOUSE_MODE_VISIBLE
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			else Input.MOUSE_MODE_CAPTURED
		)


func _physics_process(delta: float) -> void:
	var gravity: float = float(config.get("gravity", 9.8))
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = float(config.get("jump_velocity", 4.5))

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	var wants_sprint := Input.is_key_pressed(SPRINT_KEY) and direction != Vector3.ZERO
	var sprinting := wants_sprint and stamina > 0.0
	_update_stamina(sprinting, delta)

	var speed: float = float(config.get("move_speed", 5.0))
	if sprinting:
		speed = float(config.get("sprint_speed", 7.0))

	if direction != Vector3.ZERO:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * delta * 8.0)
		velocity.z = move_toward(velocity.z, 0.0, speed * delta * 8.0)

	move_and_slide()


func take_damage(amount: float) -> void:
	if amount <= 0.0 or health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	EventBus.health_changed.emit(health, max_health)
	if health <= 0.0:
		GameState.kill_player()


func heal(amount: float) -> void:
	if amount <= 0.0:
		return
	health = minf(health + amount, max_health)
	EventBus.health_changed.emit(health, max_health)


func _update_stamina(sprinting: bool, delta: float) -> void:
	if sprinting:
		stamina = maxf(stamina - float(config.get("stamina_drain_per_second", 18.0)) * delta, 0.0)
		_stamina_regen_cooldown = float(config.get("stamina_regen_delay_seconds", 0.8))
	else:
		_stamina_regen_cooldown = maxf(_stamina_regen_cooldown - delta, 0.0)
		if _stamina_regen_cooldown <= 0.0:
			stamina = minf(stamina + float(config.get("stamina_regen_per_second", 14.0)) * delta, max_stamina)
	EventBus.stamina_changed.emit(stamina, max_stamina)
