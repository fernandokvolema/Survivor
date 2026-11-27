extends Node
## EventBus — sinais globais do jogo (GDD §12.1).
## Sem estado de balanceamento aqui: valores vivem em data/*.json via GameState.

# Jogador
signal player_damaged(amount: float, source: Node)
signal player_died
signal player_healed(amount: float)
signal player_sprint_toggled(is_sprinting: bool)
signal stamina_changed(current: float, max_value: float)
signal health_changed(current: float, max_value: float)

# Coleta e crafting
signal resource_collected(item_id: String, amount: int)
signal item_crafted(recipe_id: String)
signal inventory_changed

# Ciclo dia/noite e ondas
signal day_started(day: int)
signal night_warning_started(seconds_left: int)
signal night_started(day: int)
signal night_ended(day: int)
signal boss_day_started(day: int)

# Inimigos
signal enemy_spawned(enemy_id: String)
signal enemy_killed(enemy_id: String, position: Vector3)
signal base_under_attack(cell: Vector3i)

# Construção
signal base_piece_placed(piece_id: String, cell: Vector3i)
signal base_piece_damaged(piece_id: String, cell: Vector3i, health: float)
signal base_piece_destroyed(piece_id: String, cell: Vector3i)
signal base_sealed_changed(is_sealed: bool)

# Progressão
signal xp_gained(amount: int)
signal leveled_up(new_level: int)
signal upgrade_offered(options: Array)
signal upgrade_chosen(upgrade_id: String)

# Run
signal run_started
signal run_ended(victory: bool, day_reached: int)
