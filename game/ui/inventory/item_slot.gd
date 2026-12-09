class_name ItemSlot
extends Button
## Uno slot di oggetto (zaino, slot rapidi, equipaggiamento): icona, quantità in basso a destra,
## nome al posto dell'icona finché l'oggetto non ne ha una. Vuoto = stile "disabled" del tema.

var item: ItemData
var on_hud := false                    ## sopra il mondo: fondo a vetro scuro (HudSlot) invece dello slot da pannello
var drag_index := -1                   ## >= 0: si trascina (dito o mouse) su un altro slot con drag_index

signal item_dropped(from: int)         ## un altro slot è stato lasciato qui sopra

var _quantity: Label


func _init() -> void:
	focus_mode = Control.FOCUS_NONE        # le frecce restano al movimento
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clip_text = true
	_quantity = Label.new()
	_quantity.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
	_quantity.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quantity.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_quantity.add_theme_font_size_override(&"font_size", 13)
	_quantity.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
	_quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quantity)


## Drag & drop integrato di Godot: col tocco funziona perché il tocco emula il mouse (default del progetto).
func _get_drag_data(_at: Vector2) -> Variant:
	if drag_index < 0 or item == null:
		return null
	var preview := TextureRect.new()
	preview.texture = icon
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = size
	preview.position = -size / 2
	preview.modulate.a = 0.8
	var anchor := Control.new()             # il preview segue il dito con l'icona centrata
	anchor.add_child(preview)
	set_drag_preview(anchor)
	return drag_index


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return drag_index >= 0 and data is int


func _drop_data(_at: Vector2, data: Variant) -> void:
	item_dropped.emit(data)


func show_item(new_item: ItemData, quantity: int, selected: bool) -> void:
	item = new_item
	disabled = item == null
	icon = item.icon if item else null
	text = item.display_name if item and not item.icon else ""
	_quantity.text = str(quantity) if quantity > 1 else ""
	if selected and item:
		theme_type_variation = &"HudSlotSelected" if on_hud else &"SlotSelected"
	else:
		theme_type_variation = &"HudSlot" if on_hud else &""
