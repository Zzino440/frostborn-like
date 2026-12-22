class_name GiftCard
extends Button
## Una delle forze fra cui scegliere (GiftPanel): segno grande, nome, cosa cambia.

var gift: GiftData
var _icon := TextureRect.new()


func _init(data: GiftData) -> void:
	gift = data
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		pad.add_theme_constant_override(side, 20)
	add_child(pad)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 14)
	pad.add_child(column)
	_icon.texture = data.icon
	_icon.custom_minimum_size = Vector2(140.0, 140.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(_icon)
	var title := Label.new()
	title.text = data.title
	title.theme_type_variation = &"TitleLabel"
	var text := Label.new()
	text.text = data.text
	text.add_theme_font_size_override(&"font_size", 22)
	for label: Label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 1.0
		column.add_child(label)
	text.custom_minimum_size.y = 90.0     # i nomi restano alla stessa altezza anche con testi di lunghezza diversa
	for part: Control in [pad, column, _icon, title, text]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_picked(picked: bool) -> void:
	theme_type_variation = &"SlotSelected" if picked else &"Slot"
	_icon.modulate = RuneCell.ICE if picked else Color.WHITE
