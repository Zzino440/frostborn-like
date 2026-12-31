class_name WayNotches
extends Button
## In fondo alla fila di una famiglia di rune: le tre tacche della sua via, a 3, 5 e 8 rune, che si riempiono e si accendono
## incidendo. Toccandola si vede cosa fanno i passi (RunesTab).

const SIDE := Vector2(92.0, 68.0)
const NOTCH := Vector2(12.0, 30.0)
const OFF := Color(1.0, 1.0, 1.0, 0.14)
const NUMBER := 19

var way: WayData
var _carved := 0
var _ink := Ink.new()


func _init(data: WayData) -> void:
	way = data
	custom_minimum_size = SIDE
	focus_mode = Control.FOCUS_NONE
	tooltip_text = data.title


func show_way(carved: int, picked: bool) -> void:
	_carved = carved
	theme_type_variation = &"SlotSelected" if picked else &"Slot"
	queue_redraw()


## Lampo quando si apre un passo.
func flash() -> void:
	pivot_offset = size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2.ONE, 0.5).from(Vector2.ONE * 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"modulate", Color.WHITE, 0.8).from(Color(2.4, 2.6, 2.8))


func _draw() -> void:
	var font := get_theme_font(&"font", &"NameLabel")
	var before := 0
	for i in way.steps.size():
		var step := way.steps[i]
		var center := size.x * (i + 0.5) / way.steps.size() + (1 - i) * 5.0      # un po' più vicine del terzo giusto
		var area := Rect2(center - NOTCH.x * 0.5, 9.0, NOTCH.x, NOTCH.y)
		var full := clampf(float(_carved - before) / (step.runes - before), 0.0, 1.0)
		_notch(area, 1.0, OFF)
		if full > 0.0:
			_notch(area, full, Ink.ICE if full >= 1.0 else Color(Ink.ICE, 0.45))
		var text := str(step.runes)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER).x
		draw_string(font, Vector2(center - width * 0.5, size.y - 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER,
				Ink.ICE if full >= 1.0 else Color(1.0, 1.0, 1.0, 0.6))
		before = step.runes
	_ink.draw(self)


## Una tacca di coltello: appuntita sotto, piena dal basso fino a `share`.
func _notch(area: Rect2, share: float, color: Color) -> void:
	var top := area.end.y - area.size.y * share
	var tip := area.end.y - area.size.x * 0.6
	var points: Array[Vector2] = [Vector2(area.position.x, minf(top, tip)), Vector2(area.end.x, minf(top, tip)), Vector2(area.end.x, tip),
			Vector2(area.get_center().x, area.end.y), Vector2(area.position.x, tip)]
	if top > tip:                      # appena cominciata: solo la punta
		var half := (area.end.y - top) / (area.end.y - tip) * area.size.x * 0.5
		points = [Vector2(area.get_center().x - half, top), Vector2(area.get_center().x + half, top), Vector2(area.get_center().x, area.end.y)]
	elif is_equal_approx(top, tip):
		points = [points[0], points[1], points[3]]
	var colors: Array[Color] = []
	colors.resize(points.size())
	colors.fill(color)
	_ink.shape(points, colors)
