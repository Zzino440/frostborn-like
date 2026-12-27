extends HBoxContainer
## I 5 slot rapidi dell'HUD (docs/ui.md): un tocco impugna l'arma (o la ripone), mangia o usa; pressione lunga, o tocco su uno slot
## vuoto = si sceglie cosa ci sta (QuickPicker). Finché non si sceglie si riempiono da soli: le armi da sinistra, cibo e cure da
## destra, sotto il pollice. Un oggetto non cambia posto finché lo si ha: il dito lo ritrova. Uno slot scelto resta suo anche
## quando è finito, spento e con «0». Usata una cura nello scontro, tutte le cure si fanno scure coi secondi che mancano alla
## prossima (Player.CURE_EVERY). Posti e scelte stanno nel salvataggio (`parts.quick_slots`).

const COUNT := 5
const SIDE := 72
const EMPTY_ALPHA := 0.45              ## slot scelto con l'oggetto finito
const VEIL := Color(0.03, 0.05, 0.07, 0.72)   ## sull'icona di una cura che aspetta, dall'alto: si scopre dal basso
const FONT := preload("res://assets/fonts/barlow/Barlow-Bold.ttf")

var slots: Array[ItemSlot] = []
var picker := QuickPicker.new()

var _player: Node
var _shown: Array[ItemData] = [null, null, null, null, null]
var _chosen: Array[bool] = [false, false, false, false, false]
var _swallow := false                  ## la pressione lunga ha già aperto la scelta: il rilascio non è un tocco
var _veils: Array[Control] = []        ## uno per slot, sopra l'icona
var _wait := 1.0                       ## secondi dell'attesa in corso, dall'inizio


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
		var veil := Control.new()
		veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.draw.connect(_draw_veil.bind(i))
		slot.add_child(veil)
		slot.move_child(veil, 0)           # sotto la quantità
		_veils.append(veil)
	set_process(false)
	get_parent().add_child.call_deferred(picker)
	picker.picked.connect(_choose)


func bind(player: Node) -> void:
	_player = player
	player.inventory.changed.connect(refresh)
	player.held_changed.connect(refresh.unbind(1))
	player.wear_changed.connect(refresh.unbind(2))
	player.cured.connect(_on_cured)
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


func _on_cured(wait: float) -> void:
	_wait = maxf(wait, 0.01)
	set_process(wait > 0.0)
	_redraw_veils()


func _process(_delta: float) -> void:
	_redraw_veils()


func _redraw_veils() -> void:
	for veil in _veils:
		veil.queue_redraw()


func _draw_veil(index: int) -> void:
	var left: float = _player.cure_left() if _player else 0.0
	var slot := slots[index]
	if left <= 0.0 or not slot.item or slot.item.heal <= 0.0:
		return
	var veil := _veils[index]
	var part := Vector2(1.0, clampf(left / _wait, 0.0, 1.0))
	if slot.icon:
		var box := slot.icon_rect()
		veil.draw_texture_rect_region(slot.icon, Rect2(box.position, box.size * part), Rect2(Vector2.ZERO, slot.icon.get_size() * part), VEIL)
	var seconds := str(ceili(left))
	var at := Vector2(0.0, veil.size.y * 0.5 + 10.0)
	veil.draw_string_outline(FONT, at, seconds, HORIZONTAL_ALIGNMENT_CENTER, veil.size.x, 28, 8, Color(0.05, 0.07, 0.09, 0.9))
	veil.draw_string(FONT, at, seconds, HORIZONTAL_ALIGNMENT_CENTER, veil.size.x, 28)


func refresh() -> void:
	if not _player:
		return
	_redraw_veils()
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
		slots[i].show_item(item, count if here and not item.can_equip() else 1, here and item == _player.held, _player.condition_of(item))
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
