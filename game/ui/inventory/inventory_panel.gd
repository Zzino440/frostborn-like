extends Control
## Schermata Zaino (bozza kit D del canvas UI, docs/ui.md): griglia 6×5 a sinistra con scheda dell'oggetto scelto,
## slot d'equipaggiamento attorno al posto del personaggio 3D. Arma: uno slot unico, anche per armi in due parti
## come spada e scudo (docs/gameplay.md → "Slot arma unico"). Vestiti: Testa, Torso, Mani, Gambe, Piedi, uno per slot;
## Schiena: lo zaino, che decide quante sono le caselle. Gli slot vuoti hanno la sagoma di cosa ci va. Sotto il personaggio la Forza e le statistiche dell'equipaggiamento (pillole). Di armi e vestiti la
## scheda mostra i numeri col confronto (ItemFacts) e una riga sola di descrizione; la freccia sulla casella = più Forza di adesso.
## In base, accanto al titolo: «Deposita» (le risorse dello zaino nei bauli, Supplies.stash), «Magazzino» e, se qualcosa è
## consumato e il banco delle riparazioni, «Ripara tutto» col suo costo (Mending); il pezzo scelto si ripara da solo col martello nella scheda. Un arredo, a casa,
## ha «Posa»: la Costruzione si apre con quello in mano.

signal storehouse_asked                 ## «Magazzino» toccato: lo apre l'HUD
signal place_asked(item: ItemData)      ## «Posa» su un arredo: apre la Costruzione l'HUD

const EQUIP_LEFT := ["Testa", "Torso", "Mani", "Gambe"]
const EQUIP_RIGHT := ["Piedi", "Schiena", "Arma"]
## Di chi è la sagoma negli slot vuoti.
const GHOSTS := {
	"Testa": "wear/wear_helmet_hunter", "Torso": "wear/wear_coat_hunter", "Mani": "wear/wear_bracers_hunter",
	"Gambe": "wear/wear_trousers_hunter", "Piedi": "wear/wear_boots_hunter", "Schiena": "bags/bag_backpack_base",
	"Arma": "weapons/weapon_sword_steel",
}
const WEAR_SLOTS := {
	"Testa": ItemData.Slot.HEAD, "Torso": ItemData.Slot.CHEST, "Mani": ItemData.Slot.HANDS,
	"Gambe": ItemData.Slot.LEGS, "Piedi": ItemData.Slot.FEET, "Schiena": ItemData.Slot.BACK,
}
const DOUBLE_TAP_MS := 350
const TURN_SPEED := 0.01                ## radianti per pixel di trascinamento sul personaggio
const DETAIL_HEIGHT := 112.0            ## scheda di un pezzo: nome, targhette, pulsante
const FACTS_WIDTH := 490.0              ## la scheda è larga quanto la colonna: più numeri la allargherebbero
const VIBRATE_MS := 20                  ## vibrazione breve del telefono quando si impugna o si indossa
const SLOT_PX := 100                    ## lato massimo di una casella; si stringe se lo zaino non starebbe nello schermo
const POWER_TIME := 0.35                ## s in cui la Forza conta fino al numero nuovo quando si cambia un pezzo
const PREVIEW_HZ := 30.0                ## il riquadro del personaggio si ridisegna al massimo tante volte al secondo (telefono)
const PRICE_ICON := 32.0                ## icone del costo su «Ripara tutto»

## Suoni dello Zaino per famiglia di oggetto (ItemData.Sound, docs/ui.md → "Suoni dello Zaino").
@export_group("Suoni degli oggetti")
## Spostare, posare e togliere.
@export var place_sounds: Dictionary[ItemData.Sound, AudioStream] = {}
## Impugnare e indossare; una famiglia che qui non c'è usa il suono di posa.
@export var equip_sounds: Dictionary[ItemData.Sound, AudioStream] = {}
## Oggetto lasciato dove non può andare, o zaino pieno.
@export var reject_sound: AudioStream
@export var mend_sound: AudioStream

