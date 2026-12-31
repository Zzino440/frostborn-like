extends Control
## Pannello di una stazione (artboard «Stazione – fucina / banco da lavoro» del canvas UI, docs/ui.md → «Stazioni»):
## zaino a sinistra, stazione a destra con la casella del materiale (sopra), quella della legna o del secondo ingrediente
## (sotto, solo se una ricetta della stazione la usa), freccia con barra e tempo che manca, casella dei pronti e Ritira.
## Doppio tocco o trascinare (come il baule): dallo zaino la pila va da sola nella casella giusta; da una casella della
## stazione torna nello zaino, e nei bauli se lo zaino è pieno (anche Ritira). «Nei bauli», sotto la stazione: quello che c'è nel
## magazzino della base e che la stazione prende, da mettere dentro senza passare dallo zaino (Supplies). Le caselle dello zaino che la stazione non accetta sono sbiadite. «Ricette» apre l'elenco da
## consultare; quelle che si apriranno a un livello di Fama hanno il lucchetto.
## Mentre la stazione lavora si sentono i suoi attrezzi (`work_sounds`; banco: sega, poi pialla). Si chiude allontanandosi come il Bottino.

const CLOSE_MARGIN := 0.6              ## metri oltre container_reach prima di chiudersi da solo
const DOUBLE_TAP := 0.4
const BAG := 1000                      ## indici delle caselle dello zaino: BAG + i
const MATERIAL := 2000
const FUEL := 2001
const OUTPUT := 2002
const STORE := 3000                    ## indici di «Nei bauli»: STORE + i
const STORE_WIDTH := 432.0              ## larghezza della fila: con più di sei cose le caselle si stringono, mai a capo
const STORE_PX := 68
const FADED := 0.4                     ## zaino: oggetti che la stazione non prende
const GHOST := 0.22                    ## casella vuota: icona di quello che ci va
const CLOSED := 0.5                    ## elenco: ricetta ancora chiusa
const STROKES := Vector2i(3, 4)        ## colpi di fila con lo stesso attrezzo…
const REST := Vector2(6.0, 10.0)       ## …poi secondi di silenzio, di più a ogni giro fino a REST_MOST volte tanto
const REST_MOST := 3.0

@export var place_sounds: Dictionary[ItemData.Sound, AudioStream] = {}
@export var reject_sound: AudioStream

var station: CraftingStation
var _player: Node
var _bag: Array[ItemSlot] = []
var _material := ItemSlot.new()
var _fuel := ItemSlot.new()
var _output := ItemSlot.new()
var _store: Array[ItemSlot] = []
var _stored: Array[ItemData] = []      ## cosa mostra «Nei bauli», una voce per casella
var _ghosts := {}                      ## ItemSlot → TextureRect con l'icona sbiadita
var _selected := -1
var _selected_at := 0.0
var _next_beat := 0.0
var _strokes := 0                      ## colpi che mancano all'attrezzo di adesso
var _turns := 0                        ## giri fatti da quando il pannello è aperto
var _was_visible := false


func _ready() -> void:
	%Close.pressed.connect(hide)
	%Take.pressed.connect(_take_output)
	%Recipes.pressed.connect(_show_recipes)
	%ListClose.pressed.connect(%RecipeList.hide)
	visibility_changed.connect(_on_visibility_changed)
	visibility_changed.connect(_play_open_close, CONNECT_DEFERRED)
	for pair in [[_material, %MaterialHolder, MATERIAL], [_fuel, %FuelHolder, FUEL], [_output, %OutputHolder, OUTPUT]]:
		var slot: ItemSlot = pair[0]
		slot.custom_minimum_size = Vector2(96, 96)
		slot.drag_index = pair[2]
		slot.pressed.connect(_tap.bind(pair[2]))
		slot.item_dropped.connect(func(from: int): _drop_on_station(Vector2.ZERO, from))
		var ghost := TextureRect.new()
		ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ghost.modulate.a = GHOST
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(ghost)
		_ghosts[slot] = ghost
		pair[1].add_child(slot)
	set_process(false)


func bind(player: Node) -> void:
	_player = player
	_add_bag_slots()
	player.inventory.changed.connect(_refresh)
	%BagGrid.get_parent().set_drag_forwarding(Callable(), _can_drop_on_bag, _drop_on_bag)
	%Station.set_drag_forwarding(Callable(), _can_drop_on_station, _drop_on_station)


