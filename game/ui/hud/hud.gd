extends CanvasLayer
## HUD di gioco (bozza "Esplorazione" kit D del canvas UI, docs/ui.md): joystick, Zaino in basso al centro,
## Attacco e 5 slot rapidi in basso a destra. Si aggiorna coi segnali del giocatore, mai a ogni frame.
## Slot rapidi provvisori: i primi 5 oggetti da impugnare dello zaino, in ordine (assegnarli a mano: da fare).
## Tastiera: I/Tab zaino, Spazio attacco, 1–5 slot rapidi, 0 mani vuote.

const QUICK_COUNT := 5

var _player: Node
var _quick: Array[ItemSlot] = []

@onready var _attack: Button = %Attack
@onready var _inventory: Control = %InventoryPanel


func _ready() -> void:
	_inventory.hide()
	%Backpack.pressed.connect(_inventory.show)
	for i in QUICK_COUNT:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(64, 64)
		slot.on_hud = true
		slot.pressed.connect(_use_quick.bind(i))
		%QuickSlots.add_child(slot)
		_quick.append(slot)


func bind(player: Node) -> void:
	_player = player
	_attack.pressed.connect(player.attack)
	player.inventory.changed.connect(_refresh)
	player.held_changed.connect(_refresh.unbind(1))
	_inventory.bind(player)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo or not _player:
		return
	match key.keycode:
		KEY_I, KEY_TAB:
			_inventory.visible = not _inventory.visible
		KEY_SPACE:
			_player.attack()
		KEY_0:
			_player.hold_item(null)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_use_quick(key.keycode - KEY_1)


## Tocco su uno slot rapido: impugna l'oggetto, o lo ripone se è già in mano.
func _use_quick(index: int) -> void:
	var item := _quick[index].item
	if item:
		_player.hold_item(null if item == _player.held else item)


func _refresh() -> void:
	var items: Array[ItemData] = []
	for slot in _player.inventory.slots:
		if slot.item and slot.item.can_equip() and slot.item not in items:
			items.append(slot.item)
	for i in QUICK_COUNT:
		var item: ItemData = items[i] if i < items.size() else null
		_quick[i].show_item(item, 1, item != null and item == _player.held)
	# Con un'arma in mano il pulsante mostra solo la sua icona, grande; senza arma è un cerchio vuoto.
	var armed: bool = _player.can_attack()
	_attack.disabled = not armed
	_attack.icon = _player.held.icon if armed else null
