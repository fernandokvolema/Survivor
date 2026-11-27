extends StaticBody3D
## Dummy de treino — alvo para testar o ataque do jogador (Etapa 1).
## Fica no grupo "damageable" e expõe take_damage(amount): números de dano flutuantes.

var hp: float = 30.0

@onready var mesh: MeshInstance3D = $MeshInstance


func take_damage(amount: float) -> void:
	if amount <= 0.0 or hp <= 0.0:
		return
	hp -= amount
	_flash_hurt()
	_spawn_damage_number(amount)
	if hp <= 0.0:
		_die()


func _flash_hurt() -> void:
	var tw := create_tween()
	tw.tween_property(mesh, "scale", Vector3(1.15, 0.9, 1.15), 0.05)
	tw.tween_property(mesh, "scale", Vector3.ONE, 0.12)


func _spawn_damage_number(amount: float) -> void:
	var label := Label3D.new()
	label.text = str(int(round(amount)))
	label.font_size = 64
	label.outline_size = 12
	label.modulate = Color(1.0, 0.85, 0.2)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(randf_range(-0.3, 0.3), 2.1, 0.0)
	add_child(label)
	var tw := create_tween()
	tw.tween_property(label, "position:y", label.position.y + 0.9, 0.6) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.6)
	tw.tween_callback(label.queue_free)


func _die() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