## Apre il pannello sulla stazione. Lo mostra l'HUD.
func open(s: CraftingStation) -> void:
	if station and station.changed.is_connected(_refresh):
		station.changed.disconnect(_refresh)
	station = s
	_selected = -1
	%RecipeList.hide()
	if station:
		station.changed.connect(_refresh)
		station.update()
		%Title.text = station.title
		%StationTitle.text = station.title
		%FuelBox.visible = station.recipes.any(func(r: RecipeData) -> bool: return station.below(r) != null)
		%MaterialLabel.text = station.material_label if station.material_label else ("Minerale" if station.fuel else "Materiale")
	_refresh()


func _valid() -> bool:
	return _player != null and station != null and is_instance_valid(station) and not station.is_queued_for_deletion()


## Primo tocco: seleziona; secondo tocco sulla stessa casella entro DOUBLE_TAP: la sposta dall'altra parte.
func _tap(index: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if index == _selected and now - _selected_at <= DOUBLE_TAP:
		_selected = -1
		if index >= STORE:
			_put_stored(index - STORE)
		elif index >= MATERIAL:
			_back(index)
		else:
			_put(index - BAG)
	else:
		_selected = index
		_selected_at = now
	_refresh()


## Casella dello zaino → casella giusta della stazione (fino al massimo della casella).
func _put(index: int) -> void:
	if not _valid():
		return
	var slot: Inventory.Slot = _player.inventory.slots[index]
	if slot.is_empty():
		return
	var item := slot.item
	var moved := station.put(item, slot.quantity)
	if moved > 0:
		var taken: Dictionary[int, int] = {index: moved}
		_player.inventory.remove_at(taken)
		_play(place_sounds.get(item.sound_family()))
	else:
		_play(reject_sound)


## «Nei bauli» → casella giusta della stazione: quanto ne entra, dai bauli che ce l'hanno.
func _put_stored(index: int) -> void:
	if not _valid() or index >= _stored.size():
		return
	var item := _stored[index]
	var moved := station.put(item, int(Supplies.stored(_player).get(item, 0)))
	if moved > 0:
		Supplies.take_stored(item, moved, _player)
		_play(place_sounds.get(item.sound_family()))
		_refresh()
	else:
		_play(reject_sound)


## Casella della stazione → zaino; quello che non ci sta va nei bauli.
func _back(index: int) -> void:
	if not _valid():
		return
	var item: ItemData
	var moved := 0
	if index == OUTPUT:
		item = station.output.inventory.slots[0].item
		moved = Supplies.collect(station.output, 0, _player) if item else 0
	else:
		var slot := station.material if index == MATERIAL else station.fuel_slot
		item = slot.item
		moved = station.take_back(slot, _player.inventory, _player)
	if moved > 0:
		_play(place_sounds.get(item.sound_family()))
		_refresh()   # i bauli possono essere cambiati
	elif item:
		_play(reject_sound)


func _take_output() -> void:
	if not _valid():
		return
	var before := station.output.to_save()
	for i in station.output.inventory.slots.size():
		Supplies.collect(station.output, i, _player)
	_refresh()
	if station.output.to_save() == before:
		_play(reject_sound)
	elif not before.is_empty():
		_play(place_sounds.get(load(before[0][0]).sound_family()))


func _can_drop_on_bag(_at: Vector2, data: Variant) -> bool:
	return data is int and data >= MATERIAL and _valid()


## Dalla stazione torna indietro; da «Nei bauli» se ne prende una pila.
func _drop_on_bag(_at: Vector2, data: Variant) -> void:
	if not _can_drop_on_bag(_at, data):
		return
	if data < STORE:
		_back(data)
	elif data - STORE < _stored.size():
		var item := _stored[data - STORE]
		_play(place_sounds.get(item.sound_family()) if Supplies.fetch(item, item.max_stack, _player) > 0 else reject_sound)


func _can_drop_on_station(_at: Vector2, data: Variant) -> bool:
	if data is int and data >= STORE:
		return _valid()
	if not (data is int and data >= BAG and data < MATERIAL and _valid()):
		return false
	return station.slot_for(_player.inventory.slots[data - BAG].item) != null


func _drop_on_station(_at: Vector2, data: Variant) -> void:
	if data is int and data >= STORE:
		_put_stored(data - STORE)
	elif data is int and data >= BAG and data < MATERIAL:
		_put(data - BAG)


## Barra, secondi che mancano, suono di lavoro; chiusura allontanandosi.
func _process(delta: float) -> void:
	if not _valid():
		hide()
		return
	var flat: Vector3 = station.global_position - _player.global_position
	flat.y = 0.0
	if flat.length() > _player.container_reach + CLOSE_MARGIN:
		hide()
		return
	station.update()
	var working := station.is_working()
	%Progress.value = station.progress()
	%TimeLeft.text = _time((1.0 - station.progress()) * station.work_time()) if working else "–"
	if working and not station.work_sounds.is_empty():
		_next_beat -= delta
		if _next_beat <= 0.0:
			_work_beat()


## Il lavoro che si sente: pochi colpi calmi di un attrezzo, silenzio, poi l'altro. Un colpo ogni 0,9 s a caso fra sega e pialla, senza
## mai smettere, stancava subito: le assi durano minuti.
func _work_beat() -> void:
	if _strokes == 0:
		_strokes = randi_range(STROKES.x, STROKES.y)
		%WorkSound.stream = station.work_sounds[_turns % station.work_sounds.size()]
		_turns += 1
	%WorkSound.play()
	_strokes -= 1
	_next_beat = randf_range(station.work_beat.x, station.work_beat.y)
	if _strokes == 0:
		_next_beat += randf_range(REST.x, REST.y) * minf(1.0 + 0.4 * (_turns - 1), REST_MOST)


func _refresh() -> void:
	if not _player or not is_visible_in_tree() or not _valid():
		return
	var slots: Array = _player.inventory.slots
	_add_bag_slots()
	for i in _bag.size():
		var item: ItemData = slots[i].item
		_bag[i].show_item(item, slots[i].quantity, BAG + i == _selected and item != null, slots[i].condition())
		_bag[i].modulate.a = 1.0 if item == null or station.slot_for(item) else FADED
	%Count.text = "%d / %d slot" % [slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0), slots.size()]
	_show_stored()
	var recipe := station.recipe()
	var first: RecipeData = station.recipes[0] if not station.recipes.is_empty() else null
	var below := station.below(recipe) if recipe else station.fuel
	_show_slot(_material, station.material, MATERIAL, station.above(recipe if recipe else first) if first else null)
	_show_slot(_fuel, station.fuel_slot, FUEL, below)
	%FuelLabel.text = below.display_name if below else ""
	var out: Inventory.Slot = station.output.inventory.slots[0]
	_show_slot(_output, out, OUTPUT, (recipe if recipe else first).result if first else null)
	var working := station.is_working()
	%Arrow.modulate = Ink.ICE if working else Color(1.0, 1.0, 1.0, 0.28)
	%Progress.value = station.progress()
	%Take.disabled = station.output.is_empty()
	%Status.text = _status(recipe)


