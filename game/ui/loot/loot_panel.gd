extends Control
## Pannello Bottino (artboard «Bottino – kit D» del canvas UI, docs/ui.md → «Bottino»): zaino a sinistra (solo da vedere),
## contenitore a destra (cadavere ora, casse delle zone dopo). Doppio tocco su una casella del contenitore, o trascinarla
## sulla metà Zaino = la prende (un tocco solo la seleziona: niente prese per sbaglio),
## «Prendi tutto» prende quello che entra. La notifica «Raccolto» la fa l'HUD dal segnale Player.gathered.
## Si chiude con la X, allontanandosi oltre `container_reach` (+ CLOSE_MARGIN) o quando il contenitore si svuota.
## Baule della base (`LootContainer.keep`, artboard «Baule – kit D»): 20 caselle a 5 colonne, anche lo zaino si tocca
## (doppio tocco o trascinare sul baule = deposita), «Deposita uguali» (solo quello che nel baule c'è già) e «Deposita tutto»,
## «Ordina» per tutti e due; vuoto non chiude; il coperchio si apre e chiude col pannello (`open_lid` del corpo).
## Le cose dello zaino si distruggono anche da qui, come nello Zaino (docs/ui.md → «Distruggere oggetti nello Zaino»): cestino
## (tocco o trascinamento) e «Seleziona», con la stessa conferma. Quelle del contenitore no.
## La freccia su una casella = più Forza di quello che si porta (ItemSlot.show_better).
## Il sacco di una morte (DeathSack) può avere più caselle: griglia più fitta.
## Trascinare su una casella precisa (docs/ui.md → «Caselle a posto libero»): l'oggetto va lì, nello stesso lato
## (riordina) o dall'altro; casella occupata da altro = scambio. Nel cadavere non si deposita: un oggetto preso
## e lasciato su una casella dello zaino occupata da altro (o da un attrezzo uguale, che non si impila) va dove c'è posto.

const CLOSE_MARGIN := 0.6              ## metri oltre container_reach prima di chiudersi da solo
const DOUBLE_TAP := 0.4                ## secondi entro cui il secondo tocco sulla stessa casella la prende
const BAG := 1000                      ## indici delle caselle dello zaino (tocco e trascinamento): BAG + i
const VIBRATE_MS := 20                 ## vibrazione breve quando si distrugge (come lo Zaino)
const MAX_SLOTS := 20                  ## caselle del contenitore più grande (baule); un sacco più pieno aggiunge le sue

## Suono di posa per famiglia di oggetto (come lo Zaino); zaino pieno = rifiuto.
@export var place_sounds: Dictionary[ItemData.Sound, AudioStream] = {}
@export var reject_sound: AudioStream

var _player: Node
var _loot: LootContainer
var _selected := -1                    ## casella toccata una volta (bordo bianco): contenitore i, zaino BAG + i
var _selected_at := 0.0
var _bag: Array[ItemSlot] = []
var _slots: Array[ItemSlot] = []
var _was_visible := false
var _selecting := false                ## selezione multipla: i tocchi sullo zaino spuntano, il contenitore si spegne
var _checked: Dictionary[int, bool] = {}   ## caselle dello zaino spuntate
var _destroying: Array[int] = []       ## quelle in conferma
var _swallow_tap := false              ## la pressione lunga ha aperto la scheda: il rilascio non è un tocco