var _player: Node
var _slots: Array[ItemSlot] = []
var _selected := 0
var _equip_selected: ItemSlot             ## slot d'equipaggiamento scelto con un tocco (null = casella dello zaino)
var _hand: ItemSlot
var _wear: Dictionary[int, ItemSlot] = {}   ## ItemData.Slot → slot del pannello
var _last_tap := 0
var _equip_taps: Dictionary[ItemSlot, int] = {}   ## ultimo tocco su ogni slot d'equipaggiamento
var _take_off: Dictionary[ItemSlot, Callable] = {}   ## slot d'equipaggiamento → rimette il suo oggetto nello zaino
var _power: Label
var _power_shown := -1                  ## la Forza scritta nella pillola, o verso cui sta contando; -1 = mai scritta da quando è aperto
var _power_tween: Tween
var _defense: Label
var _reduction: Label
var _preview: CharacterModel            ## copia del PG nel riquadro: mondo 3D suo, aggiornata a ogni cambio d'equipaggiamento
var _preview_wear: Dictionary[int, ItemData] = {}
var _preview_held: ItemData
var _preview_wait := 0.0
var _was_visible := false               ## per i suoni di apertura e chiusura
## Distruggere (docs/ui.md → «Distruggere oggetti nello Zaino»): selezione multipla, pressione lunga, caselle in conferma.
var _selecting := false
var _checked: Dictionary[int, bool] = {}
var _swallow_tap := false               ## la pressione lunga ha già scelto la casella: il rilascio non è un tocco
var _destroying: Array[int] = []

@onready var _grid: GridContainer = %Grid
@onready var _name: Label = %ItemName
@onready var _description: Label = %ItemDescription
@onready var _action: Button = %Action


func _ready() -> void:
	%Close.pressed.connect(hide)
	_action.pressed.connect(_on_action)
	%Sort.pressed.connect(_sort)
	%Stash.pressed.connect(func() -> void:
		_play(place_sounds.get(ItemData.Sound.MATERIAL) if Supplies.stash_and_tell(_player) > 0 else reject_sound))
	%Storehouse.pressed.connect(func() -> void: storehouse_asked.emit())
	%Mend.pressed.connect(func() -> void: _mend(Mending.due(_player)))
	%MendOne.pressed.connect(func() -> void: _mend([_worn_piece()]))
	%Select.toggled.connect(_set_selecting)
	%SelectCancel.pressed.connect(_set_selecting.bind(false))
	%SelectDestroy.pressed.connect(func(): _ask_destroy(_checked.keys()))
	%Trash.pressed.connect(func(): _ask_destroy([_selected]))
	%Trash.set_drag_forwarding(Callable(), _trash_can_drop, _trash_drop)
	%DestroyDialog.confirmed.connect(_on_destroy_confirmed)
	for column: Array in [[%EquipLeft, EQUIP_LEFT], [%EquipRight, EQUIP_RIGHT]]:
		for part: String in column[1]:
			var slot := _equip_slot(part)
			column[0].add_child(slot)
			if part == "Arma":
				_hand = slot.get_child(1)
				_take_off[_hand] = func(): _player.hold_item(null)
				_hand.pressed.connect(_on_equip_pressed.bind(_hand))
				_hand.accepts = func(from: int) -> bool: return _item_at(from) != null and _item_at(from).can_equip()
				_hand.item_dropped.connect(func(from: int): _equip(_item_at(from)))
			else:
				var wear: ItemSlot = slot.get_child(1)
				_wear[WEAR_SLOTS[part]] = wear
				_take_off[wear] = func(): _player.unwear(WEAR_SLOTS[part])
				wear.pressed.connect(_on_equip_pressed.bind(wear))
				wear.accepts = func(from: int) -> bool:
					var item := _item_at(from)
					return item != null and item.can_wear() and item.slot == WEAR_SLOTS[part]
				wear.item_dropped.connect(func(from: int): _equip(_item_at(from), from))
	for equip: ItemSlot in _take_off:
		equip.drag_out = true
		equip.drag_failed.connect(func(): _play(reject_sound))
	_power = _pill("Forza")
	_power.custom_minimum_size.x = 26
	_defense = _pill("Difesa")
	_reduction = _pill("Riduzione")
	%Preview.gui_input.connect(_on_preview_input)
	%Preview.texture = %Viewport.get_texture()
	%Preview.resized.connect(_fit_preview)
	resized.connect(_fit_slots)
	# Scheda sempre alta uguale, quanto tre righe di descrizione o i numeri di un pezzo con una riga: le caselle non cambiano misura
	# scegliendo un oggetto, e cosa fa un cibo o uno zaino (scritto per ultimo) si legge senza la pressione lunga.
	%Row.custom_minimum_size.y = maxf(_name.get_minimum_size().y + _description.get_line_height() * 3 + _description.get_theme_constant(&"line_spacing") * 2, DETAIL_HEIGHT)
	%SelectRow.custom_minimum_size.y = %Row.custom_minimum_size.y
	get_tree().root.size_changed.connect(_fit_preview)
	_fit_preview.call_deferred()
	visibility_changed.connect(_on_visibility_changed)
	visibility_changed.connect(_play_open_close, CONNECT_DEFERRED)