## «Nei bauli»: gli oggetti del magazzino che la stazione prende, in fila; nessuno (o fuori casa) = la fila non c'è.
func _show_stored() -> void:
	var here := Supplies.stored(_player)
	_stored.assign(here.keys().filter(func(item: ItemData) -> bool: return station.slot_for(item) != null))
	_stored.sort_custom(func(a: ItemData, b: ItemData) -> bool: return a.display_name < b.display_name)
	for i in range(_store.size(), _stored.size()):
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2.ONE * STORE_PX
		slot.pressed.connect(_tap.bind(STORE + i))
		slot.drag_index = STORE + i
		slot.item_dropped.connect(func(_from: int) -> void: _play(reject_sound))   # qui si prende soltanto
		%StoreRow.add_child(slot)
		_store.append(slot)
	for i in _store.size():
		_store[i].visible = i < _stored.size()
		if i < _stored.size():
			_store[i].show_item(_stored[i], here[_stored[i]], STORE + i == _selected)
		_store[i].custom_minimum_size = Vector2.ONE * minf(STORE_PX, floorf((STORE_WIDTH + 4.0) / maxi(_stored.size(), 1)) - 4.0)
	%Store.visible = not _stored.is_empty()


func _show_slot(view: ItemSlot, slot: Inventory.Slot, index: int, ghost: ItemData) -> void:
	view.show_item(slot.item, slot.quantity, index == _selected and slot.item != null)
	var g: TextureRect = _ghosts[view]
	g.visible = slot.item == null and ghost != null
	g.texture = ghost.icon if ghost else null


