extends Node
## Global event bus (autoload "GameEvents").
## Systems emit and listen here instead of referencing each other, so the
## player, enemies, spawner, camera and HUD stay independent of one another.

@warning_ignore_start("unused_signal")
signal player_health_changed(current: float, maximum: float)
signal player_died
signal enemy_killed
signal enemy_count_changed(count: int)
signal wave_started(wave: int)
signal wave_cleared(wave: int)
signal hit_landed(strength: int)
signal camera_shake(amount: float)
signal damage_number(world_position: Vector3, amount: int, color: Color, big: bool)
signal mouse_state_changed(active: bool, steer_mode: bool)
signal show_message(text: String, duration: float)
@warning_ignore_restore("unused_signal")
