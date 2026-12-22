class_name RuneCard
extends PanelContainer
## La scheda di una runa: segno, nome, cosa dice l'antico verso, cosa fa, e «Incidi» se tocca a lei. Sotto il nome della prossima
## c'è quanto manca al passo della via («Fra 2 rune: Furia»): scegliere una runa è anche scegliere dove si va.

signal carve_pressed(rune: RuneData)

var _rune: RuneData
var _glyph := TextureRect.new()
var _title := Label.new()
var _state := Label.new()
var _meaning := Label.new()
var _text := Label.new()
var _carve := Button.new()


func _init() -> void:
	theme_type_variation = &"DetailPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 1.0
	custom_minimum_size.x = 200.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 10)
	column.add_child(head)
	_glyph.custom_minimum_size = Vector2(52.0, 52.0)
	_glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(_glyph)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", -4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	_title.theme_type_variation = &"NameLabel"
	names.add_child(_title)
	_state.theme_type_variation = &"DimLabel"
	names.add_child(_state)
	_meaning.theme_type_variation = &"DimLabel"
	_text.add_theme_font_size_override(&"font_size", 20)
	for label: Label in [_meaning, _text]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 1.0
		label.add_theme_constant_override(&"line_spacing", -1)
		column.add_child(label)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_carve.text = "Incidi"
	_carve.theme_type_variation = &"AccentButton"
	_carve.custom_minimum_size.y = 64.0
	_carve.focus_mode = Control.FOCUS_NONE
	_carve.pressed.connect(func() -> void: carve_pressed.emit(_rune))
	column.add_child(_carve)


## `next` = la prossima della famiglia; `can_carve` = c'è una runa da spendere.
func show_rune(rune: RuneData, next: RuneData, can_carve: bool) -> void:
	_rune = rune
	var carved: bool = Progress.has(rune.id)
	_glyph.texture = rune.glyph
	_glyph.modulate = RuneCell.ICE if carved else Color.WHITE
	_title.text = rune.title
	_state.theme_type_variation = &"DimLabel"
	_state.text = "Incisa" if carved else _toward_step(rune) if rune == next else "Dopo %s" % _before(rune).title
	_meaning.text = rune.meaning
	_text.text = rune.text
	_carve.visible = can_carve and rune == next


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
