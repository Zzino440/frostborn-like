class_name RuneStone
extends Control
## Una runa sulla sua pietra, nella scheda (RuneCard): da incidere è tracciata col gesso; lo scalpello la scava tratto per tratto,
## nell'ordine in cui si scrive (`RuneData.strokes`); incisa, il solco resta acceso d'azzurro.

const HALO := 14.0                     ## margine attorno alla pietra per l'alone: si disegna fuori dal riquadro

var cut := 0.0:                        ## quanto è scavato, 0–1
	set(value):
		cut = value
		_look.set_shader_parameter(&"cut", cut)
		%Chips.position = pen()
		%Sparks.position = %Chips.position

var _strokes := PackedVector2Array()

@onready var _look := material as ShaderMaterial


func _ready() -> void:
	_look.set_shader_parameter(&"halo", HALO)
	_look.set_shader_parameter(&"shift", randf())
	resized.connect(_fit)
	_fit()


func show_rune(rune: RuneData, carved: bool) -> void:
	_strokes = rune.strokes
	var lines := PackedVector4Array()
	for i in range(0, _strokes.size(), 2):
		lines.append(Vector4(_strokes[i].x, _strokes[i].y, _strokes[i + 1].x, _strokes[i + 1].y))
	_look.set_shader_parameter(&"count", lines.size())
	lines.resize(5)
	_look.set_shader_parameter(&"strokes", lines)
	_look.set_shader_parameter(&"lit", 1.0 if carved else 0.0)
	cut = 1.0 if carved else 0.0


## Dove sta lo scalpello, sulla pietra.
func pen() -> Vector2:
	if _strokes.is_empty():
		return size * 0.5
	var at := clampf(cut, 0.0, 0.999) * _strokes.size() * 0.5
	var side := minf(size.x * 1.2, size.y * 0.96)      # le misure dello shader
	return (size - Vector2.ONE * side) * 0.5 + _strokes[int(at) * 2].lerp(_strokes[int(at) * 2 + 1], fmod(at, 1.0)) * side


## Un colpo di scalpello: la pietra sussulta, volano schegge e scintille.
func strike() -> void:
	%Chips.restart()
	%Sparks.restart()
	pivot_offset = size * 0.5
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"scale", Vector2.ONE, 0.24).from(Vector2.ONE * 0.94)
	tween.tween_property(self, ^"rotation", 0.0, 0.24).from(randf_range(0.015, 0.035) * (1.0 if randf() < 0.5 else -1.0))
	tween.tween_method(_set_look.bind(&"heat"), 1.0, 0.3, 0.24).set_trans(Tween.TRANS_LINEAR)


## Finita: un lampo dal solco, che poi resta acceso.
func blaze() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"cut", 1.0, 0.06)
	tween.tween_method(_set_look.bind(&"heat"), 0.6, 0.0, 0.3)
	tween.tween_method(_set_look.bind(&"lit"), 0.0, 1.0, 0.1)
	tween.tween_method(_set_look.bind(&"flash"), 1.0, 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Lasciata a metà: torna il gesso, e la prossima volta si ricomincia.
func give_up() -> void:
	_set_look(0.0, &"heat")
	create_tween().tween_property(self, ^"cut", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_look(value: float, what: StringName) -> void:
	_look.set_shader_parameter(what, value)


func _fit() -> void:
	_look.set_shader_parameter(&"box", size + Vector2.ONE * HALO * 2.0)
	cut = cut
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-Vector2.ONE * HALO, size + Vector2.ONE * HALO * 2.0), Color.WHITE)
