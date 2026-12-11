class_name DamageNumber
extends Label3D
## Numero del danno sopra il bersaglio: sale un po', sfuma e si toglie da solo.

const DURATION := 0.7
const RISE := 0.6


static func spawn(parent: Node, at: Vector3, amount: float) -> void:
	var label := DamageNumber.new()
	label.text = str(roundi(amount))
	parent.add_child(label)
	label.global_position = at + Vector3(randf_range(-0.15, 0.15), 0.0, randf_range(-0.15, 0.15))


func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	fixed_size = true
	pixel_size = 0.0012
	font = preload("res://assets/fonts/barlow/Barlow-Bold.ttf")
	font_size = 28
	outline_size = 8
	modulate = Color(1.0, 0.93, 0.8)
	outline_modulate = Color(0.1, 0.07, 0.05)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position:y", RISE, DURATION).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, DURATION * 0.5).set_delay(DURATION * 0.5)
	tween.tween_property(self, "outline_modulate:a", 0.0, DURATION * 0.5).set_delay(DURATION * 0.5)
	tween.chain().tween_callback(queue_free)
