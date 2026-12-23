class_name SongCard
extends Button
## Un galdr nella linguetta «Urli»: segno, nome, cosa fa e in quanto torna; se non lo si conosce, la sagoma e dov'è la pietra.
## Il bordo acceso dice qual è sul pulsante; fuori dalla base non si tocca.

const UNKNOWN := Color(0.05, 0.07, 0.09, 0.75)

var _song: GaldrData
var _place: PlaceData
var _icon := TextureRect.new()
var _title := Label.new()
var _text := Label.new()
var _recharge := Label.new()


func _init(song: GaldrData, place: PlaceData) -> void:
	_song = song
	_place = place
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		pad.add_theme_constant_override(side, 14)
	add_child(pad)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	pad.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 12)
	column.add_child(head)
	_icon.custom_minimum_size = Vector2(56.0, 56.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture = song.icon
	head.add_child(_icon)
	_title.theme_type_variation = &"NameLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 1.0
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.theme_type_variation = &"DimLabel"
	_text.add_theme_constant_override(&"line_spacing", -1)
	column.add_child(_text)
	_recharge.theme_type_variation = &"DimLabel"
	column.add_child(_recharge)
	for part: Control in [pad, column, head, _icon, _title, _text, _recharge]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(home: bool) -> void:
	var known: bool = Progress.knows(_song.id)
	disabled = not known or not home
	theme_type_variation = &"SlotSelected" if _song.id == Progress.slots[0] else &"Slot"
	_icon.self_modulate = Color.WHITE if known else UNKNOWN
	_title.text = _song.title if known else "Da trovare"
	_text.text = _song.text if known else "La sua pietra è qui: %s." % _place.title
	_recharge.text = "Torna in %d s" % roundi(_song.recharge)
	_recharge.visible = known