func _ready() -> void:
	%Close.pressed.connect(hide)
	%TakeAll.pressed.connect(_take_all)
	%PutAll.pressed.connect(_put_all)
	%PutSame.pressed.connect(_put_same)
	%SortBag.pressed.connect(func() -> void:
		_player.inventory.sort()
		_play(place_sounds.get(ItemData.Sound.CLOTH)))
	%SortLoot.pressed.connect(func() -> void:
		if _valid():
			_loot.sort()
			_play(place_sounds.get(ItemData.Sound.CLOTH)))
	%Select.toggled.connect(_set_selecting)
	%SelectCancel.pressed.connect(_set_selecting.bind(false))
	%SelectDestroy.pressed.connect(func() -> void: _ask_destroy(_checked.keys()))
	%Trash.pressed.connect(func() -> void: _ask_destroy([_selected - BAG]))
	%Trash.set_drag_forwarding(Callable(), _trash_can_drop, _trash_drop)
	%DestroyDialog.confirmed.connect(_on_destroy_confirmed)
	visibility_changed.connect(_on_visibility_changed)
	visibility_changed.connect(_play_open_close, CONNECT_DEFERRED)
	_add_loot_slots(MAX_SLOTS)
	set_process(false)


func _add_loot_slots(count: int) -> void:
	for i in range(_slots.size(), count):
		var slot := ItemSlot.new()
		slot.pressed.connect(_tap.bind(i))
		slot.drag_index = i                    # trascinato sulla metà Zaino: lo prende (_drop_on_bag)
		slot.item_dropped.connect(_drop_on_loot_slot.bind(i))
		%LootGrid.add_child(slot)
		_slots.append(slot)


func bind(player: Node) -> void:
	_player = player
	_add_bag_slots()
	player.inventory.changed.connect(_refresh)
	# Rilascio fuori dalle caselle (spazi tra le caselle, intestazione): la colonna lo prende e va dove c'è posto.
	%BagGrid.get_parent().set_drag_forwarding(Callable(), _can_drop_on_bag, _drop_on_bag)
	%LootGrid.get_parent().set_drag_forwarding(Callable(), _can_drop_on_loot, _drop_on_loot)


## Apre il pannello sul contenitore (Player.container_opened). Lo mostra l'HUD.
func open(loot: LootContainer) -> void:
	_set_loot(loot)
	_refresh()


func _set_loot(loot: LootContainer) -> void:
	if _loot and is_instance_valid(_loot):
		_loot.changed.disconnect(_refresh)
		if _loot.emptied.is_connected(hide):
			_loot.emptied.disconnect(hide)
		if _loot.get_parent().has_method(&"open_lid"):
			_loot.get_parent().open_lid(false)
	_loot = loot
	_selected = -1
	_set_selecting(false)
	%DestroyDialog.hide()
	var chest := loot != null and loot.keep
	if loot:
		loot.changed.connect(_refresh)
		if not chest:
			loot.emptied.connect(hide)
		var body := loot.get_parent()
		var chest_name: String = body.title if body is StaticBody3D and "title" in body else "Baule" if body.has_method(&"open_lid") else "Bottino"
		%Title.text = chest_name
		if body.has_meta(&"piece"):
			%LootTitle.text = body.get_meta(&"piece").display_name
		elif body is DeathSack:
			%LootTitle.text = body.title
		else:
			%LootTitle.text = body.health.display_name if body is Enemy else chest_name
		if body.has_method(&"open_lid"):
			body.open_lid(true)
	# Baule: caselle come lo zaino (80 px, 5 colonne), zaino toccabile, Deposita. Sacco pieno: 7 colonne più piccole.
	var count := loot.inventory.slots.size() if loot else 0
	var full := count > MAX_SLOTS
	_add_loot_slots(count)
	var side := 68 if full else 80 if chest else 96
	%LootGrid.columns = 7 if full else 5 if chest else 4
	%LootGrid.add_theme_constant_override(&"h_separation", 8 if chest or full else 14)
	%LootGrid.add_theme_constant_override(&"v_separation", 8 if chest or full else 14)
	for slot in _slots:
		slot.custom_minimum_size = Vector2(side, side)
	%Trash.size_flags_horizontal = SIZE_SHRINK_END | (0 if chest else SIZE_EXPAND)   # senza Deposita sta in fondo a destra
	%SortLoot.visible = chest
	%ChestHint.visible = chest
	%Hint.text = "" if chest else "Tocca due volte o trascina nello Zaino"