func bind(player: Node) -> void:
	_player = player
	ItemTooltip.wearer = player
	_preview = CharacterModel.new()
	_preview.appearance = player.model.appearance
	%Turntable.add_child(_preview)
	_on_visibility_changed()
	_add_slots()
	player.inventory.changed.connect(_refresh)
	player.held_changed.connect(_refresh.unbind(1))
	player.equipment.changed.connect(_refresh)
	player.cured.connect(_refresh.unbind(1))   # «Usa» si spegne finché la prossima cura non può
	_refresh()


## Una casella per ogni casella dello zaino, che cambiano con quello che si ha sulla schiena.
func _add_slots() -> void:
	while _slots.size() > _player.inventory.slots.size():
		var last: ItemSlot = _slots.pop_back()
		last.hide()                     # può essere quella toccata adesso: sparisce a tocco finito
		last.queue_free()
		_fit_slots.call_deferred()
	_selected = mini(_selected, _player.inventory.slots.size() - 1)
	for i in range(_slots.size(), _player.inventory.slots.size()):
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
		slot.pressed.connect(_select.bind(i))
		slot.long_pressed.connect(func(): _swallow_tap = true)   # scheda aperta: il rilascio non sceglie la casella
		slot.button_up.connect(func(): if _swallow_tap: set_deferred(&"_swallow_tap", false))   # rilasciato fuori: niente tocco da spegnere
		slot.drag_index = i
		slot.item_dropped.connect(_on_dropped.bind(i))
		slot.equip_dropped.connect(_on_taken_off.bind(i))
		slot.drag_failed.connect(func(): _play(reject_sound))
		_grid.add_child(slot)
		_slots.append(slot)
		if _selecting:
			slot.drag_index = -1
	_fit_slots.call_deferred()


## Secondo tocco sulla stessa casella entro DOUBLE_TAP_MS = come premere Impugna / Indossa.
## Tempi misurati qui e non con `double_click` dell'evento: così vale uguale per dito e mouse.
func _select(index: int) -> void:
	if _swallow_tap:
		_swallow_tap = false
		return
	if _selecting:
		if _item_at(index):
			if _checked.has(index):
				_checked.erase(index)
			else:
				_checked[index] = true
			_refresh()
		return
	var now := Time.get_ticks_msec()
	var item: ItemData = _player.inventory.slots[index].item
	if index == _selected and now - _last_tap < DOUBLE_TAP_MS and item and (item.can_equip() or item.can_wear()):
		_on_action()
		now = 0                                 # un terzo tocco non conta come altro doppio
	_last_tap = now
	_selected = index
	_equip_selected = null
	_refresh()


## Tocco su uno slot d'equipaggiamento pieno = lo sceglie (scheda dell'oggetto, pulsante «Togli»);
## doppio tocco = l'oggetto torna nello zaino.
func _on_equip_pressed(slot: ItemSlot) -> void:
	if _selecting:                          # in selezione l'equipaggiamento è spento: quello addosso non si distrugge
		return
	var now := Time.get_ticks_msec()
	_equip_selected = slot
	if now - _equip_taps.get(slot, 0) < DOUBLE_TAP_MS:
		_take_off_selected()
		now = 0
	_equip_taps[slot] = now
	_refresh()


