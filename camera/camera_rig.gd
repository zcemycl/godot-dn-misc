class_name CameraRig
extends Node3D
## Third-person camera rig.
##   CameraRig (this node) = yaw pivot, turns left/right and follows the target
##   └ Pitch              = fixed downward angle, so the view stays level
##     └ SpringArm3D      = keeps the camera from clipping through walls
##       └ Camera3D
## Mouse modes:
##   Steer (default) - cursor offset from screen centre turns the view.
##                     The cursor is never moved, so it works over remote desktop.
##   Lock  (M)       - classic captured-mouse look for local play.
## Vertical mouse only tilts the player's head (look_pitch); the view stays level.

@export var target: Node3D
@export var target_height := 1.6
@export var follow_speed := 12.0

@export_group("Turning")
@export var steer_mode := true
@export var steer_speed := 2.6  ## rad/s with the cursor at the window edge
@export var steer_deadzone := 0.12  ## centre area that does not turn (0..1)
@export var key_turn_speed := 2.2  ## Q / E, rad/s
@export var mouse_sensitivity := 0.0025  ## lock mode
@export var max_turn_speed := 6.0  ## hard cap on turn rate, rad/s
@export var head_pitch_limit := 0.7

@export_group("Zoom")
@export var min_distance := 3.5
@export var max_distance := 10.0

## Head tilt for the player to read (radians, + = up).
var look_pitch := 0.0
var mouse_active := false

var _target_yaw := 0.0
var _target_pitch := 0.0
var _turn_velocity := 0.0
var _shake := 0.0

@onready var _arm: SpringArm3D = $Pitch/SpringArm3D
@onready var _camera: Camera3D = $Pitch/SpringArm3D/Camera3D


func _ready() -> void:
	process_physics_priority = 10  # run after the player has moved this frame
	_target_yaw = rotation.y
	if target:
		global_position = target.global_position + Vector3.UP * target_height
		if target is CollisionObject3D:
			_arm.add_excluded_object((target as CollisionObject3D).get_rid())
	GameEvents.camera_shake.connect(_on_camera_shake)
	capture_mouse.call_deferred()


## Turns 2D move input (x = right, y = back, as from Input.get_vector)
## into a world-space direction relative to the camera.
func to_world_direction(input: Vector2) -> Vector3:
	var forward := -global_basis.z
	forward.y = 0.0
	var right := global_basis.x
	right.y = 0.0
	return (right.normalized() * input.x - forward.normalized() * input.y).limit_length(1.0)


func get_yaw() -> float:
	return rotation.y


func capture_mouse() -> void:
	mouse_active = true
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if steer_mode else Input.MOUSE_MODE_CAPTURED
	GameEvents.mouse_state_changed.emit(mouse_active, steer_mode)


func release_mouse() -> void:
	mouse_active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameEvents.mouse_state_changed.emit(mouse_active, steer_mode)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if mouse_active and not steer_mode:
			var motion := event as InputEventMouseMotion
			_target_yaw -= motion.relative.x * mouse_sensitivity
			_target_pitch = clampf(
				_target_pitch - motion.relative.y * mouse_sensitivity,
				-head_pitch_limit,
				head_pitch_limit
			)
	elif event is InputEventMouseButton and event.is_pressed():
		var button := event as InputEventMouseButton
		if not mouse_active:
			capture_mouse()
			get_viewport().set_input_as_handled()  # this click only grabs the mouse
		elif button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_arm.spring_length = maxf(min_distance, _arm.spring_length - 0.5)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_arm.spring_length = minf(max_distance, _arm.spring_length + 0.5)
	elif event.is_action_pressed("release_mouse"):
		release_mouse()
	elif event.is_action_pressed("toggle_mouse_mode"):
		steer_mode = not steer_mode
		if mouse_active:
			capture_mouse()
		GameEvents.show_message.emit(
			"Mouse: STEER mode (remote desktop)" if steer_mode else "Mouse: LOCK mode (local play)",
			1.5
		)


func _physics_process(delta: float) -> void:
	_follow_target(delta)
	_update_turning(delta)
	_update_shake(delta)


func _follow_target(delta: float) -> void:
	if target == null:
		return
	var goal := target.global_position + Vector3.UP * target_height
	global_position = global_position.lerp(goal, minf(1.0, delta * follow_speed))


func _update_turning(delta: float) -> void:
	# 1. desired turn speed from keys and cursor
	var want_turn := Input.get_axis("turn_right", "turn_left") * key_turn_speed
	if mouse_active and steer_mode:
		want_turn += _steer_from_cursor()
	# 2. ease the turn speed in and out (no sudden direction changes)
	_turn_velocity = lerpf(_turn_velocity, want_turn, minf(1.0, delta * 8.0))
	_target_yaw += _turn_velocity * delta
	# 3. rotate toward the target yaw, capped at max_turn_speed
	var diff := wrapf(_target_yaw - rotation.y, -PI, PI)
	var step := clampf(
		diff * minf(1.0, delta * 14.0), -max_turn_speed * delta, max_turn_speed * delta
	)
	rotation.y = wrapf(rotation.y + step, -PI, PI)
	_target_yaw = rotation.y + wrapf(_target_yaw - rotation.y, -PI, PI)
	look_pitch = lerpf(look_pitch, _target_pitch, minf(1.0, delta * 12.0))


## Joystick-style steering: returns a turn speed from the cursor position.
func _steer_from_cursor() -> float:
	var size := get_viewport().get_visible_rect().size
	var pos := get_viewport().get_mouse_position()
	if not Rect2(Vector2.ZERO, size).has_point(pos):
		return 0.0
	var ny := clampf((pos.y - size.y / 2.0) / (size.y / 2.0), -1.0, 1.0)
	_target_pitch = -ny * head_pitch_limit
	var nx := clampf((pos.x - size.x / 2.0) / (size.x / 2.0), -1.0, 1.0)
	var ax := absf(nx)
	if ax <= steer_deadzone:
		return 0.0
	return -signf(nx) * pow((ax - steer_deadzone) / (1.0 - steer_deadzone), 1.5) * steer_speed


func _update_shake(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta)
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.4
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.4


func _on_camera_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)
