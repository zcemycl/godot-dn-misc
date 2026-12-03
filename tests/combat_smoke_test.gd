extends Node
## Automated smoke test: loads the arena, then checks that
## (1) the input map exists, (2) a sword swing damages an enemy,
## (3) an enemy attack damages the player. Prints PASS/FAIL lines.
## Run this scene (tests/combat_smoke_test.tscn) from the editor with F6,
## or headless: godot --headless --path . --scene res://tests/combat_smoke_test.tscn

const ARENA := preload("res://levels/arena.tscn")
const ENEMY := preload("res://characters/enemies/enemy.tscn")
const HANG_TIMEOUT_SEC := 15.0

var _failures := 0
var _finished := false


func _ready() -> void:
	get_tree().create_timer(HANG_TIMEOUT_SEC).timeout.connect(_on_hang_timeout)

	var arena := ARENA.instantiate()
	add_child(arena)
	var spawner := arena.get_node("WaveSpawner") as WaveSpawner
	spawner.set_process(false)  # no random waves during the test
	await get_tree().create_timer(0.5).timeout

	for action in [
		"move_forward",
		"move_back",
		"move_left",
		"move_right",
		"attack",
		"dodge",
		"turn_left",
		"turn_right"
	]:
		_check(InputMap.has_action(action), "input action '%s' exists" % action)

	var player := arena.get_node("Player") as Player
	var enemy := ENEMY.instantiate() as Enemy
	enemy.position = player.global_position + Vector3(0, 0.2, 1.4)  # straight ahead of the player
	arena.add_child(enemy)
	await get_tree().create_timer(0.3).timeout

	# Face the enemy (+Z): model faces yaw + PI, so yaw = PI.
	player.camera_rig.rotation.y = PI
	var enemy_hp := enemy.health.current
	player._request_attack()
	await get_tree().create_timer(0.6).timeout
	_check(
		enemy.health.current < enemy_hp,
		"sword swing damages enemy (%.0f -> %.0f)" % [enemy_hp, enemy.health.current]
	)

	var player_hp := player.health.current
	await get_tree().create_timer(3.0).timeout
	_check(
		player.health.current < player_hp,
		"enemy attack damages player (%.0f -> %.0f)" % [player_hp, player.health.current]
	)

	print("SMOKE TEST %s (%d failures)" % ["PASSED" if _failures == 0 else "FAILED", _failures])
	Engine.time_scale = 1.0
	_finished = true
	get_tree().quit(1 if _failures > 0 else 0)


func _on_hang_timeout() -> void:
	if _finished:
		return
	print("SMOKE TEST FAILED (hung after %.0fs)" % HANG_TIMEOUT_SEC)
	get_tree().quit(1)


func _check(ok: bool, label: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1