func _take(index: int) -> void:
	if not _valid():
		return
	var item := _loot.inventory.slots[index].item
	if item and _loot.take(index, _player) > 0:
		_play(place_sounds.get(item.sound_family()))
	elif item:
		_play(reject_sound)


func _put(index: int) -> void:
	if not _valid() or not _loot.keep:
		return
	var item: ItemData = _player.inventory.slots[index].item
	if item and _loot.put(index, _player) > 0:
		_play(place_sounds.get(item.sound_family()))
	elif item:
		_play(reject_sound)


## Primo tocco: seleziona; secondo tocco sulla stessa casella entro DOUBLE_TAP: la sposta dall'altra parte.
func _tap(index: int) -> void:
	if _swallow_tap:
		_swallow_tap = false
		return
	if _selecting:
		if index >= BAG and _bag_item(index - BAG):
			if not _checked.erase(index - BAG):
				_checked[index - BAG] = true
			_refresh()
		return
	var now := Time.get_ticks_msec() / 1000.0
	if index == _selected and now - _selected_at <= DOUBLE_TAP:
		_selected = -1
		if index >= BAG:
			_put(index - BAG)
		else:
			_take(index)
	else:
		_selected = index
		_selected_at = now
	_refresh()


func _bag_item(index: int) -> ItemData:
	return _player.inventory.slots[index].item if index >= 0 and index < _player.inventory.slots.size() else null


## Selezione multipla accesa o spenta («Seleziona», Annulla): accesa non si trascina e non si prende.
func _set_selecting(on: bool) -> void:
	_selecting = on
	_checked.clear()
	%Select.set_pressed_no_signal(on)
	for i in _bag.size():
		_bag[i].drag_index = -1 if on else BAG + i
	for i in _slots.size():
		_slots[i].drag_index = -1 if on else i
	%LootGrid.modulate = Color(0.45, 0.45, 0.45) if on else Color.WHITE
	_refresh()


## Apre la conferma per le caselle dello zaino date (quelle vuote si saltano).
func _ask_destroy(indices: Array) -> void:
	_destroying.assign(indices.filter(func(i: int) -> bool: return _bag_item(i) != null))
	_destroying.sort()
	if not _destroying.is_empty():
		%DestroyDialog.ask(_destroying.map(func(i: int) -> Inventory.Slot: return _player.inventory.slots[i]))


func _on_destroy_confirmed(quantity: int) -> void:
	var amounts: Dictionary[int, int] = {}
	for i in _destroying:
		amounts[i] = quantity if _destroying.size() == 1 else _player.inventory.slots[i].quantity
	_destroying.clear()
	_set_selecting(false)
	_player.inventory.remove_at(amounts)
	_play(reject_sound)
	Haptics.buzz(VIBRATE_MS)


func _trash_can_drop(_at: Vector2, data: Variant) -> bool:
	return data is int and data >= BAG and not _selecting


func _trash_drop(_at: Vector2, data: Variant) -> void:
	_selected = data
	_refresh()
	_ask_destroy([data - BAG])


## Mentre si trascina una casella dello zaino il cestino si accende.
func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		%TrashHint.visible = _trash_can_drop(Vector2.ZERO, get_viewport().gui_get_drag_data())
	elif what == NOTIFICATION_DRAG_END:
		%TrashHint.visible = false


func _can_drop_on_bag(_at: Vector2, data: Variant) -> bool:
	return data is int and data < BAG and _valid() and _loot.inventory.slots[data].item != null


## Una casella del contenitore lasciata sullo zaino (colonna o casella): la prende.
func _drop_on_bag(_at: Vector2, data: Variant) -> void:
	if data is int and data < BAG:
		_take(data)


