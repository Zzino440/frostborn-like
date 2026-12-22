class_name StepCard
extends PanelContainer
## La scheda di un passo di una via: cosa fa e quante rune mancano. Sta al posto delle schede delle rune quando si toccano le tacche.

var _step: WayStepData
var _icon := TextureRect.new()
var _title := Label.new()
var _state := Label.new()
var _text := Label.new()
var _count := Label.new()
var _bar := ProgressBar.new()


func _init() -> void:
	theme_type_variation = &"DetailPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.x = 200.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 10)
	column.add_child(head)
	_icon.custom_minimum_size = Vector2(52.0, 52.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(_icon)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", -4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	_title.theme_type_variation = &"NameLabel"
	names.add_child(_title)
	names.add_child(_state)
	_text.add_theme_font_size_override(&"font_size", 22)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 1.0
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_text)
	_count.theme_type_variation = &"DimLabel"
	column.add_child(_count)
	_bar.theme_type_variation = &"CraftProgress"
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8.0
	column.add_child(_bar)


## `carved` = rune già incise della famiglia; `can_carve` = ce n'è una da spendere.
func show_step(step: WayStepData, way: WayData, carved: int, can_carve: bool) -> void:
	_step = step
	var open := carved >= step.runes
	var missing := step.runes - carved
	_icon.texture = step.icon
	_icon.modulate = RuneCell.ICE if open else Color(1.0, 1.0, 1.0, 0.55)
	_title.text = step.title
	_state.theme_type_variation = &"AccentLabel" if open or (missing == 1 and can_carve) else &"DimLabel"
	_state.text = "Aperto" if open else "Con la prossima runa" if missing == 1 else "Fra %d rune" % missing
	_text.text = step.text
	_text.modulate.a = 1.0 if open else 0.8
	_count.text = "Rune di %s: %d di %d" % [way.title.trim_prefix("Via di "), mini(carved, step.runes), step.runes]
	_bar.max_value = step.runes
	_bar.value = mini(carved, step.runes)


## Appena aperto: la scheda si accende e si posa.
func flash(step: WayStepData) -> void:
	if step != _step:
		return
	pivot_offset = size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2.ONE, 0.5).from(Vector2.ONE * 1.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"modulate", Color.WHITE, 1.1).from(Color(1.9, 2.1, 2.3))
