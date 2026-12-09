class_name ItemSlot
extends Button
## Uno slot di oggetto (zaino, slot rapidi, equipaggiamento): icona, quantità in basso a destra,
## nome al posto dell'icona finché l'oggetto non ne ha una. Vuoto = stile "disabled" del tema.

var item: ItemData
var on_hud := false                    ## sopra il mondo: fondo a vetro scuro (HudSlot) invece dello slot da pannello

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
