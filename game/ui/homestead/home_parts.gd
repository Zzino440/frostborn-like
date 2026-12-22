class_name HomeParts
## I mattoni delle schede di casa (FolkPanel, WoodcutterCard, GardenPanel): riquadri, celle, pulsanti e scritte del kit
## (art/style-guide.md → «Interfaccia»). Solo funzioni statiche.

const AMBER := Color("e3a24a")
const GREEN := Color("9cc27a")
const DIM := Color("8a949a")
const SLOT := 92.0
const BUTTON := 68.0
const TICK_ON := preload("res://assets/ui/icons/ui_tick_on_base_icon_v01.svg")
const TICK_OFF := preload("res://assets/ui/icons/ui_tick_off_base_icon_v01.svg")


## Riquadro con un titolo; restituisce la colonna, il riquadro è suo padre.
static func section(title: String, tall := true) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	if tall:
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	panel.add_child(box)
	if title != "":
		box.add_child(label(title, &"TitleLabel"))
	return box


## Riquadro basso: icona, titolo e una frase, in fila.
static func fact(picture: Texture2D, title: String, text: String, tint := AMBER) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	panel.add_child(row)
	row.add_child(icon(picture, 56.0, tint))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	words.add_child(label(title, &"SectionLabel"))
	words.add_child(wrapped(text))
	return panel


static func icon(picture: Texture2D, side: float, tint := Color.WHITE) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = picture
	rect.custom_minimum_size = Vector2(side, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.modulate = tint
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func slot(item: ItemData, quantity: int, side := SLOT) -> ItemSlot:
	var out := ItemSlot.new()
	out.custom_minimum_size = Vector2(side, side)
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.ready.connect(out.show_item.bind(item, quantity, false))   # i colori della rarità vengono dal tema
	return out


static func cell(item: ItemData, quantity: int, text: String, variation := &"NameLabel", wide := 132.0) -> VBoxContainer:
	var out := VBoxContainer.new()
	out.custom_minimum_size.x = wide
	out.add_child(slot(item, quantity))
	var words := label(text, variation)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.add_child(words)
	return out


static func button(text: String, variation: StringName, on := true) -> Button:
	var out := Button.new()
	out.theme_type_variation = variation
	out.focus_mode = Control.FOCUS_NONE
	out.custom_minimum_size.y = BUTTON
	out.text = text
	out.disabled = not on
	return out


static func bar(value: float, most: float) -> ProgressBar:
	var out := ProgressBar.new()
	out.theme_type_variation = &"CraftProgress"
	out.show_percentage = false
	out.custom_minimum_size.y = 10.0
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.step = 0.001
	out.max_value = most
	out.value = value
	return out


static func wrapped(text: String, variation := &"Label") -> Label:
	var out := label(text, variation)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.custom_minimum_size.x = 1.0
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return out


static func label(text: String, variation: StringName, color := Color.TRANSPARENT) -> Label:
	var out := Label.new()
	out.text = text
	out.theme_type_variation = variation
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color != Color.TRANSPARENT:
		out.add_theme_color_override(&"font_color", color)
	return out


## «16 min», «1 h 20 min», «meno di un minuto».
static func time(seconds: float) -> String:
	var minutes := ceili(seconds / 60.0)
	if seconds < 60.0:
		return "meno di un minuto"
	if minutes < 60:
		return "%d min" % minutes
	return "%d h" % (minutes / 60) if minutes % 60 == 0 else "%d h %d min" % [minutes / 60, minutes % 60]