## Rimette nello zaino l'oggetto dello slot d'equipaggiamento scelto; riuscito, resta scelto nella sua casella.
func _take_off_selected() -> void:
	var item := _equip_selected.item
	var landing := _unequip(_equip_selected)
	if landing >= 0:
		_feedback(item, _slots[landing], false)
		_selected = landing
		_equip_selected = null


## Selezione multipla accesa o spenta (pulsante «Seleziona», Annulla, pressione lunga). Accesa: i tocchi spuntano,
## non si trascina né si impugna, l'equipaggiamento si spegne.
func _set_selecting(on: bool, first := -1) -> void:
	_selecting = on
	_checked.clear()
	if first >= 0:
		_checked[first] = true
	_equip_selected = null
	%Select.set_pressed_no_signal(on)
	for i in _slots.size():
		_slots[i].drag_index = -1 if on else i
	for equip: ItemSlot in _take_off:
		equip.drag_out = not on
	%Right.modulate = Color(0.45, 0.45, 0.45) if on else Color.WHITE
	_refresh()


## Apre la conferma per le caselle date (quelle vuote si saltano).
func _ask_destroy(indices: Array) -> void:
	_destroying.assign(indices.filter(func(i: int) -> bool: return _item_at(i) != null))
	_destroying.sort()
	if not _destroying.is_empty():
		%DestroyDialog.ask(_destroying.map(func(i: int) -> Inventory.Slot: return _player.inventory.slots[i]))


## Confermato: una casella perde `quantity` pezzi, più caselle si svuotano. Tonfo e vibrazione breve (provvisori).
func _on_destroy_confirmed(quantity: int) -> void:
	var amounts: Dictionary[int, int] = {}
	for i in _destroying:
		amounts[i] = quantity if _destroying.size() == 1 else _player.inventory.slots[i].quantity
	_destroying.clear()
	_set_selecting(false)
	_player.inventory.remove_at(amounts)
	_play(reject_sound)
	Haptics.buzz(VIBRATE_MS)


## Una casella dello zaino trascinata sul cestino: si sceglie e si chiede conferma.
func _trash_can_drop(_at: Vector2, data: Variant) -> bool:
	return data is int and not _selecting


func _trash_drop(_at: Vector2, data: Variant) -> void:
	_selected = data
	_equip_selected = null
	_refresh()
	_ask_destroy([data])


## Mentre si trascina una casella dello zaino il cestino si accende (come gli slot d'equipaggiamento giusti).
func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		%TrashHint.visible = get_viewport().gui_get_drag_data() is int
	elif what == NOTIFICATION_DRAG_END:
		%TrashHint.visible = false


func _item_at(index: int) -> ItemData:
	return _player.inventory.slots[index].item


## L'oggetto spostato resta selezionato nella sua nuova casella.
func _on_dropped(from: int, to: int) -> void:
	var item := _item_at(from)
	_selected = to
	_equip_selected = null
	_player.inventory.move(from, to)
	if from != to:
		_feedback(item, _slots[to], false)


## Slot d'equipaggiamento trascinato su una casella dello zaino: l'oggetto torna nello zaino (dove c'è posto)
## e poi si sposta nella casella dove è stato lasciato, scambiandosi con quello che c'era.
func _on_taken_off(from: ItemSlot, to: int) -> void:
	var item := from.item
	var landing := _unequip(from)
	if landing < 0:
		return
	to = mini(to, _player.inventory.slots.size() - 1)   # tolto lo zaino, la casella sotto il dito può non esserci più
	if _item_at(landing) == item:
		_selected = to
		_equip_selected = null
		_player.inventory.move(landing, to)
	_feedback(item, _slots[to], false)