## Lasciata sulla casella `to` dello zaino: dallo zaino riordina, dal contenitore la prende proprio lì.
func _drop_on_bag_slot(from: int, to: int) -> void:
	if not _valid():
		return
	_selected = -1
	var target: Inventory.Slot = _player.inventory.slots[to]
	if from >= BAG:
		var item: ItemData = _player.inventory.slots[from - BAG].item
		_player.inventory.move(from - BAG, to)
		if from - BAG != to:
			_play(place_sounds.get(item.sound_family()))
		return
	var item := _loot.inventory.slots[from].item
	if target.item and (target.item != item or item.max_stack == 1) and not _loot.keep:
		_take(from)                            # lo scambio metterebbe nel cadavere un oggetto dello zaino
	elif item and _loot.take_to(from, _player, to) > 0:
		_play(place_sounds.get(item.sound_family()))
	else:
		_play(reject_sound)


## Lasciata sulla casella `to` del contenitore: dal contenitore riordina, dallo zaino deposita proprio lì (solo baule).
func _drop_on_loot_slot(from: int, to: int) -> void:
	if not _valid():
		return
	_selected = -1
	if from < BAG:
		var item := _loot.inventory.slots[from].item
		_loot.arrange(from, to)
		if from != to:
			_play(place_sounds.get(item.sound_family()))
	elif _loot.keep and _loot.put_to(from - BAG, _player, to) > 0:
		_play(place_sounds.get(_loot.inventory.slots[to].item.sound_family()))
	else:
		_play(reject_sound)


func _can_drop_on_loot(_at: Vector2, data: Variant) -> bool:
	return data is int and data >= BAG and _valid() and _loot.keep and _player.inventory.slots[data - BAG].item != null


## Una casella dello zaino lasciata sul baule (colonna o casella): la deposita.
func _drop_on_loot(_at: Vector2, data: Variant) -> void:
	if data is int and data >= BAG:
		_put(data - BAG)


func _put_all() -> void:
	if not _valid() or not _loot.keep:
		return
	var before := _loot.to_save()
	var first: ItemData
	for slot in _player.inventory.slots:
		if slot.item:
			first = slot.item
			break
	_loot.put_all(_player)
	if _loot.to_save() == before:
		_play(reject_sound)                    # baule pieno o zaino vuoto: non è entrato nulla
	elif first:
		_play(place_sounds.get(first.sound_family()))


## Solo le cose di cui nel baule c'è già una pila: si svuota lo zaino senza pensarci, attrezzi e provviste nuove restano.
func _put_same() -> void:
	if not _valid() or not _loot.keep:
		return
	_play(place_sounds.get(ItemData.Sound.MATERIAL) if _loot.put_same(_player) > 0 else reject_sound)


func _take_all() -> void:
	if not _valid():
		return
	var before := _loot.to_save()
	_loot.take_all(_player)
	if is_instance_valid(_loot) and _loot.to_save() == before:
		_play(reject_sound)                    # zaino pieno: non è entrato nulla
	else:
		var first: Array = before.filter(func(e: Variant) -> bool: return e != null)
		if not first.is_empty():
			_play(place_sounds.get(load(first[0][0]).sound_family()))


func _valid() -> bool:
	return _player != null and _loot != null and is_instance_valid(_loot) and not _loot.is_queued_for_deletion()


## Allontanandosi (o se il cadavere sparisce) si chiude da solo.
func _process(_delta: float) -> void:
	if not _valid():
		hide()
		return
	var body := _loot.get_parent() as Node3D
	var flat: Vector3 = body.global_position - _player.global_position
	flat.y = 0.0
	if flat.length() > _player.container_reach + CLOSE_MARGIN:
		hide()