## Riga sotto le caselle: cosa sta facendo o cosa manca.
func _status(recipe: RecipeData) -> String:
	if station.is_working():
		return "%s · ancora %d" % [recipe.result.display_name, station.batches()]
	if recipe == null:
		return "Metti il materiale nella casella%s: vedi Ricette" % (" sopra" if %FuelBox.visible else "")
	var need: int = recipe.ingredients[station.material.item]
	if station.material.quantity < need:
		return "%s: ne servono %d per volta" % [station.material.item.display_name, need]
	if station.batches() == 0:
		var below := station.below(recipe)
		if station.fuel_slot.is_empty():
			return "Sotto manca: %s" % " o ".join(station.pairs(station.material.item).map(
					func(item: ItemData) -> String: return item.display_name))
		if station.fuel_slot.item != below:
			return "%s qui non serve: sotto ci va %s" % [station.fuel_slot.item.display_name, below.display_name]
		return "%s: ne servono %d per volta" % [below.display_name, recipe.ingredients[below]]
	var out: Inventory.Slot = station.output.inventory.slots[0]
	if out.item and out.item != recipe.result:
		return "Ritira quello che è pronto per continuare"
	return "Pronti pieni: ritira per continuare"


## Tempo corto: «48 s», «5 min», «9:20».
func _time(seconds: float) -> String:
	var left := ceili(seconds)
	if left < 60:
		return "%d s" % left
	return "%d min" % (left / 60) if left % 60 == 0 else "%d:%02d" % [left / 60, left % 60]


## Elenco da consultare: ingredienti » risultato, nome e tempo (o il livello che la apre).
func _show_recipes() -> void:
	if not _valid():
		return
	%ListTitle.text = "Ricette · %s" % station.title
	for child in %Rows.get_children():
		child.queue_free()
	for r in station.recipes:
		var open := station.is_open(r)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		row.modulate.a = 1.0 if open else CLOSED
		%Rows.add_child(row)
		for item in r.ingredients:
			_add_icon(row, item, r.ingredients[item])
		var arrow := Label.new()
		arrow.text = "»"
		arrow.theme_type_variation = &"NameLabel"
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(arrow)
		_add_icon(row, r.result, r.result_quantity)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_label := Label.new()
		name_label.text = r.result.display_name
		name_label.theme_type_variation = &"NameLabel"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		text.add_child(name_label)
		var time := Label.new()
		time.text = _time(r.craft_time * CraftingStation.pace_of(r.station)) if open else "Livello %d" % r.level
		time.theme_type_variation = &"DimLabel"
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		text.add_child(time)
		row.add_child(text)
	var more := {}   # quello che la stazione apre ma si crea dal Crafting: chi cerca qui il piccone di ferro lo legge
	for r in RecipeBook.by_hand():
		if r.station == station.station:
			more[RecipeData.CATEGORY_NAMES[r.category].to_lower()] = true
	if not more.is_empty():
		var note := Label.new()
		note.text = "Dal Crafting, con %s: %s" % [RecipeData.STATIONS[station.station].name, ", ".join(more.keys())]
		note.theme_type_variation = &"DimLabel"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		%Rows.add_child(note)
	%RecipeList.show()


## Icona dell'elenco ricette: tenendola premuta si apre la scheda dell'oggetto (ItemSlot).
func _add_icon(row: Container, item: ItemData, quantity: int) -> void:
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(64, 64)
	row.add_child(slot)
	slot.show_item(item, quantity, false)


func _on_visibility_changed() -> void:
	set_process(visible)
	_next_beat = 0.8                       # dopo il suono d'apertura
	_strokes = 0
	_turns = 0
	if not visible:
		%RecipeList.hide()
		if station and is_instance_valid(station) and station.changed.is_connected(_refresh):
			station.changed.disconnect(_refresh)
		station = null
	_refresh()


func _play(stream: AudioStream) -> void:
	if stream:
		%ItemSound.stream = stream
		%ItemSound.play()


func _play_open_close() -> void:
	if visible == _was_visible:
		return
	_was_visible = visible
	(%OpenSound if visible else %CloseSound).play()


## Una casella per ogni casella dello zaino, che cambiano con quello che si ha sulla schiena.
func _add_bag_slots() -> void:
	var count: int = _player.inventory.slots.size()
	while _bag.size() > count:
		_bag.pop_back().free()
	for i in range(_bag.size(), count):
		var slot := ItemSlot.new()
		slot.pressed.connect(_tap.bind(BAG + i))
		slot.drag_index = BAG + i
		slot.item_dropped.connect(func(from: int): _drop_on_bag(Vector2.ZERO, from))
		%BagGrid.add_child(slot)
		_bag.append(slot)
	# Come nel pannello Bottino, ma sei righe da 80 px stanno nello schermo: le colonne crescono da 31 caselle.
	%BagGrid.columns = ItemSlot.bag_columns(count, get_viewport_rect().size.x, 30)
	for slot in _bag:
		slot.custom_minimum_size = Vector2.ONE * (72 if %BagGrid.columns == 6 else 80)
