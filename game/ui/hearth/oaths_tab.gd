class_name OathsTab
extends HBoxContainer
## Linguetta «Giuramenti» del focolare (HearthPanel, docs/ui.md → «Focolare»): le regole che si possono promettere, una scheda
## l'una da toccare, e a destra il patto: quanto rende la Fama delle terre, cosa bisogna fare perché valga, e per ogni terra
## quanti se ne sono mantenuti insieme. «Giura al fuoco» li fissa per il prossimo viaggio; finché si è a casa si sciolgono.

signal swore                               ## giurato: il pannello si chiude e il fuoco divampa

const AMBER := Color("e3a24a")
const DIM := Color("8a949a")
const SEAL_ICON := preload("res://assets/ui/map/map_seal.svg")
const FADED := Color(0.78, 0.83, 0.86, 0.75)   ## il segno di una scheda non scelta
const NOT_YET := Color(1.0, 1.0, 1.0, 0.22)

var _picked: Array[OathData]
var _cards: Dictionary[OathData, Button] = {}
var _pact := VBoxContainer.new()


## `picked` è del pannello, che si ridisegna a ogni cosa che cambia nel gioco: qui si segnano le scelte.
func _init(picked: Array[OathData]) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 24)
	_picked = picked
	if not Hearth.oaths.sworn.is_empty():
		_picked.assign(Hearth.oaths.sworn)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"h_separation", &"v_separation"]:
		grid.add_theme_constant_override(side, 14)
	add_child(grid)
	for oath in Hearth.oaths.all():
		var card := _card(oath)
		_cards[oath] = card
		grid.add_child(card)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.custom_minimum_size.x = 348
	_pact.add_theme_constant_override(&"separation", 8)
	panel.add_child(_pact)
	add_child(panel)
	_refresh()


func _card(oath: OathData) -> Button:
	var card := Button.new()
	card.theme_type_variation = &"ChoiceButton"
	card.toggle_mode = true
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 200
	card.pressed.connect(_toggle.bind(oath))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	box.add_theme_constant_override(&"separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var title := _label(oath.title, &"TitleLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_label("+%d%%" % roundi(oath.fame * 100.0), &"NameLabel", AMBER))
	var sign_of := _icon(oath.icon, 72, Color.WHITE)
	sign_of.name = "Sign"
	sign_of.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(sign_of)
	box.add_child(_wrapped(oath.rule, &"Label"))
	box.add_child(_wrapped("«%s»" % oath.words))
	return card


## Uno in più di quanti se ne possono fare: esce quello scelto per primo.
func _toggle(oath: OathData) -> void:
	if oath in _picked:
		_picked.erase(oath)
	else:
		_picked.append(oath)
		if _picked.size() > Hearth.oaths.most():
			_picked.pop_front()
	_refresh()


func _refresh() -> void:
	var sworn := not Hearth.oaths.sworn.is_empty()
	for oath in _cards:
		_cards[oath].set_pressed_no_signal(oath in _picked)
		_cards[oath].find_child("Sign", true, false).modulate = AMBER if oath in _picked else FADED
		_cards[oath].mouse_filter = Control.MOUSE_FILTER_IGNORE if sworn else Control.MOUSE_FILTER_STOP
		_cards[oath].modulate.a = 0.45 if sworn and not oath in _picked else 1.0
	for child in _pact.get_children():
		_pact.remove_child(child)
		child.queue_free()
	_pact.add_child(_label("Hai giurato" if sworn else "Il patto", &"TitleLabel"))
	_pact.add_child(_wrapped("Vale nel prossimo viaggio nelle terre. Torna vivo con un sigillo e la parola è mantenuta. Se cadi, il di più è perso."))
	_pact.add_child(_label("Fama presa nelle terre", &"SectionLabel"))
	_pact.add_child(_label("+%d%%" % roundi(Oaths.worth(_picked) * 100.0) if _picked else "Scegline %s" % ("uno" if Hearth.oaths.most() == 1 else "fino a %d" % Hearth.oaths.most()),
			&"TitleLabel", AMBER if _picked else DIM))
	if Hearth.oaths.most() >= Oaths.DOUBLE_SEAL:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		var full := _picked.size() >= Oaths.DOUBLE_SEAL
		row.add_child(_icon(SEAL_ICON, 28, Color.WHITE if full else NOT_YET))
		row.add_child(_label("Il sigillo vale due" if full else "Con tre insieme il sigillo vale due", &"Label" if full else &"DimLabel"))
		_pact.add_child(row)
	_pact.add_child(_label("Mantenuti insieme", &"SectionLabel"))
	for place in Catalog.places():
		if Oaths.holds_in(place) and Progress.is_open(place):
			_pact.add_child(_land(place))
	var button := Button.new()
	button.theme_type_variation = &"SecondaryButton" if sworn else &"AccentButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 68
	button.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	button.text = "Sciogli il giuramento" if sworn else "Giura al fuoco"
	button.disabled = _picked.is_empty()
	button.pressed.connect(_on_pressed)
	_pact.add_child(button)


## Una terra e quanti giuramenti insieme si sono mantenuti lì: un anello per ognuno.
func _land(place: PlaceData) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 5)
	var title := _label(place.title, &"DimLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	for i in Hearth.oaths.most():
		row.add_child(_icon(Oaths.ICON, 20, AMBER if i < int(Hearth.oaths.best.get(place.id, 0)) else NOT_YET))
	return row


func _on_pressed() -> void:
	if Hearth.oaths.sworn.is_empty():
		Hearth.oaths.swear(_picked)
		swore.emit()
	else:
		Hearth.oaths.swear([])
		_picked.clear()
		_refresh()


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
	label.custom_minimum_size.x = 180.0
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
