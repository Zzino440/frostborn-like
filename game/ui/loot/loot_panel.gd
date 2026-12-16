extends Control
## Pannello Bottino (artboard «Bottino – kit D» del canvas UI, docs/ui.md → «Bottino»): zaino a sinistra (solo da vedere),
## contenitore a destra (cadavere ora, casse delle zone dopo). Doppio tocco su una casella del contenitore, o trascinarla
## sulla metà Zaino = la prende (un tocco solo la seleziona: niente prese per sbaglio),
## «Prendi tutto» prende quello che entra. La notifica «Raccolto» la fa l'HUD dal segnale Player.gathered.
## Si chiude con la X, allontanandosi oltre `container_reach` (+ CLOSE_MARGIN) o quando il contenitore si svuota.

const CLOSE_MARGIN := 0.6              ## metri oltre container_reach prima di chiudersi da solo
const DOUBLE_TAP := 0.4                ## secondi entro cui il secondo tocco sulla stessa casella la prende

## Suono di posa per famiglia di oggetto (come lo Zaino); zaino pieno = rifiuto.
@export var place_sounds: Dictionary[ItemData.Sound, AudioStream] = {}
@export var reject_sound: AudioStream

var _player: Node
var _loot: LootContainer
var _selected := -1                    ## casella toccata una volta (bordo bianco)
var _selected_at := 0.0
var _bag: Array[ItemSlot] = []
var _slots: Array[ItemSlot] = []
var _was_visible := false


func _ready() -> void:
	%Close.pressed.connect(hide)
	%TakeAll.pressed.connect(_take_all)
	visibility_changed.connect(_on_visibility_changed)
	visibility_changed.connect(_play_open_close, CONNECT_DEFERRED)
	for i in LootContainer.SIZE:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(96, 96)
		slot.pressed.connect(_tap.bind(i))
		slot.drag_index = i                    # trascinato sulla metà Zaino: lo prende (_drop_on_bag)
		%LootGrid.add_child(slot)
		_slots.append(slot)
	set_process(false)


func bind(player: Node) -> void:
	_player = player
	for i in player.inventory.size:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(80, 80)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE   # lo zaino qui si guarda e basta
		%BagGrid.add_child(slot)
		_bag.append(slot)
	player.inventory.changed.connect(_refresh)
	# Le caselle dello zaino ignorano il mouse: il rilascio risale fino alla colonna Zaino, che lo prende.
	%BagGrid.get_parent().set_drag_forwarding(Callable(), _can_drop_on_bag, _drop_on_bag)


## Apre il pannello sul contenitore (Player.container_opened). Lo mostra l'HUD.
func open(loot: LootContainer) -> void:
	_set_loot(loot)
	_refresh()


func _set_loot(loot: LootContainer) -> void:
	if _loot and is_instance_valid(_loot):
		_loot.changed.disconnect(_refresh)
		_loot.emptied.disconnect(hide)
	_loot = loot
	if loot:
		loot.changed.connect(_refresh)
		loot.emptied.connect(hide)
		var body := loot.get_parent()
		%LootTitle.text = body.data.display_name if "data" in body and body.data else "Bottino"


func _take(index: int) -> void:
	if not _valid():
		return
	var item := _loot.inventory.slots[index].item
	if item and _loot.take(index, _player) > 0:
		_play(place_sounds.get(item.sound_family()))
	elif item:
		_play(reject_sound)


## Primo tocco: seleziona; secondo tocco sulla stessa casella entro DOUBLE_TAP: la prende.
func _tap(index: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if index == _selected and now - _selected_at <= DOUBLE_TAP:
		_selected = -1
		_take(index)
	else:
		_selected = index
		_selected_at = now
	_refresh()


func _can_drop_on_bag(_at: Vector2, data: Variant) -> bool:
	return data is int and _valid() and _loot.inventory.slots[data].item != null


func _drop_on_bag(_at: Vector2, data: Variant) -> void:
	_take(data)


func _take_all() -> void:
	if not _valid():
		return
	var before := _loot.to_save()
	_loot.take_all(_player)
	if is_instance_valid(_loot) and _loot.to_save() == before:
		_play(reject_sound)                    # zaino pieno: non è entrato nulla
	elif not before.is_empty():
		_play(place_sounds.get(load(before[0][0]).sound_family()))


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
	for i in _bag.size():
		_bag[i].show_item(slots[i].item, slots[i].quantity, false)
	%Count.text = "%d / %d slot" % [slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0), slots.size()]
	var loot_slots: Array = _loot.inventory.slots if _valid() else []
	for i in _slots.size():
		var slot: Inventory.Slot = loot_slots[i] if i < loot_slots.size() else null
		_slots[i].show_item(slot.item if slot else null, slot.quantity if slot else 0, i == _selected and slot != null and slot.item != null)
	%TakeAll.disabled = not _valid() or _loot.is_empty()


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
