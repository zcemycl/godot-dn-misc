extends Node3D
## Listens for GameEvents.damage_number and spawns floating text.

const DAMAGE_NUMBER := preload("res://effects/damage_number.tscn")


func _ready() -> void:
	GameEvents.damage_number.connect(_spawn)


func _spawn(world_position: Vector3, amount: int, color: Color, big: bool) -> void:
	var number := DAMAGE_NUMBER.instantiate() as DamageNumber
	number.setup(amount, color, big)
	number.position = world_position + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	add_child(number)
