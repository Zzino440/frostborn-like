extends Control
## Schermata Zaino (bozza kit D del canvas UI, docs/ui.md): griglia 6×5 a sinistra con scheda dell'oggetto scelto,
## slot d'equipaggiamento attorno al posto del personaggio 3D. Per ora si equipaggia solo l'arma:
## uno slot unico, anche per armi in due parti come spada e scudo (docs/gameplay.md → "Slot arma unico").

const EQUIP_LEFT := ["Testa", "Torso", "Mani", "Gambe"]
const EQUIP_RIGHT := ["Piedi", "Schiena", "Arma"]
const DOUBLE_TAP_MS := 350

var _player: Node
var _slots: Array[ItemSlot] = []
var _selected := 0
var _hand: ItemSlot
var _last_tap := 0
var _hand_tap := 0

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
			if part == "Arma":
				_hand = slot.get_child(1)
				_hand.pressed.connect(_on_hand_pressed)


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


## Secondo tocco sulla stessa casella entro DOUBLE_TAP_MS = come premere Impugna.
## Tempi misurati qui e non con `double_click` dell'evento: così vale uguale per dito e mouse.
func _select(index: int) -> void:
	var now := Time.get_ticks_msec()
	var item: ItemData = _player.inventory.slots[index].item
	if index == _selected and now - _last_tap < DOUBLE_TAP_MS and item and item.can_equip():
		_on_action()
		now = 0                                 # un terzo tocco non conta come altro doppio
	_last_tap = now
	_selected = index
	_refresh()


## Doppio tocco su «Arma» = l'oggetto torna nello zaino (come per impugnarlo).
func _on_hand_pressed() -> void:
	var now := Time.get_ticks_msec()
	if now - _hand_tap < DOUBLE_TAP_MS:
		_player.hold_item(null)
		now = 0
	_hand_tap = now


## L'oggetto spostato resta selezionato nella sua nuova casella.
func _on_dropped(from: int, to: int) -> void:
	_selected = to
	_player.inventory.move(from, to)


func _on_action() -> void:
	var item: ItemData = _player.inventory.slots[_selected].item
	_player.hold_item(item)


func _refresh() -> void:
	var slots: Array = _player.inventory.slots
	for i in _slots.size():
		_slots[i].show_item(slots[i].item, slots[i].quantity, i == _selected)
	_hand.show_item(_player.held, 1, false)
	var item: ItemData = slots[_selected].item
	_name.text = item.display_name if item else "Tocca un oggetto per vederlo"
	_description.text = item.description if item else ""
	_action.visible = item != null and item.can_equip()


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
