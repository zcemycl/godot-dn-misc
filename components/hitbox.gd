class_name Hitbox
extends Area3D
## The area that DOES damage. Only hurts while `active` is true, which is
## switched on and off by animation tracks (the attack's "active frames").
## Each Hurtbox is hit at most once per activation.

signal hit_landed(hurtbox: Hurtbox)

@export var damage := 10.0
@export var knockback_force := 5.0
## 1 = normal hit, 2 = heavy hit (stronger hitstop / shake).
@export var hit_strength := 1

var active := false:
	set(value):
		active = value
		_already_hit.clear()
		if active and is_inside_tree():
			for area in get_overlapping_areas():
				_try_hit(area)

var _already_hit: Array[Area3D] = []


func _ready() -> void:
	area_entered.connect(_try_hit)


func _try_hit(area: Area3D) -> void:
	if not active or not (area is Hurtbox) or _already_hit.has(area):
		return
	if area.owner == owner:
		return  # never hit yourself
	_already_hit.append(area)
	var source := owner as Node3D
	var dir := area.global_position - source.global_position
	dir.y = 0.0
	var knockback := dir.normalized() * knockback_force if dir.length() > 0.001 else Vector3.ZERO
	(area as Hurtbox).receive_hit(damage, knockback)
	hit_landed.emit(area as Hurtbox)