func _refresh() -> void:
	if not _player or not is_visible_in_tree():   # chiuso: si aggiorna all'apertura (ogni cambio arma costava ~4 ms)
		return
	var slots: Array = _player.inventory.slots
	_add_bag_slots()
	for i in _bag.size():
		var ticked: bool = _checked.has(i) and slots[i].item != null
		_bag[i].show_item(slots[i].item, slots[i].quantity, ticked if _selecting else BAG + i == _selected and slots[i].item != null, slots[i].condition())
		_bag[i].show_tick(int(ticked) if _selecting and slots[i].item else -1)
		_bag[i].modulate.a = 0.45 if _selecting and not slots[i].item else 1.0
		_bag[i].show_better(ItemTooltip.is_better(slots[i].item))
	%Count.text = "%d / %d slot" % [slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0), slots.size()]
	var loot_slots: Array = _loot.inventory.slots if _valid() else []
	for i in _slots.size():
		var slot: Inventory.Slot = loot_slots[i] if i < loot_slots.size() else null
		_slots[i].visible = i < (loot_slots.size() if _valid() else LootContainer.SIZE)
		_slots[i].show_item(slot.item if slot else null, slot.quantity if slot else 0, i == _selected and slot != null and slot.item != null, slot.condition() if slot else 1.0)
		_slots[i].show_better(ItemTooltip.is_better(slot.item if slot else null))
	%TakeAll.disabled = not _valid() or _loot.is_empty() or _selecting
	_show_actions()
	if _valid() and _loot.keep:
		var used: int = loot_slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0)
		%Hint.text = "%d / %d slot" % [used, loot_slots.size()]
		%PutAll.disabled = slots.all(func(s: Inventory.Slot) -> bool: return s.is_empty())
		%PutSame.disabled = not slots.any(func(s: Inventory.Slot) -> bool: return s.item and s.item.max_stack > 1 and _loot.inventory.has_item(s.item))


## Sotto lo zaino: Deposita (baule) e cestino, o in selezione Annulla e Distruggi (N).
func _show_actions() -> void:
	var chest: bool = _valid() and _loot.keep
	var count := _checked.keys().filter(func(i: int) -> bool: return _bag_item(i) != null).size()
	%PutSame.visible = chest and not _selecting
	%PutAll.visible = chest and not _selecting
	%Trash.visible = not _selecting
	%Trash.disabled = _bag_item(_selected - BAG) == null
	%SelectCancel.visible = _selecting
	%SelectDestroy.visible = _selecting
	%SelectDestroy.disabled = count == 0
	%SelectDestroy.text = "Distruggi (%d)" % count if count else "Distruggi"
	%SortBag.visible = not _selecting
	%SortLoot.disabled = _selecting


func _on_visibility_changed() -> void:
	set_process(visible)
	if not visible:
		_set_loot(null)
	_refresh()


func _play(stream: AudioStream) -> void:
	if stream:
		%ItemSound.stream = stream
		%ItemSound.play()


## Fruscio della borsa all'apertura e colpo scuro alla chiusura, come Zaino e Crafting.
func _play_open_close() -> void:
	if visible == _was_visible:
		return
	_was_visible = visible
	(%OpenSound if visible else %CloseSound).play()


## Una casella per ogni casella dello zaino, che cambiano con quello che si ha sulla schiena.
func _add_bag_slots() -> void:
	var count: int = _player.inventory.slots.size()
	if _bag.size() == count:
		return
	while _bag.size() > count:
		_bag.pop_back().free()
	for i in range(_bag.size(), count):
		var slot := ItemSlot.new()
		slot.pressed.connect(_tap.bind(BAG + i))
		slot.long_pressed.connect(func() -> void: _swallow_tap = true)
		slot.button_up.connect(func() -> void: if _swallow_tap: set_deferred(&"_swallow_tap", false))
		slot.drag_index = BAG + i
		slot.item_dropped.connect(_drop_on_bag_slot.bind(i))
		%BagGrid.add_child(slot)
		_bag.append(slot)
	# Fino a 5 righe da 80 px stanno sopra i pulsanti; con uno zaino più grande due colonne in più sugli schermi larghi, se no
	# una, e caselle da 68.
	%BagGrid.columns = ItemSlot.bag_columns(count, get_viewport_rect().size.x)
	for slot in _bag:
		slot.custom_minimum_size = Vector2.ONE * (68 if %BagGrid.columns == 6 else 80)
