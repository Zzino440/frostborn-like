class_name RuneCell
extends Button
## Una runa nel ramo della sua famiglia: incisa = accesa, la prossima = leggibile, con la cornice azzurra (che respira se c'è una
## runa da incidere), le altre appena visibili.

enum State { LATER, NEXT, READY, CARVED }

const SIDE := 68.0
const NOTCH := Vector2(14.0, 9.0)      ## il segno sotto le rune che aprono un passo della via
const BREATH := 1.8                    ## secondi di un respiro della cornice

var rune: RuneData
var _state := State.LATER
var _opens := false                    ## incidendola si apre un passo della via
var _light := Panel.new()              ## la casella accesa di una runa incisa
var _ring := Panel.new()               ## la cornice delle tre fra cui si sceglie


func _init(data: RuneData) -> void:
	rune = data
	theme_type_variation = &"Slot"
	custom_minimum_size = Vector2(SIDE, SIDE)
	size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_NONE
	icon = data.glyph
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tooltip_text = data.title
	for part: Panel in [_light, _ring]:
		part.theme_type_variation = &"TintFill" if part == _light else &"TintRing"
		part.self_modulate = Color(Ink.ICE, 0.0)
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	_opens = Progress.way_of(data.aett).steps.any(func(step: WayStepData) -> bool: return step.runes == data.order)


func _ready() -> void:
	set_process(_state == State.READY)


func show_state(state: State, picked: bool) -> void:
	_state = state
	var tint: Color = {State.LATER: Color(1.0, 1.0, 1.0, 0.24), State.NEXT: Color(1.0, 1.0, 1.0, 0.8),
			State.READY: Color.WHITE, State.CARVED: Ink.ICE}[state]
	for part: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_hover_pressed_color"]:
		add_theme_color_override(part, tint)
	set_process(state == State.READY)
	_light.self_modulate.a = 0.14 if state == State.CARVED else 0.0
	_ring.self_modulate.a = 0.5 if picked else 0.0
	queue_redraw()


func _process(_delta: float) -> void:
	var breath := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU / BREATH)
	_light.self_modulate.a = 0.12 * breath
	_ring.self_modulate.a = 0.6 + 0.4 * breath


## Lampo quando si incide: la cella si accende e si posa.
func flash() -> void:
	pivot_offset = size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2.ONE, 0.45).from(Vector2.ONE * 1.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"modulate", Color.WHITE, 0.6).from(Color(2.4, 2.6, 2.8))


func _draw() -> void:
	if _opens:
		var tip := Vector2(size.x * 0.5, size.y - 4.0)
		draw_colored_polygon(PackedVector2Array([tip, tip - NOTCH, tip + Vector2(NOTCH.x, -NOTCH.y)]),
				Ink.ICE if _state == State.CARVED else Color(1.0, 1.0, 1.0, 0.3))
