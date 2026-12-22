extends Control
## Pannello Bottino (artboard «Bottino – kit D» del canvas UI, docs/ui.md → «Bottino»): zaino a sinistra (solo da vedere),
## contenitore a destra (cadavere ora, casse delle zone dopo). Doppio tocco su una casella del contenitore, o trascinarla
## sulla metà Zaino = la prende (un tocco solo la seleziona: niente prese per sbaglio),
## «Prendi tutto» prende quello che entra. La notifica «Raccolto» la fa l'HUD dal segnale Player.gathered.
## Si chiude con la X, allontanandosi oltre `container_reach` (+ CLOSE_MARGIN) o quando il contenitore si svuota.
## Baule della base (`LootContainer.keep`, artboard «Baule – kit D»): 20 caselle a 5 colonne, anche lo zaino si tocca
## (doppio tocco o trascinare sul baule = deposita), «Deposita uguali» (solo quello che nel baule c'è già) e «Deposita tutto»,
## «Ordina» per tutti e due; vuoto non chiude; il coperchio si apre e chiude col pannello (`open_lid` del corpo).
## La freccia su una casella = più Forza di quello che si porta (ItemSlot.show_better).
## Il sacco di una morte (DeathSack) può avere più caselle: griglia più fitta.
## Trascinare su una casella precisa (docs/ui.md → «Caselle a posto libero»): l'oggetto va lì, nello stesso lato
## (riordina) o dall'altro; casella occupata da altro = scambio. Nel cadavere non si deposita: un oggetto preso
## e lasciato su una casella dello zaino occupata da altro (o da un attrezzo uguale, che non si impila) va dove c'è posto.

const CLOSE_MARGIN := 0.6              ## metri oltre container_reach prima di chiudersi da solo
const DOUBLE_TAP := 0.4                ## secondi entro cui il secondo tocco sulla stessa casella la prende
const BAG := 1000                      ## indici delle caselle dello zaino (tocco e trascinamento): BAG + i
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
			%LootTitle.text = body.data.display_name if "data" in body and body.data else chest_name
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
	%PutRow.visible = chest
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
		_bag[i].show_item(slots[i].item, slots[i].quantity, BAG + i == _selected and slots[i].item != null, slots[i].condition())
		_bag[i].show_better(ItemTooltip.is_better(slots[i].item))
	%Count.text = "%d / %d slot" % [slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0), slots.size()]
	var loot_slots: Array = _loot.inventory.slots if _valid() else []
	for i in _slots.size():
		var slot: Inventory.Slot = loot_slots[i] if i < loot_slots.size() else null
		_slots[i].visible = i < (loot_slots.size() if _valid() else LootContainer.SIZE)
		_slots[i].show_item(slot.item if slot else null, slot.quantity if slot else 0, i == _selected and slot != null and slot.item != null, slot.condition() if slot else 1.0)
		_slots[i].show_better(ItemTooltip.is_better(slot.item if slot else null))
	%TakeAll.disabled = not _valid() or _loot.is_empty()
	if _valid() and _loot.keep:
		var used: int = loot_slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0)
		%Hint.text = "%d / %d slot" % [used, loot_slots.size()]
		%PutAll.disabled = slots.all(func(s: Inventory.Slot) -> bool: return s.is_empty())
		%PutSame.disabled = not slots.any(func(s: Inventory.Slot) -> bool: return s.item and s.item.max_stack > 1 and _loot.inventory.has_item(s.item))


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


## Una casella per ogni casella dello zaino; chiamata anche quando uno zaino lo allarga.
func _add_bag_slots() -> void:
	var count: int = _player.inventory.slots.size()
	if _bag.size() == count:
		return
	for i in range(_bag.size(), count):
		var slot := ItemSlot.new()
		slot.pressed.connect(_tap.bind(BAG + i))
		slot.drag_index = BAG + i
		slot.item_dropped.connect(_drop_on_bag_slot.bind(i))
		%BagGrid.add_child(slot)
		_bag.append(slot)
	# Fino a 5 righe da 80 px stanno sopra i pulsanti; con uno zaino più grande una colonna in più e caselle da 68.
	%BagGrid.columns = 5 if count <= 25 else 6
	for slot in _bag:
		slot.custom_minimum_size = Vector2.ONE * (80 if count <= 25 else 68)
