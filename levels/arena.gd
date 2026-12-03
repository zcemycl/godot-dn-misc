extends Node3D
## Game manager for the arena level: restart, fullscreen, hitstop and
## wave-clear rewards. It reacts to GameEvents rather than polling systems.

@export var heal_on_wave_clear := 25.0

var _game_over := false

@onready var player: Player = $Player


func _ready() -> void:
	GameEvents.hit_landed.connect(_on_hit_landed)
	GameEvents.wave_cleared.connect(_on_wave_cleared)
	GameEvents.player_died.connect(_on_player_died)
	(
		(func() -> void: GameEvents.show_message.emit("BLADE ARENA\nSurvive the waves", 2.5))
		. call_deferred()
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and _game_over:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()
	elif event.is_action_pressed("toggle_fullscreen"):
		var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(
			(
				DisplayServer.WINDOW_MODE_WINDOWED
				if fullscreen
				else DisplayServer.WINDOW_MODE_FULLSCREEN
			)
		)


func _on_hit_landed(strength: int) -> void:
	GameEvents.camera_shake.emit(0.3 if strength > 1 else 0.15)
	_hitstop(0.06 if strength > 1 else 0.035)


## Freeze-frame on impact: slow time almost to a stop for a few hundredths of a second.
func _hitstop(seconds: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0


func _on_wave_cleared(wave: int) -> void:
	if _game_over:
		return
	player.health.heal(heal_on_wave_clear)
	GameEvents.show_message.emit("WAVE %d CLEARED\n+%d HP" % [wave, int(heal_on_wave_clear)], 2.0)


func _on_player_died() -> void:
	_game_over = true