func _on_action() -> void:
	if _equip_selected:
		_take_off_selected()
		_refresh()
		return
	var item := _item_at(_selected)
	if item and item.can_use():
		_player.use_item(item)
		_play(place_sounds.get(item.sound_family()))
	elif item and (item.can_equip() or item.can_wear()):
		_equip(item, _selected)
	elif _can_place(item):
		place_asked.emit(item)
	elif item:
		_split()


func _can_place(item: ItemData) -> bool:
	return item != null and item.is_furniture() and get_tree().has_group(&"base_plot")


## Materiali: la metà della pila passa in una casella vuota, che resta scelta.
func _split() -> void:
	var item := _item_at(_selected)
	var half: int = _player.inventory.split(_selected)
	if half < 0:
		_play(reject_sound)
		return
	_selected = half
	_refresh()
	_feedback(item, _slots[half], false)


## «Ordina»: pile unite, cose dello stesso genere vicine. L'oggetto scelto resta scelto dov'è finito.
func _sort() -> void:
	var item := _item_at(_selected)
	_player.inventory.sort()
	_selected = maxi(_player.inventory.slots.find_custom(func(s: Inventory.Slot) -> bool: return item and s.item == item), 0)
	_equip_selected = null
	_refresh()
	_play(place_sounds.get(ItemData.Sound.CLOTH))


## Impugna o indossa (`from` = la casella del vestito: due uguali possono essere consumati in modo diverso). Riuscito: suono della
## famiglia, rimbalzo dello slot e vibrazione; non riuscito (zaino pieno per l'oggetto che c'era, colpo in corso): tonfo di rifiuto.
func _equip(item: ItemData, from := -1) -> void:
	var slot: ItemSlot
	if item.can_wear():
		_player.wear_item(item, _player.inventory.slots[from] if from >= 0 else null)
		slot = _wear.get(item.slot)
	else:
		_player.hold_item(item)
		slot = _hand
	if slot == null or slot.item != item:
		_play(reject_sound)
		return
	_feedback(item, slot, true)
	Haptics.buzz(VIBRATE_MS)


## Rimette nello zaino l'oggetto dello slot d'equipaggiamento: restituisce la casella dove finisce,
## -1 se lo zaino è pieno (resta addosso, tonfo di rifiuto).
func _unequip(slot: ItemSlot) -> int:
	var item := slot.item
	var landing: int = _player.inventory.slots.find_custom(func(s: Inventory.Slot) -> bool: return s.is_empty())
	_take_off[slot].call()
	if slot.item == item:
		_play(reject_sound)
		return -1
	var bag: Inventory = _player.inventory       # tolto uno zaino le caselle si stringono, e lui può essere finito altrove
	return landing if landing < bag.slots.size() and bag.slots[landing].item == item else bag.slots.rfind_custom(func(s: Inventory.Slot) -> bool: return s.item == item)


## Il pezzo scelto, se è consumato e si può riparare; null = niente da fare.
func _worn_piece() -> Mending.Piece:
	var cell: Inventory.Slot = _player.inventory.slots[_selected]
	var piece := Mending.Piece.new(cell.item, cell.wear, cell)
	if _equip_selected:
		var item := _equip_selected.item
		piece = Mending.Piece.new(item, _player.held_wear if _equip_selected == _hand else _player.equipment.wear[item.slot])
	return piece if Mending.can_mend(piece.item) and piece.wear > 0.0 else null


## Ripara quei pezzi: le caselle tornate nuove rimbalzano. Senza materiali resta l'avviso di cosa serve.
func _mend(pieces: Array[Mending.Piece]) -> void:
	var before := {}
	for slot: ItemSlot in _slots + _take_off.keys():
		before[slot] = slot.condition
	_play(mend_sound if Mending.mend_and_tell(pieces, _player) else reject_sound)
	for slot: ItemSlot in before:
		if slot.condition > before[slot]:
			slot.bump()


