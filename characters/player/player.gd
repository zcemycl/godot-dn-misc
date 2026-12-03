class_name Player
extends CharacterBody3D
## The player. Movement is camera-relative. Behaviour is a small state machine:
##   MOVE -> ATTACK (3-hit combo) / DODGE -> MOVE, and DEAD.
## Damage taken goes Hurtbox -> HealthComponent. Damage dealt comes from the
## SwordHitbox, which the AnimationPlayer switches on during each swing.

enum State { MOVE, ATTACK, DODGE, DEAD }

const COMBO_ANIMS := [&"swing_1", &"swing_2", &"swing_3"]
const COMBO_DAMAGE := [20.0, 20.0, 40.0]
const COMBO_KNOCKBACK := [5.0, 5.0, 10.0]
const COMBO_LUNGE := [6.0, 6.0, 9.0]
const BODY_MASK := 1 | 4    # collide with world + enemies
const DODGE_MASK := 1       # dodge passes through enemies

@export var camera_rig: CameraRig

@export_group("Movement")
@export var move_speed := 7.0
@export var attack_move_factor := 0.3

@export_group("Dodge")
@export var dodge_speed := 22.0
@export var dodge_duration := 0.22
@export var dodge_cooldown := 0.6

@export_group("Combat")
@export var combo_window := 0.45   ## seconds after a swing to continue the combo

var state: State = State.MOVE

var _combo_index := 0
var _combo_timer := 0.0
var _attack_queued := false
var _hit_this_swing := false
var _dodge_timer := 0.0
var _dodge_cooldown_timer := 0.0
var _dodge_dir := Vector3.ZERO
var _push := Vector3.ZERO   # lunges and knockback; decays every frame
var _bob_time := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var model: Node3D = $Model
@onready var head_pivot: Node3D = $Model/HeadPivot
@onready var sword_hitbox: Hitbox = $Model/SwordPivot/SwordHitbox
@onready var health: HealthComponent = $HealthComponent
@onready var anim: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	add_to_group("player")
	health.health_changed.connect(_on_health_changed)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	sword_hitbox.hit_landed.connect(_on_sword_hit)
	anim.animation_finished.connect(_on_animation_finished)
	anim.play(&"idle")
	_on_health_changed.call_deferred(health.current, health.max_health)


func is_dead() -> bool:
	return state == State.DEAD


func _unhandled_input(event: InputEvent) -> void:
	if state == State.DEAD:
		return
	if event.is_action_pressed("attack"):
		_request_attack()
	elif event.is_action_pressed("dodge"):
		_request_dodge()


func _physics_process(delta: float) -> void:
	_dodge_cooldown_timer = maxf(0.0, _dodge_cooldown_timer - delta)
	_combo_timer = maxf(0.0, _combo_timer - delta)
	if _combo_timer <= 0.0 and state != State.ATTACK:
		_combo_index = 0

	var move_dir := _get_move_direction()
	var planar := Vector3.ZERO
	match state:
		State.MOVE:
			planar = move_dir * move_speed
		State.ATTACK:
			planar = move_dir * move_speed * attack_move_factor
		State.DODGE:
			planar = _dodge_dir * dodge_speed
			_dodge_timer -= delta
			if _dodge_timer <= 0.0:
				_end_dodge()
		State.DEAD:
			pass
	planar += _push
	_push = _push.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))

	velocity.x = planar.x
	velocity.z = planar.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()
	_update_visuals(delta, move_dir)


func _get_move_direction() -> Vector3:
	if camera_rig == null:
		return Vector3.ZERO
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return camera_rig.to_world_direction(input)


func _facing() -> Vector3:
	return Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))


func _update_visuals(delta: float, move_dir: Vector3) -> void:
	if state == State.DEAD:
		return
	if camera_rig:
		model.rotation.y = camera_rig.get_yaw() + PI   # model is built facing +Z
		head_pivot.rotation.x = -camera_rig.look_pitch
	var lean := 0.5 if state == State.DODGE else 0.0
	model.rotation.x = lerpf(model.rotation.x, lean, minf(1.0, delta * 18.0))
	if state == State.MOVE and move_dir.length() > 0.1:
		_bob_time += delta
		model.position.y = absf(sin(_bob_time * 11.0)) * 0.07
	else:
		model.position.y = 0.0


# ---------------------------------------------------------------- attacking

func _request_attack() -> void:
	match state:
		State.MOVE:
			_start_swing()
		State.ATTACK:
			_attack_queued = true   # chain the next combo hit


func _start_swing() -> void:
	state = State.ATTACK
	_attack_queued = false
	_hit_this_swing = false
	var i := _combo_index
	_combo_index = (_combo_index + 1) % COMBO_ANIMS.size()
	var base_damage: float = COMBO_DAMAGE[i]
	var lunge: float = COMBO_LUNGE[i]
	sword_hitbox.damage = base_damage * randf_range(0.9, 1.2)
	sword_hitbox.knockback_force = COMBO_KNOCKBACK[i]
	sword_hitbox.hit_strength = 2 if i == COMBO_ANIMS.size() - 1 else 1
	_push = _facing() * lunge
	anim.stop()
	anim.play(COMBO_ANIMS[i])


func _on_animation_finished(anim_name: StringName) -> void:
	if state != State.ATTACK or not COMBO_ANIMS.has(anim_name):
		return
	_combo_timer = combo_window
	if _attack_queued:
		_start_swing()
	else:
		state = State.MOVE
		anim.play(&"idle", 0.08)


func _on_sword_hit(_hurtbox: Hurtbox) -> void:
	if _hit_this_swing:
		return   # one hitstop per swing, even if it hits several enemies
	_hit_this_swing = true
	GameEvents.hit_landed.emit(sword_hitbox.hit_strength)


# ---------------------------------------------------------------- dodging

func _request_dodge() -> void:
	if state == State.DODGE or state == State.DEAD or _dodge_cooldown_timer > 0.0:
		return
	var dir := _get_move_direction()
	if dir.length() < 0.1:
		dir = _facing()
	if state == State.ATTACK:   # dodging cancels an attack
		sword_hitbox.active = false
		_attack_queued = false
		anim.play(&"idle")
	_dodge_dir = dir.normalized()
	_dodge_timer = dodge_duration
	_dodge_cooldown_timer = dodge_cooldown
	health.make_invulnerable(dodge_duration + 0.1)
	collision_mask = DODGE_MASK
	state = State.DODGE


func _end_dodge() -> void:
	collision_mask = BODY_MASK
	state = State.MOVE


# ---------------------------------------------------------------- health

func _on_health_changed(current: float, maximum: float) -> void:
	GameEvents.player_health_changed.emit(current, maximum)


func _on_damaged(amount: float, knockback: Vector3) -> void:
	_push = knockback
	HitFlash.flash(model, Color(1, 0, 0), 0.3)
	GameEvents.camera_shake.emit(0.35)
	GameEvents.damage_number.emit(global_position + Vector3.UP * 2.3, int(amount), Color(1, 0.3, 0.3), false)


func _on_died() -> void:
	state = State.DEAD
	sword_hitbox.active = false
	anim.play(&"idle")
	var tween := create_tween()
	tween.tween_property(model, "rotation:x", -PI / 2.0, 0.5)
	tween.parallel().tween_property(model, "position:y", 0.3, 0.5)
	GameEvents.player_died.emit()
