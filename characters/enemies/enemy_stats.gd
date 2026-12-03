class_name EnemyStats
extends Resource
## Data for one enemy type. Make a new .tres to add an enemy type -
## no code changes needed.

@export var display_name := "Grunt"
@export var max_health := 55.0
@export var move_speed := 3.8
@export var damage := 10.0
@export var knockback_force := 7.0
## Distance at which the enemy starts its attack.
@export var reach := 1.5
## Wind-up before the strike (the window the player has to dodge).
@export var windup_time := 0.45
@export var attack_cooldown := 1.4
## Heavier enemies are knocked back and stunned less.
@export var mass := 1.0
@export var model_scale := 1.0
@export var body_color := Color(0.55, 0.12, 0.1)
