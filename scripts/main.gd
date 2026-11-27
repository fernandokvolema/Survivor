extends Node3D
## Cena principal — Etapa 2 (GDD §13): mundo + jogador + HUD.


func _ready() -> void:
	# Posiciona o jogador no spawn definido pelo gerador da ilha
	var spawn := get_node_or_null("World/PlayerSpawn")
	if spawn != null and has_node("Player"):
		$Player.global_position = spawn.global_position
	print("Ilha Sobrevivente: mundo carregado (Etapa 2 — Mundo).")