## Nella scheda, al posto della descrizione di un pezzo consumato: con cosa si ripara, e che logoro dà la metà.
func _mend_words(piece: Mending.Piece) -> String:
	var price := Mending.cost([piece])
	var with := Mending.words(price)
	var have := Supplies.count(piece.item.mend_with, _player)
	var lack: String = "" if have >= price[piece.item.mend_with] else ", ne hai %d" % have
	return ("Dà la metà finché non si ripara: %s%s" if piece.condition() <= 0.0 else "Si ripara con %s%s") % [with, lack]


## Lo stesso quando adesso non si può: fuori casa, o senza il banco.
func _worn_words(piece: Mending.Piece) -> String:
	return ("Dà la metà finché non si ripara, %s." if piece.condition() <= 0.0 else "Consumato: si ripara %s.") % Mending.where()


## Il costo sul pulsante «Ripara tutto»: icona e numero di ogni materiale, rosso se non basta. Il pulsante si allarga con lui.
func _show_price(price: Dictionary[ItemData, int]) -> void:
	for child in %Price.get_children():
		%Price.remove_child(child)
		child.queue_free()
	for item in price:
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(PRICE_ICON, PRICE_ICON)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		%Price.add_child(icon)
		var amount := Label.new()
		amount.text = "%d " % price[item]
		amount.theme_type_variation = &"NameLabel" if Supplies.count(item, _player) >= price[item] else &"MissingLabel"
		%Price.add_child(amount)
	%Mend.custom_minimum_size.x = 0.0
	%Mend.custom_minimum_size.x = %Mend.get_combined_minimum_size().x + %Price.get_combined_minimum_size().x + 10.0


## Suono della famiglia dell'oggetto e rimbalzo dello slot dove è arrivato.
func _feedback(item: ItemData, slot: ItemSlot, equip: bool) -> void:
	var family := item.sound_family()
	_play(equip_sounds.get(family, place_sounds.get(family)) if equip else place_sounds.get(family))
	slot.bump()


func _play(stream: AudioStream) -> void:
	if stream:
		%ItemSound.stream = stream
		%ItemSound.play()


func _refresh() -> void:
	if not _player or not is_visible_in_tree():   # chiuso: si aggiorna all'apertura (ogni cambio arma costava ~3 ms)
		return
	var slots: Array = _player.inventory.slots
	_add_slots()
	_show_home()
	_hand.show_item(_player.held, 1, _equip_selected == _hand, _player.held_condition())
	for slot in _wear:
		_wear[slot].show_item(_player.equipment.get_item(slot), 1, _equip_selected == _wear[slot], _player.equipment.condition(slot))
	if _equip_selected and _equip_selected.item == null:   # tolto o cambiato altrove: torna la casella dello zaino
		_equip_selected = null
	for i in _slots.size():
		var ticked := _selecting and _checked.has(i) and slots[i].item != null
		_slots[i].show_item(slots[i].item, slots[i].quantity, ticked if _selecting else i == _selected and not _equip_selected, slots[i].condition())
		_slots[i].show_tick((1 if ticked else 0) if _selecting and slots[i].item else -1)
		_slots[i].show_better(ItemTooltip.is_better(slots[i].item))
		_slots[i].modulate.a = 0.45 if _selecting and not slots[i].item else 1.0
	_show_selection()
	%Trash.disabled = _equip_selected != null or slots[_selected].item == null
	_show_power()
	_defense.text = "%d" % roundi(_player.stats.value(StatModifier.Stat.DEFENSE))
	_reduction.text = "%d%%" % roundi(minf(_player.stats.value(StatModifier.Stat.DAMAGE_REDUCTION), Health.MAX_REDUCTION) * 100.0)
	var item: ItemData = _equip_selected.item if _equip_selected else slots[_selected].item
	_name.text = item.display_name if item else "Tocca un oggetto per vederlo"
	_description.text = item.description if item else ""
	var gear: bool = item != null and (item.can_wear() or item.can_equip())
	%Facts.visible = gear
	_description.max_lines_visible = 1 if gear else 3
	if gear:
		ItemFacts.show(%Facts, item, ItemTooltip.compared(item), slots.size(), FACTS_WIDTH)
	var piece := _worn_piece()
	%MendOne.visible = piece != null and Supplies.at_home(_player) and Mending.unlocked()
	if %MendOne.visible or (piece and piece.condition() < Mending.URGENT):
		_description.text = _mend_words(piece) if %MendOne.visible else _worn_words(piece)
		_description.max_lines_visible = 2
	if _equip_selected:
		_action.disabled = false
		_action.text = "Togli"
		%Count.text = "%d / %d slot" % [slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0), slots.size()]
		_sync_preview()
		return
	# Sempre visibile, spento se non vale. I materiali non si usano da qui: il pulsante divide la pila.
	var splits: bool = item != null and not (item.can_equip() or item.can_wear() or item.can_use()) and item.max_stack > 1
	_action.disabled = item == null or not (item.can_equip() or item.can_wear() or _player.can_use_now(item) or _can_place(item) or (splits and slots[_selected].quantity > 1))
	_action.text = "Indossa" if item and item.can_wear() else "Impugna" if item and item.can_equip() \
			else "Posa" if _can_place(item) else "Dividi" if splits else "Mangia" if item and item.is_food else "Usa"
	%Count.text = "%d / %d slot" % [slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0), slots.size()]
	_sync_preview()


