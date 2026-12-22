class_name QuickPicker
extends Control
## Scelta di uno slot rapido (docs/ui.md → «5 slot rapidi»): un riquadro sopra lo slot con le armi, il cibo e le cure che si hanno. Un
## tocco mette l'oggetto lì; «Automatico» lascia che lo slot si riempia da solo; un tocco fuori (o indietro) chiude.

signal picked(index: int, item: ItemData)

const COLUMNS := 5
const SIDE := 80
const GAP := 14.0                      ## dallo slot al riquadro

var _index := 0
var _panel := PanelContainer.new()
var _grid := GridContainer.new()
var _empty := Label.new()
var _auto := Button.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = preload("res://game/ui/theme/screen_theme.tres")
	hide()
	_panel.theme_type_variation = &"DetailPanel"
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 12)
	_panel.add_child(box)
	var title := Label.new()
	title.text = "Cosa tieni qui"
	title.theme_type_variation = &"NameLabel"
	box.add_child(title)
	_empty.text = "Nello zaino non hai armi, cibo o cure."
	_empty.theme_type_variation = &"DimLabel"
	box.add_child(_empty)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", 8)
	_grid.add_theme_constant_override(&"v_separation", 8)
	box.add_child(_grid)
	_auto.text = "Automatico"
	_auto.theme_type_variation = &"SecondaryButton"
	_auto.custom_minimum_size.y = 64
	_auto.focus_mode = FOCUS_NONE
	_auto.pressed.connect(_pick.bind(null))
	box.add_child(_auto)


func ask(index: int, options: Array[ItemData], current: ItemData, chosen: bool, beside: Control, player: Node) -> void:
	_index = index
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	show()
	for item in options:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(SIDE, SIDE)
		slot.pressed.connect(_pick.bind(item))
		_grid.add_child(slot)
		slot.show_item(item, player.inventory.get_item_count(item), item == current)
	_grid.visible = not options.is_empty()
	_empty.visible = options.is_empty()
	_auto.visible = chosen
	_panel.reset_size()
	var target := beside.get_global_rect()
	var place := Vector2(target.get_center().x - _panel.size.x / 2.0, target.position.y - GAP - _panel.size.y)
	_panel.position = place.clamp(Vector2(16, 16), size - _panel.size - Vector2(16, 16))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		hide()


func _pick(item: ItemData) -> void:
	hide()
	picked.emit(_index, item)
