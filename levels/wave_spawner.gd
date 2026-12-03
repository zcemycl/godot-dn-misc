class_name WaveSpawner
extends Node3D
## Spawns waves of enemies around the arena edge. Each wave is bigger;
## brutes join from wave 3. Talks to the rest of the game via GameEvents.

@export var enemy_scene: PackedScene
@export var grunt_stats: EnemyStats
@export var brute_stats: EnemyStats
@export var spawn_radius := 25.0
@export var first_wave_delay := 2.0
@export var time_between_waves := 2.5
@export var brutes_from_wave := 3
@export var health_growth_per_wave := 0.12

var wave := 0
var alive := 0

var _countdown := 0.0
var _running := true


func _ready() -> void:
	_countdown = first_wave_delay
	GameEvents.player_died.connect(func() -> void: _running = false)


func _process(delta: float) -> void:
	if not _running or alive > 0:
		return
	_countdown -= delta
	if _countdown <= 0.0:
		_start_wave()


func _start_wave() -> void:
	wave += 1
	var count := 2 + wave * 2
	for i in count:
		var brute := wave >= brutes_from_wave and i % 4 == 0
		_spawn(brute_stats if brute else grunt_stats)
	GameEvents.wave_started.emit(wave)
	GameEvents.enemy_count_changed.emit(alive)


func _spawn(stats: EnemyStats) -> void:
	var enemy := enemy_scene.instantiate() as Enemy
	enemy.stats = stats
	enemy.wave_multiplier = 1.0 + health_growth_per_wave * (wave - 1)
	var angle := randf() * TAU
	enemy.position = Vector3(cos(angle) * spawn_radius, 0.2, sin(angle) * spawn_radius)
	enemy.died.connect(_on_enemy_died)
	add_child(enemy)
	alive += 1


func _on_enemy_died(_enemy: Enemy) -> void:
	alive -= 1
	GameEvents.enemy_count_changed.emit(alive)
	if alive <= 0 and _running:
		GameEvents.wave_cleared.emit(wave)
		_countdown = time_between_waves
