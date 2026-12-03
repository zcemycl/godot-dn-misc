class_name HealthComponent
extends Node
## Reusable health. Add to any character; connect to its signals.

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, knockback: Vector3)
signal died

@export var max_health := 100.0
## Seconds of invulnerability after taking a hit (0 = none).
@export var invulnerability_after_hit := 0.0

var current := 0.0
var is_dead := false
var _invulnerable_timer := 0.0


func _ready() -> void:
	current = max_health


func _process(delta: float) -> void:
	_invulnerable_timer = maxf(0.0, _invulnerable_timer - delta)


func set_max_health(value: float, refill := true) -> void:
	max_health = value
	if refill:
		current = value
	health_changed.emit(current, max_health)


func make_invulnerable(seconds: float) -> void:
	_invulnerable_timer = maxf(_invulnerable_timer, seconds)


func is_invulnerable() -> bool:
	return _invulnerable_timer > 0.0


func take_damage(amount: float, knockback := Vector3.ZERO) -> void:
	if is_dead or is_invulnerable():
		return
	current = maxf(0.0, current - amount)
	_invulnerable_timer = invulnerability_after_hit
	damaged.emit(amount, knockback)
	health_changed.emit(current, max_health)
	if current <= 0.0:
		is_dead = true
		died.emit()


func heal(amount: float) -> void:
	if is_dead:
		return
	current = minf(max_health, current + amount)
	health_changed.emit(current, max_health)
