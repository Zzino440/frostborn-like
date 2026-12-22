extends HBoxContainer
## I 5 slot rapidi dell'HUD (docs/ui.md): un tocco impugna l'arma (o la ripone), mangia o usa; pressione lunga, o tocco su uno slot
## vuoto = si sceglie cosa ci sta (QuickPicker). Finché non si sceglie si riempiono da soli: le armi da sinistra, cibo e cure da
## destra, sotto il pollice. Un oggetto non cambia posto finché lo si ha: il dito lo ritrova. Uno slot scelto resta suo anche
## quando è finito, spento e con «0». Posti e scelte stanno nel salvataggio (`parts.quick_slots`).

const COUNT := 5
const SIDE := 72
const EMPTY_ALPHA := 0.45              ## slot scelto con l'oggetto finito

var slots: Array[ItemSlot] = []
var picker := QuickPicker.new()

var _player: Node
var _shown: Array[ItemData] = [null, null, null, null, null]
var _chosen: Array[bool] = [false, false, false, false, false]
var _swallow := false                  ## la pressione lunga ha già aperto la scelta: il rilascio non è un tocco


func _ready() -> void:
	for i in COUNT:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(SIDE, SIDE)
		slot.on_hud = true
		slot.tooltip = false           # qui la pressione lunga sceglie l'oggetto dello slot
		slot.long_press = true
		slot.pressed.connect(_tap.bind(i))
		slot.long_pressed.connect(func() -> void:
			_swallow = true
			_open_picker(i))
		slot.button_up.connect(func() -> void: if _swallow: set_deferred(&"_swallow", false))
		add_child(slot)
		slots.append(slot)
	get_parent().add_child.call_deferred(picker)
	picker.picked.connect(_choose)


func bind(player: Node) -> void:
	_player = player
	player.inventory.changed.connect(refresh)
	player.held_changed.connect(refresh.unbind(1))
	player.wear_changed.connect(refresh.unbind(2))
	SaveGame.register_part(&"quick_slots", _save_state, _restore)


func _exit_tree() -> void:
	SaveGame.unregister_part(&"quick_slots")


func _save_state() -> Dictionary:
	return {"items": _shown.map(func(item: ItemData) -> Variant: return item.resource_path if item else null), "chosen": _chosen}


func _restore(saved: Dictionary) -> void:
	var items: Array = saved.get("items", [])
	var chosen: Array = saved.get("chosen", [])
	for i in COUNT:
		var slot := LootContainer.read_slot([items[i], 1]) if i < items.size() and items[i] else null
		_shown[i] = slot.item if slot and fits(slot.item) else null
		_chosen[i] = _shown[i] != null and i < chosen.size() and chosen[i] == true
	refresh()


## Va in uno slot rapido: un'arma, o qualcosa che si mangia o si usa (gli zaini no: si aprono una volta sola).
static func fits(item: ItemData) -> bool:
	return item != null and (item.can_equip() or (item.can_use() and item.bag_size == 0))


## Un tocco (o i tasti 1–5): arma in mano o di nuovo nello zaino, cibo e cure usati. Slot vuoto: si sceglie cosa metterci.
func use(index: int) -> void:
	var item := slots[index].item
	if not item:
		_open_picker(index)
	elif item.can_equip():
		_player.hold_item(null if item == _player.held else item)
	else:
		_player.use_item(item)


func refresh() -> void:
	if not _player:
		return
	var owned: Array[ItemData] = []
	if _player.held and fits(_player.held):
		owned.append(_player.held)     # in mano non è più nello zaino
	for slot: Inventory.Slot in _player.inventory.slots:
		if fits(slot.item) and slot.item not in owned:
			owned.append(slot.item)
	for i in COUNT:
		if not _chosen[i] and _shown[i] not in owned:
			_shown[i] = null
	for item in owned:
		if item not in _shown:
			var free := _shown.find(null) if item.can_equip() else _shown.rfind(null)
			if free >= 0:
				_shown[free] = item
	for i in COUNT:
		var item := _shown[i]
		var count: int = _player.inventory.get_item_count(item) if item else 0
		var here := item != null and item in owned
		slots[i].show_item(item, count if here and not item.can_equip() else 1, here and item == _player.held, _condition(item))
		slots[i].disabled = false      # anche vuoto si tocca, per scegliere
		slots[i].modulate.a = 1.0 if here or not item else EMPTY_ALPHA


func _tap(index: int) -> void:
	if _swallow:
		_swallow = false
		return
	use(index)


func _open_picker(index: int) -> void:
	var options: Array[ItemData] = []
	if _player.held and fits(_player.held):
		options.append(_player.held)
	for slot: Inventory.Slot in _player.inventory.slots:
		if fits(slot.item) and slot.item not in options:
			options.append(slot.item)
	picker.ask(index, options, _shown[index], _chosen[index], slots[index], _player)


## `item` null = lo slot torna a riempirsi da solo. Un oggetto già in un altro slot si scambia di posto.
func _choose(index: int, item: ItemData) -> void:
	var before := _shown.find(item) if item else -1
	if before >= 0 and before != index:
		_shown[before] = _shown[index]
		_chosen[before] = _chosen[index]
	_shown[index] = item
	_chosen[index] = item != null
	refresh()
	slots[index].bump()
	SaveGame.save_soon()


## Quota di vita: quella dell'arma in mano, o del pezzo più consumato dello zaino (è quello che si usa).
func _condition(item: ItemData) -> float:
	if item and item == _player.held:
		return _player.held_condition()
	var slot: Inventory.Slot = _player.inventory.most_worn(item) if item and item.wears_out() else null
	return slot.condition() if slot else 1.0
