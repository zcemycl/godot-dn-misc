class_name DamageNumber
extends Label3D
## Floating combat text: rises, fades, then frees itself.


func setup(amount: int, color: Color, big: bool) -> void:
	text = str(amount)
	modulate = color
	font_size = 96 if big else 64


func _ready() -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y + 1.3, 0.7)
	tween.tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.2)
	tween.chain().tween_callback(queue_free)
