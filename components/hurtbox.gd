class_name Hurtbox
extends Area3D
## The area that can BE hit. Forwards hits to a HealthComponent.
## Put it on a "hurtbox" physics layer; Hitboxes scan that layer.

@export var health: HealthComponent


func receive_hit(damage: float, knockback: Vector3) -> void:
	if health:
		health.take_damage(damage, knockback)
