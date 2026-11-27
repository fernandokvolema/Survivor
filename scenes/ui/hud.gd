extends CanvasLayer
## HUD — Etapa 1 (GDD §14): barras de vida/stamina, dicas e flash de dano.


@onready var health_bar: ProgressBar = $Root/TopLeft/HealthBar
@onready var stamina_bar: ProgressBar = $Root/TopLeft/StaminaBar
@onready var hurt_flash: ColorRect = $HurtFlash
@onready var fps_label: Label = $Root/FPS

var _fps_timer: float = 0.0


func _ready() -> void:
	var cfg: Dictionary = GameState.get_player_config()
	health_bar.max_value = float(cfg.get("health_max", 100.0))
	stamina_bar.max_value = float(cfg.get("stamina_max", 100.0))
	EventBus.health_changed.connect(_on_health_changed)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.player_damaged.connect(_on_player_damaged)


func _process(delta: float) -> void:
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _on_health_changed(current: float, max_value: float) -> void:
	health_bar.max_value = max_value
	health_bar.value = current


func _on_stamina_changed(current: float, max_value: float) -> void:
	stamina_bar.max_value = max_value
	stamina_bar.value = current


func _on_player_damaged(_amount: float, _source: Node) -> void:
	hurt_flash.color = Color(0.85, 0.1, 0.1, 0.35)
	var tw := create_tween()
	tw.tween_property(hurt_flash, "color:a", 0.0, 0.4)