## I comandi del magazzino: solo da casa; «Deposita» quando c'è almeno un baule.
func _show_home() -> void:
	%Storehouse.visible = Supplies.at_home(_player) and not _selecting
	%Stash.visible = %Storehouse.visible and not Supplies.chests(_player).is_empty()
	var to_go := Supplies.to_stash(_player)
	%Stash.disabled = to_go == 0
	%Stash.text = "Deposita %d %s" % [to_go, "risorsa" if to_go == 1 else "risorse"] if to_go > 0 else "Deposita le risorse"
	var due := Mending.due(_player)
	%Mend.visible = %Storehouse.visible and not due.is_empty()
	if %Mend.visible:
		_show_price(Mending.cost(due))


## La Forza nella pillola: cambiato un pezzo conta fino al numero nuovo con un piccolo rimbalzo (azzurra se sale, rossa se scende).
func _show_power() -> void:
	var now: int = _player.power()
	if now == _power_shown:
		return
	var from := _power.text.to_int()
	var pill: Control = _power.get_parent().get_parent()
	if _power_tween:
		_power_tween.kill()
	if _power_shown < 0:
		_power.text = str(now)
		_power.modulate = Color.WHITE   # richiuso a metà del conto: riparte pulita
		pill.scale = Vector2.ONE
	else:
		pill.pivot_offset = pill.size / 2
		_power_tween = create_tween().set_parallel()
		_power_tween.tween_method(func(value: float) -> void: _power.text = str(roundi(value)), float(from), float(now), POWER_TIME)
		_power_tween.tween_property(_power, ^"modulate", Color.WHITE, POWER_TIME * 2.0).from(ItemFacts.BETTER if now > from else ItemFacts.WORSE).set_ease(Tween.EASE_IN)
		_power_tween.tween_property(pill, ^"scale", Vector2.ONE, POWER_TIME).from(Vector2.ONE * 1.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_power_shown = now


## Al posto della scheda dell'oggetto, in selezione: quante caselle e Distruggi (N).
func _show_selection() -> void:
	var count := _checked.keys().filter(func(i: int) -> bool: return _item_at(i) != null).size()
	%Sort.visible = not _selecting
	%Row.visible = not _selecting
	%SelectRow.visible = _selecting
	%SelectHint.visible = _selecting
	%SelectTitle.text = "Nessun oggetto scelto" if count == 0 else "1 oggetto scelto" if count == 1 else "%d oggetti scelti" % count
	%SelectDestroy.disabled = count == 0
	%SelectDestroy.text = "Distruggi (%d)" % count if count else "Distruggi"


## Per HUD.warm_up (zaino aperto, sotto la schermata di caricamento): la copia del PG prova tutti i capi.
func warm_preview(items: Array[ItemData]) -> void:
	await _preview.warm_wear(items, _preview_wear, 3, 2.0 / PREVIEW_HZ)   # il riquadro si ridisegna a 30 Hz: due giri sicuri


## Il personaggio del riquadro porta quello che porta il PG. Solo i pezzi cambiati: set_wear ricrea le mesh.
func _sync_preview() -> void:
	if _player.held != _preview_held:
		_preview_held = _player.held
		_preview.equip(_preview_held)
	for slot in _wear:
		var item: ItemData = _player.equipment.get_item(slot)
		if item != _preview_wear.get(slot):
			_preview_wear[slot] = item
			_preview.set_wear(slot, item)


## Trascinando sul personaggio (dito o mouse) lo si gira.
func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		%Turntable.rotate_y(event.relative.x * TURN_SPEED)


## Il riquadro del personaggio si disegna ai pixel veri dello schermo, non a quelli della UI a 1280×720:
## con lo stretch canvas_items un SubViewport grande quanto il riquadro verrebbe ingrandito e sgranato.
func _fit_preview() -> void:
	var px: Vector2 = %Preview.size * get_viewport().get_final_transform().get_scale() \
			* %Preview.get_global_transform_with_canvas().get_scale()
	if px.x >= 1 and px.y >= 1:
		%Viewport.size = Vector2i(px.round())


## Il personaggio del riquadro respira e si gira col dito: basta ridisegnarlo 30 volte al secondo anche a 60 FPS.
## Sul telefono il riquadro (risoluzione piena, MSAA 4×) costava 2–4 ms a fotogramma (docs/optimization.md).
func _process(delta: float) -> void:
	_preview_wait -= delta
	if _preview_wait <= 0.0:
		_preview_wait += 1.0 / PREVIEW_HZ
		_preview_wait = maxf(_preview_wait, 0.0)
		%Viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Zaino chiuso: il riquadro non si disegna e il personaggio non anima.
func _on_visibility_changed() -> void:
	if not is_visible_in_tree() and _selecting:   # richiuso: si riparte senza selezione né conferma
		_set_selecting(false)
	if not is_visible_in_tree():
		%DestroyDialog.hide()
		_power_shown = -1
	set_process(is_visible_in_tree())
	_preview_wait = 0.0
	if _preview:
		_preview.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
	_refresh()
	_fit_slots.call_deferred()


## Caselle al lato più grande (SLOT_PX) con cui tutto il pannello sta nello schermo: uno zaino più grande aggiunge righe, e oltre
## 25 caselle una o due colonne (`ItemSlot.bag_columns`; con 7 righe sarebbero troppo piccole per il dito).
func _fit_slots() -> void:
	if _slots.is_empty() or _selecting:   # in selezione le caselle restano com'erano: il testo andato a capo si misura solo dopo
		return
	_grid.columns = ItemSlot.bag_columns(_slots.size(), size.x)
	var side := 82 if _grid.columns > 5 else SLOT_PX     # 6 colonne nella larghezza di 5
	var rows := ceili(_slots.size() / float(_grid.columns))
	_size_slots(side)
	var over: float = %Panel.get_combined_minimum_size().y - (size.y - %Panel.offset_top + %Panel.offset_bottom)
	if over > 0.0:
		_size_slots(maxi(56, side - ceili(over / rows)))


func _size_slots(side: int) -> void:
	for slot in _slots:
		slot.custom_minimum_size = Vector2(side, side)


## Fruscio della borsa all'apertura e colpo scuro alla chiusura, come il Crafting (docs/ui.md → "Crafting: barra e suoni").
## Differito: Hud._toggle nasconde e riapre nello stesso frame, conta solo lo stato finale.
func _play_open_close() -> void:
	if visible == _was_visible:
		return
	_was_visible = visible
	(%OpenSound if visible else %CloseSound).play()


## Slot d'equipaggiamento 88×88 con la parte del corpo scritta sopra.
func _equip_slot(part: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	var label := Label.new()
	label.text = part
	label.theme_type_variation = &"DimLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(88, 88)
	slot.ghost = (load("res://data/items/%s.tres" % GHOSTS[part]) as ItemData).icon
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
	row.add_child(value)
	%Stats.add_child(pill)
	return value
