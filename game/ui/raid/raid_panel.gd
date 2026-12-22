extends ScreenPanel
## Scheda «Assalto» (docs/gameplay.md → «Assalto»): si apre dal corno accanto al focolare o dal pannello del focolare. A sinistra i
## sette livelli, uno a gradino; in mezzo chi viene, quanta Forza ci vuole e cosa si vince; a destra come funziona. «Suona il
## corno» lo fa partire, «Non ora» chiude: non scade e non costa niente.

const FAME_ICON := preload("res://assets/third_party/game_icons/trophy.svg")
const FIRE_ICON := preload("res://assets/third_party/game_icons/campfire.svg")
const WALL_ICON := preload("res://assets/third_party/game_icons/wood_cabin.svg")
const WAVE_ICON := preload("res://assets/third_party/game_icons/crossed_axes.svg")
const ICE := Color("8fd6f2")
const AMBER := Color("e3a24a")
const GREEN := Color("9cc27a")
const RED := Color("e0705c")
const DIM := Color("8a949a")

var _raid: Raid
var _picked: RaidData                  ## livello mostrato (null = quello proposto)


func _bound() -> void:
	visibility_changed.connect(func() -> void:
		if not visible:
			_picked = null)


func _refresh() -> void:
	_raid = get_tree().get_first_node_in_group(Raid.GROUP) as Raid
	for child in %Body.get_children():
		%Body.remove_child(child)
		child.queue_free()
	if not _raid:
		return
	var shown := _picked if _picked else _raid.suggested()
	%Title.text = "Assalto"
	%Body.add_child(_levels(shown))
	%Body.add_child(_sheet(shown))
	%Body.add_child(_rules())


func _levels(shown: RaidData) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 288
	column.add_theme_constant_override(&"separation", 8)
	for raid in _raid.levels():
		var open := raid.level <= Hearth.level
		var beaten := raid.level in _raid.won
		var row := Button.new()
		row.theme_type_variation = &"ChoiceButton"
		row.toggle_mode = true
		row.button_pressed = raid == shown
		row.focus_mode = Control.FOCUS_NONE
		row.custom_minimum_size.y = 66
		row.pressed.connect(func() -> void:
			_picked = raid
			refresh())
		var line := HBoxContainer.new()
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		line.add_theme_constant_override(&"separation", 14)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
		var number := _label(str(raid.level), &"TitleLabel", AMBER if beaten else (ICE if open else DIM))
		number.custom_minimum_size.x = 26
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(number)
		var words := VBoxContainer.new()
		words.add_theme_constant_override(&"separation", -4)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(words)
		words.add_child(_label(raid.title, &"Label", Color.WHITE if open else DIM))
		words.add_child(_label("Respinto" if beaten else ("Forza %d" % raid.power if open else "Focolare %d" % raid.level),
				&"DimLabel", AMBER if beaten else DIM))
		column.add_child(row)
	return column


func _sheet(raid: RaidData) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	panel.add_child(box)
	box.add_child(_label(raid.title, &"TitleLabel"))
	box.add_child(_wrapped(raid.text, &"Label"))
	var mine: int = _player.power()
	var force := HBoxContainer.new()
	force.add_theme_constant_override(&"separation", 10)
	force.add_child(_label("Forza consigliata %d" % raid.power, &"Label"))
	force.add_child(_label("· la tua %d" % mine, &"Label", GREEN if mine >= raid.power else RED))
	box.add_child(force)
	var again := raid.level in _raid.won
	box.add_child(_label("Se il fuoco tiene" if again else "La prima volta che il fuoco tiene", &"SectionLabel"))
	box.add_child(_prizes(raid.spoils if again else raid.first_prize,
			(Raid.FAME_AGAIN if again else Raid.FAME_FIRST).x + (Raid.FAME_AGAIN if again else Raid.FAME_FIRST).y * raid.level))
	box.add_child(_wrapped("Nel baule accanto al fuoco: più fiamme restano accese, più è pieno." if again
			else "Le volte dopo: %d Fama e un baule di materiali." % (Raid.FAME_AGAIN.x + Raid.FAME_AGAIN.y * raid.level)))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	box.add_child(_buttons(raid))
	return panel


func _prizes(items: Dictionary, fame: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	for item: ItemData in items:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(76, 76)
		row.add_child(slot)
		slot.ready.connect(slot.show_item.bind(item, items[item], false))
	row.add_child(_icon(FAME_ICON, 44, AMBER))
	row.add_child(_label("+%d Fama" % fame, &"Label", AMBER))
	return row


func _buttons(raid: RaidData) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	var why := _raid.why_not(raid)
	var blow := Button.new()
	blow.theme_type_variation = &"AccentButton"
	blow.focus_mode = Control.FOCUS_NONE
	blow.custom_minimum_size.y = 68
	blow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blow.text = why if why else "Suona il corno"
	blow.disabled = why != ""
	blow.pressed.connect(func() -> void:
		hide()
		_raid.start(raid))
	row.add_child(blow)
	var later := Button.new()
	later.theme_type_variation = &"SecondaryButton"
	later.focus_mode = Control.FOCUS_NONE
	later.custom_minimum_size = Vector2(150, 68)
	later.text = "Non ora"
	later.pressed.connect(hide)
	row.add_child(later)
	return row


## Tre righe e basta: cosa vogliono, a cosa servono i muri, cosa si rischia.
func _rules() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.custom_minimum_size.x = 288
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 18)
	panel.add_child(box)
	box.add_child(_label("Come va", &"TitleLabel"))
	for rule: Array in [[WAVE_ICON, "Tre ondate dalla nebbia. Vengono per il fuoco: tienilo acceso."],
			[WALL_ICON, "Muri e porte li fermano finché reggono. Finito tutto, tornano su da soli."],
			[FIRE_ICON, "Se il fuoco si spegne o cadi, se ne vanno. Non porti via niente, ma non perdi la casa: ci riprovi."]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		var icon := _icon(rule[0], 40, AMBER)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
		row.add_child(_wrapped(rule[1]))
		box.add_child(row)
	return panel


func _label(text: String, variation: StringName, color := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color != Color.TRANSPARENT:
		label.add_theme_color_override(&"font_color", color)
	return label


func _wrapped(text: String, variation := &"DimLabel") -> Label:
	var label := _label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _icon(texture: Texture2D, side: int, color: Color) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.modulate = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
