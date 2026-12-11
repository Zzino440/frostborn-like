extends Control
## Schermata Zaino (bozza kit D del canvas UI, docs/ui.md): griglia 6×5 a sinistra con scheda dell'oggetto scelto,
## slot d'equipaggiamento attorno al posto del personaggio 3D. Arma: uno slot unico, anche per armi in due parti
## come spada e scudo (docs/gameplay.md → "Slot arma unico"). Vestiti: Testa, Torso, Mani, Gambe, Piedi, uno per slot;
## Schiena non è ancora attiva. Sotto il personaggio le statistiche dell'equipaggiamento (pillole).

const EQUIP_LEFT := ["Testa", "Torso", "Mani", "Gambe"]
const EQUIP_RIGHT := ["Piedi", "Schiena", "Arma"]
const WEAR_SLOTS := {
	"Testa": ItemData.Slot.HEAD, "Torso": ItemData.Slot.CHEST, "Mani": ItemData.Slot.HANDS,
	"Gambe": ItemData.Slot.LEGS, "Piedi": ItemData.Slot.FEET,
}
const DOUBLE_TAP_MS := 350

var _player: Node
var _slots: Array[ItemSlot] = []
var _selected := 0
var _hand: ItemSlot
var _wear: Dictionary[int, ItemSlot] = {}   ## ItemData.Slot → slot del pannello
var _last_tap := 0
var _equip_taps: Dictionary[ItemSlot, int] = {}   ## ultimo tocco su ogni slot d'equipaggiamento
var _defense: Label
var _reduction: Label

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
				_hand.pressed.connect(_on_equip_pressed.bind(_hand, func(): _player.hold_item(null)))
			elif WEAR_SLOTS.has(part):
				var wear: ItemSlot = slot.get_child(1)
				_wear[WEAR_SLOTS[part]] = wear
				wear.pressed.connect(_on_equip_pressed.bind(wear, func(): _player.unwear(WEAR_SLOTS[part])))
	_defense = _pill("Difesa")
	_reduction = _pill("Riduzione")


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
	player.equipment.changed.connect(_refresh)
	_refresh()


## Secondo tocco sulla stessa casella entro DOUBLE_TAP_MS = come premere Impugna / Indossa.
## Tempi misurati qui e non con `double_click` dell'evento: così vale uguale per dito e mouse.
func _select(index: int) -> void:
	var now := Time.get_ticks_msec()
	var item: ItemData = _player.inventory.slots[index].item
	if index == _selected and now - _last_tap < DOUBLE_TAP_MS and item and (item.can_equip() or item.can_wear()):
		_on_action()
		now = 0                                 # un terzo tocco non conta come altro doppio
	_last_tap = now
	_selected = index
	_refresh()


## Doppio tocco su uno slot d'equipaggiamento pieno (Arma o vestito) = l'oggetto torna nello zaino.
func _on_equip_pressed(slot: ItemSlot, take_off: Callable) -> void:
	var now := Time.get_ticks_msec()
	if now - _equip_taps.get(slot, 0) < DOUBLE_TAP_MS:
		take_off.call()
		now = 0
	_equip_taps[slot] = now


## L'oggetto spostato resta selezionato nella sua nuova casella.
func _on_dropped(from: int, to: int) -> void:
	_selected = to
	_player.inventory.move(from, to)


func _on_action() -> void:
	var item: ItemData = _player.inventory.slots[_selected].item
	if item and item.can_wear():
		_player.wear_item(item)
	else:
		_player.hold_item(item)


func _refresh() -> void:
	var slots: Array = _player.inventory.slots
	for i in _slots.size():
		_slots[i].show_item(slots[i].item, slots[i].quantity, i == _selected)
	_hand.show_item(_player.held, 1, false)
	for slot in _wear:
		_wear[slot].show_item(_player.equipment.get_item(slot), 1, false)
	_defense.text = "%d" % _player.equipment.get_stat(StatModifier.Stat.DEFENSE)
	_reduction.text = "%d%%" % roundi(minf(_player.equipment.get_stat(StatModifier.Stat.DAMAGE_REDUCTION), Health.MAX_REDUCTION) * 100.0)
	var item: ItemData = slots[_selected].item
	_name.text = item.display_name if item else "Tocca un oggetto per vederlo"
	_description.text = item.description if item else ""
	_action.visible = item != null and (item.can_equip() or item.can_wear())
	_action.text = "Indossa" if item and item.can_wear() else "Impugna"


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


## Pillola delle statistiche sotto il personaggio («Difesa 3»): restituisce l'etichetta del valore.
func _pill(text: String) -> Label:
	var pill := PanelContainer.new()
	pill.theme_type_variation = &"Pill"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 5)
	pill.add_child(row)
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"DimLabel"
	row.add_child(label)
	var value := Label.new()
	value.theme_type_variation = &"NameLabel"
	value.add_theme_font_size_override(&"font_size", 14)
	row.add_child(value)
	%Stats.add_child(pill)
	return value
