extends CanvasLayer
## HUD básico — Etapa 1 (GDD §14): barras de vida e stamina + dicas de controles.


@onready var health_bar: ProgressBar = $Root/TopLeft/HealthBar
@onready var stamina_bar: ProgressBar = $Root/TopLeft/StaminaBar


func _ready() -> void:
	var cfg: Dictionary = GameState.get_player_config()
	health_bar.max_value = float(cfg.get("health_max", 100.0))
	stamina_bar.max_value = float(cfg.get("stamina_max", 100.0))
	EventBus.health_changed.connect(_on_health_changed)
	EventBus.stamina_changed.connect(_on_stamina_changed)


func _on_health_changed(current: float, max_value: float) -> void:
	health_bar.max_value = max_value
	health_bar.value = current


func _on_stamina_changed(current: float, max_value: float) -> void:
	stamina_bar.max_value = max_value
	stamina_bar.value = current
