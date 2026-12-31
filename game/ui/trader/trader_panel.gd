extends ScreenPanel
## Gli scambi con Yrsa (docs/folk.md → «Yrsa»): in mezzo le cinque cose sulla coperta, a destra le tre che cerca. Un tocco sul
## prezzo e lo scambio è fatto; l'argento e la roba contano anche dai bauli della base. Si apre parlando con lei (Person).

const SLOT := 76.0
const ROW := 88.0
const BUTTON := Vector2(120.0, 66.0)

var _side := PersonSide.new()
var _goods := VBoxContainer.new()
var _wanted := VBoxContainer.new()


func _ready() -> void:
	super()
	_side.custom_minimum_size.x = 236.0        # qui servono le due colonne della roba
	%Body.add_child(_side)
	%Body.add_child(_column("Sulla coperta", _goods, 1.2))
	%Body.add_child(_column("Oggi cerca", _wanted, 1.0))


func _bound() -> void:
	Folk.changed.connect(refresh)
	_player.inventory.changed.connect(refresh)


## Chi ha parlato (Person): una riga nuova ogni volta che la si va a trovare.
func tell(data: PersonData) -> void:
	_side.tell(data, Folk.talk(data))
	Folk.seen_offers()


func _column(title: String, rows: VBoxContainer, share: float) -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = share
	column.add_theme_constant_override(&"separation", 8)
	column.add_child(_label(title, &"SectionLabel"))
	rows.add_theme_constant_override(&"separation", 10)
	column.add_child(rows)
	return column


func _refresh() -> void:
	%Silver.text = str(Folk.silver(_player))
	for rows: VBoxContainer in [_goods, _wanted]:
		for child in rows.get_children():
			rows.remove_child(child)
			child.queue_free()
	for offer in Folk.trader.offers:
		_goods.add_child(_offer(offer))
	for want in Folk.trader.wants:
		_wanted.add_child(_want(want))
	var note := _label("La roba cambia dopo ogni viaggio.", &"DimLabel")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wanted.add_child(note)


func _offer(offer: Dictionary) -> Control:
	var deal: bool = offer.kind == Trader.Kind.DEAL
	var uses := ItemUses.text(offer.item)
	var hint: String = "Occasione · %s" % offer.item.found.get_slice("\n", 0) if deal and offer.item.found else ("Occasione" if deal else "")
	if hint == "":
		hint = "Per: %s" % uses if uses else offer.item.description.get_slice(".", 0) + "."
	var why := Folk.why_not_buy(offer, _player)
	var button := _button(str(Trader.price(offer)), why == "")
	if why == "Preso":
		button.text = why
		button.icon = null
	elif why != "":
		button.tooltip_text = why
	button.pressed.connect(_on_buy.bind(offer))
	return _row(offer.item, offer.quantity, hint if why != "Zaino pieno" else why, Ink.SHORT if why == "Zaino pieno" else Ink.ICE if deal else Color.TRANSPARENT,
			button, offer.sold)


func _want(want: Dictionary) -> Control:
	var why := Folk.why_not_sell(want, _player)
	var button := _button("+%d" % Trader.pays(want), why == "")
	button.pressed.connect(_on_sell.bind(want))
	var have := Supplies.count(want.item, _player)
	return _row(want.item, want.quantity, why if want.left <= 0 else "Ne hai %d" % have, Ink.ICE if why == "" else Color.TRANSPARENT, button, want.left <= 0)


## Una riga: casella, nome e una spiegazione, il pulsante col prezzo.
func _row(item: ItemData, quantity: int, hint: String, color: Color, button: Button, faded: bool) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.custom_minimum_size.y = ROW
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 14)
	panel.add_child(line)
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(SLOT, SLOT)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(slot)
	slot.ready.connect(slot.show_item.bind(item, quantity, false))   # i colori della rarità vengono dal tema
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", -2)
	line.add_child(words)
	words.add_child(_label("%s ×%d" % [item.display_name, quantity] if quantity > 1 else item.display_name, &"Label"))
	var small := _label(hint, &"DimLabel", color)
	small.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(small)
	line.add_child(button)
	if faded:
		line.modulate.a = 0.45
	return panel


func _button(text: String, on: bool) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"AccentButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = BUTTON
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.text = text
	button.icon = Folk.SILVER.icon
	button.expand_icon = true
	button.add_theme_constant_override(&"icon_max_width", 48)
	for state: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_hover_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)          # è l'argento, non un segno: tiene i suoi colori
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.disabled = not on
	return button


func _on_buy(offer: Dictionary) -> void:
	if Folk.buy(offer, _player):
		%Coins.play()


func _on_sell(want: Dictionary) -> void:
	if Folk.sell(want, _player):
		%Coins.play()


func _label(text: String, variation: StringName, color := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color != Color.TRANSPARENT:
		label.add_theme_color_override(&"font_color", color)
	return label
