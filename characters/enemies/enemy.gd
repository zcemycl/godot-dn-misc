class_name Enemy
extends CharacterBody3D
## A melee enemy. Its numbers come from an EnemyStats resource.
## State machine: CHASE -> ATTACK (wind-up, strike) -> CHASE,
## STUNNED when hit (interrupts attacks), DEAD at zero health.

signal died(enemy: Enemy)

enum State { CHASE, ATTACK, STUNNED, DEAD }

## Length of the wind-up section inside the "attack" animation.
const ANIM_WINDUP := 0.45

@export var stats: EnemyStats

## Set by the spawner before the enemy enters the tree (later waves are tougher).
var wave_multiplier := 1.0
var state: State = State.CHASE

var _target: Player
var _speed := 0.0
var _attack_cooldown := 0.0
var _stun_timer := 0.0
var _knockback := Vector3.ZERO
var _phase := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var model: Node3D = $Model
@onready var body: Node3D = $Model/Body
@onready var attack_hitbox: Hitbox = $Model/AttackHitbox
@onready var hurtbox: Hurtbox = $Model/Hurtbox
@onready var health_bar: MeshInstance3D = $Model/HealthBar
@onready var health: HealthComponent = $HealthComponent
@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var collision: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	_apply_stats()
	_target = get_tree().get_first_node_in_group("player") as Player
	_phase = randf() * TAU
	_attack_cooldown = randf_range(0.5, 1.5)
	health.health_changed.connect(_on_health_changed)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	anim.animation_finished.connect(_on_animation_finished)
	health_bar.visible = false


func _apply_stats() -> void:
	model.scale = Vector3.ONE * stats.model_scale
	# Shapes are shared resources: duplicate before resizing.
	var shape := (collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	shape.radius *= stats.model_scale
	shape.height *= stats.model_scale
	collision.shape = shape
	collision.position.y = shape.height / 2.0
	# Materials are "local to scene", so each enemy has its own copy.
	var skin := ($Model/Body/Torso as MeshInstance3D).material_override as StandardMaterial3D
	skin.albedo_color = stats.body_color
	var head := ($Model/Body/Head as MeshInstance3D).material_override as StandardMaterial3D
	head.albedo_color = stats.body_color.darkened(0.3)
	health.set_max_health(stats.max_health * wave_multiplier)
	_speed = stats.move_speed + randf_range(-0.3, 0.3)
	attack_hitbox.damage = stats.damage
	attack_hitbox.knockback_force = stats.knockback_force


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_attack_cooldown -= delta

	var target_alive := _target != null and not _target.is_dead()
	var to_target := Vector3.ZERO
	if target_alive:
		to_target = _target.global_position - global_position
		to_target.y = 0.0
	var distance := to_target.length()

	var planar := Vector3.ZERO
	match state:
		State.CHASE:
			if target_alive:
				_face(to_target, delta)
				if distance > stats.reach:
					planar = to_target.normalized() * _speed
				elif _attack_cooldown <= 0.0:
					_start_attack()
		State.ATTACK:
			pass  # committed: facing is locked so the player can dodge
		State.STUNNED:
			_stun_timer -= delta
			if _stun_timer <= 0.0:
				state = State.CHASE

	planar += _knockback
	_knockback = _knockback.lerp(Vector3.ZERO, minf(1.0, delta * 7.0))
	velocity.x = planar.x
	velocity.z = planar.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()

	if state == State.CHASE:
		var walking := planar.length() > 0.5
		body.position.y = (
			absf(sin(Time.get_ticks_msec() / 1000.0 * 9.0 + _phase)) * 0.08 if walking else 0.0
		)


func _face(direction: Vector3, delta: float) -> void:
	if direction.length() > 0.01:
		model.rotation.y = lerp_angle(
			model.rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * 6.0)
		)


func _start_attack() -> void:
	state = State.ATTACK
	_attack_cooldown = stats.attack_cooldown + randf() * 0.6
	anim.play(&"attack", -1, ANIM_WINDUP / stats.windup_time)
	HitFlash.flash(model, Color(1.0, 0.45, 0.0), stats.windup_time)  # telegraph


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"attack" and state == State.ATTACK:
		state = State.CHASE


func _interrupt_attack() -> void:
	anim.stop()
	attack_hitbox.active = false
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.visible = current > 0.0 and current < maximum
	health_bar.scale.x = maxf(0.0, current / maximum)


func _on_damaged(amount: float, knockback: Vector3) -> void:
	_knockback = knockback / stats.mass
	if state == State.ATTACK:
		_interrupt_attack()
	state = State.STUNNED
	_stun_timer = 0.3 / stats.mass
	HitFlash.flash(model, Color.WHITE, 0.15)
	GameEvents.damage_number.emit(
		global_position + Vector3.UP * (2.0 + stats.model_scale * 0.4),
		int(amount),
		Color(1.0, 0.9, 0.3),
		amount >= 40.0
	)


func _on_died() -> void:
	state = State.DEAD
	_interrupt_attack()
	health_bar.visible = false
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 1)
	hurtbox.set_deferred("monitorable", false)
	died.emit(self)
	GameEvents.enemy_killed.emit()
	var tween := create_tween()
	tween.tween_property(model, "rotation:x", -PI / 2.0, 0.35)
	tween.tween_property(model, "scale", Vector3.ZERO, 0.4)
	tween.tween_callback(queue_free)
