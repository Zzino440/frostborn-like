class_name DamageNumber
extends Label3D
## Numero del danno sopra il bersaglio: sale un po', sfuma e si toglie da solo. I colpi speciali (di sorpresa, il terzo di fila,
## una mossa, dopo una schivata) sono più grandi e dorati, le cure verdi.

const DURATION := 0.7
const RISE := 0.6
const STRONG_COLOR := Color(1.0, 0.72, 0.3)
const HEAL_COLOR := Color(0.62, 0.86, 0.55)

static var strong := false             ## acceso da Melee per il tempo di un colpo speciale

var _color := Color(1.0, 0.93, 0.8)
var _big := false


static func spawn(parent: Node, at: Vector3, amount: float) -> void:
	var label := DamageNumber.new()
	label.text = str(roundi(amount))
	label._big = strong
	if strong:
		label._color = STRONG_COLOR
	label._show(parent, at)


static func heal(parent: Node, at: Vector3, amount: float) -> void:
	var label := DamageNumber.new()
	label.text = "+%d" % roundi(amount)
	label._color = HEAL_COLOR
	label._show(parent, at)


## Una parola al posto del numero: quello che una via ha fatto da sola («Scorza −12»).
static func word(parent: Node, at: Vector3, text_shown: String, color: Color) -> void:
	var label := DamageNumber.new()
	label.text = text_shown
	label._color = color
	label._show(parent, at)


func _show(parent: Node, at: Vector3) -> void:
	parent.add_child(self)
	global_position = at + Vector3(randf_range(-0.15, 0.15), 0.0, randf_range(-0.15, 0.15))


func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	render_priority = 10               # sopra i lampi dei galdr
	outline_render_priority = 9
	fixed_size = true
	pixel_size = 0.0012
	font = preload("res://assets/fonts/barlow/Barlow-Bold.ttf")
	font_size = 44 if _big else 28
	outline_size = 11 if _big else 8
	modulate = _color
	outline_modulate = Color(0.1, 0.07, 0.05)
	var seconds := DURATION * (1.4 if _big else 1.0)
	var tween := create_tween().set_parallel()
	if _big:
		pixel_size = 0.0021
		tween.tween_property(self, ^"pixel_size", 0.0012, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:y", RISE, seconds).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, seconds * 0.5).set_delay(seconds * 0.5)
	tween.tween_property(self, "outline_modulate:a", 0.0, seconds * 0.5).set_delay(seconds * 0.5)
	tween.chain().tween_callback(queue_free)
