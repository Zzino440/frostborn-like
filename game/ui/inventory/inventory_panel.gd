extends Control
## Schermata Zaino (bozza kit D del canvas UI, docs/ui.md): griglia 6×5 a sinistra con scheda dell'oggetto scelto,
## slot d'equipaggiamento attorno al posto del personaggio 3D. Per ora si equipaggia solo la mano destra.

const EQUIP_LEFT := ["Testa", "Torso", "Mani", "Gambe"]
const EQUIP_RIGHT := ["Piedi", "Schiena", "Mano dx", "Mano sx"]

var _player: Node
var _slots: Array[ItemSlot] = []
var _selected := 0
var _hand: ItemSlot

@onready var _grid: GridContainer = %Grid
@onready var _name: Label = %ItemName
@onready var _description: Label = %ItemDescription
@onready var _action: Button = %Action


func _ready() -> void:
	%Close.pressed.connect(hide)
	_action.pressed.connect(_on_action)
	for column: Array in [[%EquipLeft, EQUIP_LEFT], [%EquipRight, EQUIP_RIGHT]]:
		for part: String in column[1]:
			var slot := _equip_slot(part)
			column[0].add_child(slot)
			if part == "Mano dx":
				_hand = slot.get_child(1)
				_hand.pressed.connect(func(): _player.hold_item(null))


func bind(player: Node) -> void:
	_player = player
	for i in player.inventory.size:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(0, 80)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.pressed.connect(_select.bind(i))
		slot.drag_index = i
		slot.item_dropped.connect(_on_dropped.bind(i))
		_grid.add_child(slot)
		_slots.append(slot)
	player.inventory.changed.connect(_refresh)
	player.held_changed.connect(_refresh.unbind(1))
	_refresh()


func _select(index: int) -> void:
	_selected = index
	_refresh()


## L'oggetto spostato resta selezionato nella sua nuova casella.
func _on_dropped(from: int, to: int) -> void:
	_selected = to
	_player.inventory.move(from, to)


func _on_action() -> void:
	var item: ItemData = _player.inventory.slots[_selected].item
	_player.hold_item(null if item == _player.held else item)


func _refresh() -> void:
	var slots: Array = _player.inventory.slots
	for i in _slots.size():
		_slots[i].show_item(slots[i].item, slots[i].quantity, i == _selected)
	_hand.show_item(_player.held, 1, false)
	var item: ItemData = slots[_selected].item
	_name.text = item.display_name if item else "Tocca un oggetto per vederlo"
	_description.text = item.description if item else ""
	_action.visible = item != null and item.can_equip()
	_action.text = "Riponi" if item and item == _player.held else "Impugna"


## Slot d'equipaggiamento 72×72 con la parte del corpo scritta sopra.
func _equip_slot(part: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	var label := Label.new()
	label.text = part
	label.theme_type_variation = &"DimLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(72, 72)
	slot.show_item(null, 0, false)
	box.add_child(slot)
	return box
