class_name RuneCard
extends PanelContainer
## La scheda di una runa: la sua pietra, il nome, cosa dice l'antico verso, cosa fa e, se tocca a lei, «Incidi»: si tiene premuto
## e lo scalpello scava il segno a tempo col suono. Sotto il nome della prossima c'è quanto manca al passo della via («Fra 2
## rune: Furia»): scegliere una runa è anche scegliere dove si va.

signal carving                         ## si comincia a premere: parte lo scalpello
signal let_go                          ## lasciata prima del tempo
signal carve_pressed(rune: RuneData)   ## incisa

const STONE := preload("res://game/ui/hero/rune_stone.tscn")
const HOLD := 0.9                      ## secondi da tenere premuto: poi, nel suono, la pietra batte e arrivano i corni
const BLOWS: Array[float] = [0.26, 0.51, 0.815]   ## i colpi di scalpello di rune_carve.ogg
const BITE := 14.0                     ## quanto in fretta il segno avanza dopo un colpo
const AFTERGLOW := 0.8                 ## la pietra appena incisa resta un momento, poi si volta sulla prossima
const SHORT := 0.25                    ## un tocco e via: il pulsante dice cosa fare
const WIDE := 320.0                    ## da questa larghezza la pietra è grande e il verso sta accanto, sotto il nome
const BIG := Vector2(116.0, 138.0)
const SMALL := Vector2(74.0, 88.0)

var _rune: RuneData
var _held := -1.0                      ## da quanto si tiene premuto (-1 = no)
var _resting := false                  ## la pietra appena incisa è ancora in mostra
var _asked: Array = []                 ## quello da mostrare: runa, prossima, se si può incidere
var _stone: RuneStone = STONE.instantiate()
var _names := VBoxContainer.new()
var _column := VBoxContainer.new()
var _title := Label.new()
var _state := Label.new()
var _meaning := Label.new()
var _text := Label.new()
var _carve := Button.new()
var _fill := Panel.new()


func _init() -> void:
	theme_type_variation = &"DetailPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 1.0
	custom_minimum_size.x = 200.0
	_column.add_theme_constant_override(&"separation", 8)
	add_child(_column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 14)
	_column.add_child(head)
	_stone.custom_minimum_size = SMALL
	head.add_child(_stone)
	_names.add_theme_constant_override(&"separation", -2)
	_names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(_names)
	_title.theme_type_variation = &"NameLabel"
	_state.theme_type_variation = &"DimLabel"
	_meaning.theme_type_variation = &"DimLabel"
	for label: Label in [_title, _state, _meaning, _text]:
		(_names if label == _title or label == _state else _column).add_child(label)
		if label != _title:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x = 1.0
			label.add_theme_constant_override(&"line_spacing", -1)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_carve.text = "Incidi"
	_carve.theme_type_variation = &"AccentButton"
	_carve.custom_minimum_size.y = 64.0
	_carve.focus_mode = Control.FOCUS_NONE
	_carve.button_down.connect(_press)
	_carve.button_up.connect(_release)
	_column.add_child(_carve)
	var ink := StyleBoxFlat.new()
	ink.bg_color = Color(1.0, 1.0, 1.0, 0.5)
	ink.set_corner_radius_all(6)
	_fill.add_theme_stylebox_override(&"panel", ink)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fill.anchor_right = 0.0
	_fill.hide()
	_carve.add_child(_fill)
	resized.connect(_fit)
	visibility_changed.connect(_release)


func _ready() -> void:
	set_process(false)


## `next` = la prossima della famiglia; `can_carve` = c'è una runa da spendere.
func show_rune(rune: RuneData, next: RuneData, can_carve: bool) -> void:
	_asked = [rune, next, can_carve]
	if not _resting:
		_write()


## Si sta incidendo, o la pietra appena incisa è ancora in mostra.
func is_busy() -> bool:
	return _held >= 0.0 or _resting


func _write() -> void:
	_rune = _asked[0]
	var next: RuneData = _asked[1]
	var carved: bool = Progress.has(_rune.id)
	if _held < 0.0:
		_stone.show_rune(_rune, carved)
	_title.text = _rune.title
	_state.theme_type_variation = &"DimLabel"
	_state.text = "Incisa" if carved else _toward_step(_rune) if _rune == next else "Dopo %s" % _before(_rune).title
	_meaning.text = _rune.meaning
	_text.text = _rune.text
	_carve.visible = _asked[2] and _rune == next


func _process(delta: float) -> void:
	var before := _held
	_held += delta
	var depth := 0.0
	for blow in BLOWS:
		if before < blow and _held >= blow:
			_stone.strike()
			Haptics.buzz(16)
		depth += 1.0 - exp(-BITE * maxf(_held - blow, 0.0))
	_stone.cut = depth / BLOWS.size()
	_fill.anchor_right = minf(_held / HOLD, 1.0)
	if _held >= HOLD:
		_finish()


func _press() -> void:
	if _resting:
		return
	_held = 0.0
	_fill.anchor_right = 0.0
	_fill.show()
	_carve.text = "Incidi"
	set_process(true)
	carving.emit()


## Il dito si alza, o il pannello si chiude, prima del tempo.
func _release() -> void:
	if _held < 0.0:
		return
	if _held < SHORT:
		_carve.text = "Tieni premuto"
	_stop()
	_stone.give_up()
	let_go.emit()


func _stop() -> void:
	_held = -1.0
	_fill.hide()
	set_process(false)


func _finish() -> void:
	_stop()
	_resting = true
	_stone.blaze()
	Haptics.buzz(45)
	carve_pressed.emit(_rune)
	var tween := create_tween()
	tween.tween_interval(AFTERGLOW)
	tween.tween_property(_stone, ^"scale:x", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_resting = false
		_write())
	tween.tween_property(_stone, ^"scale:x", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fit() -> void:
	var wide := size.x >= WIDE
	_stone.custom_minimum_size = BIG if wide else SMALL
	_text.add_theme_font_size_override(&"font_size", 22 if wide else 20)
	if wide != (_meaning.get_parent() == _names):
		_meaning.reparent(_names if wide else _column, false)
		if not wide:
			_column.move_child(_meaning, 1)


func _toward_step(rune: RuneData) -> String:
	var count: int = Progress.carved_in(rune.aett)
	var step: WayStepData = Progress.way_of(rune.aett).next_step(count)
	if step.runes - count > 1:
		return "Fra %d rune: %s" % [step.runes - count, step.title]
	_state.theme_type_variation = &"AccentLabel"
	return "Apre: %s" % step.title


func _before(rune: RuneData) -> RuneData:
	for other in Progress.runes():
		if other.aett == rune.aett and other.order == rune.order - 1:
			return other
	return rune
