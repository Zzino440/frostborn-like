class_name DamageNumber
extends Label3D
## Numero del danno sopra il bersaglio: sale un po', sfuma e si toglie da solo. I colpi speciali (di sorpresa, il terzo di fila,
## una mossa, dopo una schivata) sono più grandi e dorati, le cure verdi, quelli presi dal PG rossi col meno davanti.

const DURATION := 0.7
const RISE := 0.6
const STRONG_COLOR := Color(1.0, 0.72, 0.3)
const HEAL_COLOR := Color(0.62, 0.86, 0.55)
const HURT_COLOR := Color("f0573c")   ## come la freccia di chi ti ha colpito da fuori schermo (FightFeedback.HIT)
const LINE := 1.05                    ## due colpi presi insieme: il numero di prima sale di una riga (altezze del carattere)

static var strong := false             ## acceso da Melee per il tempo di un colpo speciale

var _color := Ink.TEXT
var _big := false
var _lift := 0.0                      ## di quanto l'hanno spinto in su quelli arrivati dopo (pixel del testo)


static func spawn(parent: Node, at: Vector3, amount: float) -> void:
	var label := DamageNumber.new()
	label.text = str(roundi(amount))
	label._big = strong
	if strong:
		label._color = STRONG_COLOR
	label._show(parent, at)


## Quanto ha perso il PG; `heavy` = un colpo di quelli che lo spostano, grande. `parent` è lui: spinto via se lo porta dietro, se no
## resterebbe sopra chi l'ha colpito.
static func hurt(parent: Node, at: Vector3, amount: float, heavy: bool) -> void:
	var label := DamageNumber.new()
	label.text = "−%d" % maxi(roundi(amount), 1)
	label._color = HURT_COLOR
	label._big = heavy
	label._show(parent, at)
	for other in parent.get_children():    # uno sopra l'altro «−15» e «−14» si leggevano «−115»
		if other is DamageNumber and other != label and other._color == HURT_COLOR:
			other._make_room(label.font_size * LINE)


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


func _make_room(height: float) -> void:
	_lift += height
	create_tween().set_ignore_time_scale().tween_property(self, ^"offset:y", _lift, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	font = preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
	font_size = 50 if _big else 32
	outline_size = 11 if _big else 8
	modulate = _color
	outline_modulate = Ink.NIGHT
	var seconds := DURATION * (1.4 if _big else 1.0)
	var tween := create_tween().set_parallel()
	if _big:
		pixel_size = 0.0021
		tween.tween_property(self, ^"pixel_size", 0.0012, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:y", RISE, seconds).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, seconds * 0.5).set_delay(seconds * 0.5)
	tween.tween_property(self, "outline_modulate:a", 0.0, seconds * 0.5).set_delay(seconds * 0.5)
	tween.chain().tween_callback(queue_free)
