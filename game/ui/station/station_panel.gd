extends Control
## Pannello di una stazione (artboard «Stazione – fucina / banco da lavoro» del canvas UI, docs/ui.md → «Stazioni»):
## zaino a sinistra, stazione a destra con la casella del materiale (sopra), la legna (sotto, solo se la stazione ha
## `fuel`), freccia con barra e secondi che mancano, casella dei pronti e Ritira. Doppio tocco o trascinare (come il
## baule): dallo zaino la pila va da sola nella casella giusta; da una casella della stazione torna nello zaino.
## Le caselle dello zaino che la stazione non accetta sono sbiadite. «Ricette» apre l'elenco da consultare.
## Mentre la stazione lavora suona il suo `work_sound` (banco: sega e pialla). Si chiude allontanandosi come il Bottino.

const CLOSE_MARGIN := 0.6              ## metri oltre container_reach prima di chiudersi da solo
const DOUBLE_TAP := 0.4
const BAG := 1000                      ## indici delle caselle dello zaino: BAG + i
const MATERIAL := 2000
const FUEL := 2001
const OUTPUT := 2002
const FADED := 0.4                     ## zaino: oggetti che la stazione non prende
const GHOST := 0.22                    ## casella vuota: icona di quello che ci va

@export var place_sounds: Dictionary[ItemData.Sound, AudioStream] = {}
@export var reject_sound: AudioStream

var station: CraftingStation
var _player: Node
var _bag: Array[ItemSlot] = []
var _material := ItemSlot.new()
var _fuel := ItemSlot.new()
var _output := ItemSlot.new()
var _ghosts := {}                      ## ItemSlot → TextureRect con l'icona sbiadita
var _selected := -1
var _selected_at := 0.0
var _next_beat := 0.0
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
		%FuelBox.visible = station.fuel != null
		%MaterialLabel.text = station.material_label if station.material_label else ("Minerale" if station.fuel else "Materiale")
	_refresh()


func _valid() -> bool:
	return _player != null and station != null and is_instance_valid(station) and not station.is_queued_for_deletion()


## Primo tocco: seleziona; secondo tocco sulla stessa casella entro DOUBLE_TAP: la sposta dall'altra parte.
func _tap(index: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if index == _selected and now - _selected_at <= DOUBLE_TAP:
		_selected = -1
		if index >= MATERIAL:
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


## Casella della stazione → zaino.
func _back(index: int) -> void:
	if not _valid():
		return
	var item: ItemData
	var moved := 0
	if index == OUTPUT:
		item = station.output.inventory.slots[0].item
		moved = station.output.take(0, _player) if item else 0
	else:
		var slot := station.material if index == MATERIAL else station.fuel_slot
		item = slot.item
		moved = station.take_back(slot, _player.inventory)
	if moved > 0:
		_play(place_sounds.get(item.sound_family()))
	elif item:
		_play(reject_sound)


func _take_output() -> void:
	if not _valid():
		return
	var before := station.output.to_save()
	station.output.take_all(_player)
	if station.output.to_save() == before:
		_play(reject_sound)
	elif not before.is_empty():
		_play(place_sounds.get(load(before[0][0]).sound_family()))


func _can_drop_on_bag(_at: Vector2, data: Variant) -> bool:
	return data is int and data >= MATERIAL and _valid()


func _drop_on_bag(_at: Vector2, data: Variant) -> void:
	if data is int and data >= MATERIAL:
		_back(data)


func _can_drop_on_station(_at: Vector2, data: Variant) -> bool:
	if not (data is int and data >= BAG and data < MATERIAL and _valid()):
		return false
	return station.slot_for(_player.inventory.slots[data - BAG].item) != null


func _drop_on_station(_at: Vector2, data: Variant) -> void:
	if data is int and data >= BAG and data < MATERIAL:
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
	%TimeLeft.text = "%d s" % ceili((1.0 - station.progress()) * station.recipe().craft_time) if working else "–"
	if working and station.work_sound:
		_next_beat -= delta
		if _next_beat <= 0.0:
			%WorkSound.stream = station.work_sound
			%WorkSound.play()
			var beat := station.work_beat if station.work_beat != Vector2.ZERO else Vector2(0.8, 1.1)
			_next_beat = randf_range(beat.x, beat.y)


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
	var recipe := station.recipe()
	var first: RecipeData = station.recipes[0] if not station.recipes.is_empty() else null
	_show_slot(_material, station.material, MATERIAL, _input_of(recipe if recipe else first))
	_show_slot(_fuel, station.fuel_slot, FUEL, station.fuel)
	var out: Inventory.Slot = station.output.inventory.slots[0]
	_show_slot(_output, out, OUTPUT, (recipe if recipe else first).result if first else null)
	var working := station.is_working()
	%Arrow.modulate = Color("#e3a24a") if working else Color("#3a454c")
	%Progress.value = station.progress()
	%Take.disabled = station.output.is_empty()
	%Status.text = _status(recipe)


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
		var names := station.recipes.map(func(r: RecipeData) -> String: return _input_of(r).display_name.to_lower())
		return "Metti %s nella casella sopra" % " o ".join(names) if station.fuel else "Metti %s nella casella" % " o ".join(names)
	var need: int = recipe.ingredients[station.material.item]
	if station.material.quantity < need:
		return "Servono %d %s" % [need, station.material.item.display_name.to_lower()]
	if station.batches() == 0:
		return "Metti la legna nella casella sotto"
	var out: Inventory.Slot = station.output.inventory.slots[0]
	if out.item and out.item != recipe.result:
		return "Ritira %s per continuare" % out.item.display_name.to_lower()
	return "Pronti pieni: ritira per continuare"


## Materiale della ricetta: l'ingrediente che non è il combustibile della stazione.
func _input_of(recipe: RecipeData) -> ItemData:
	if recipe == null:
		return null
	for item in recipe.ingredients:
		if item != station.fuel:
			return item
	return null


## Elenco da consultare: ingredienti ▶ risultato, nome e tempo.
func _show_recipes() -> void:
	if not _valid():
		return
	%ListTitle.text = "Ricette · %s" % station.title
	for child in %Rows.get_children():
		child.queue_free()
	for r in station.recipes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		for item in r.ingredients:
			row.add_child(_icon(item, r.ingredients[item]))
		var arrow := Label.new()
		arrow.text = "▶"
		arrow.theme_type_variation = &"DimLabel"
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(arrow)
		row.add_child(_icon(r.result, r.result_quantity))
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_label := Label.new()
		name_label.text = r.result.display_name
		name_label.theme_type_variation = &"NameLabel"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		text.add_child(name_label)
		var time := Label.new()
		time.text = "%d s" % roundi(r.craft_time)
		time.theme_type_variation = &"DimLabel"
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		text.add_child(time)
		row.add_child(text)
		%Rows.add_child(row)
	%RecipeList.show()


## Icona dell'elenco ricette: tenendola premuta si apre la scheda dell'oggetto (ItemSlot).
func _icon(item: ItemData, quantity: int) -> ItemSlot:
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(64, 64)
	slot.show_item(item, quantity, false)
	return slot


func _on_visibility_changed() -> void:
	set_process(visible)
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


## Una casella per ogni casella dello zaino; chiamata anche quando uno zaino lo allarga.
func _add_bag_slots() -> void:
	for i in range(_bag.size(), _player.inventory.slots.size()):
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(80, 80)
		slot.pressed.connect(_tap.bind(BAG + i))
		slot.drag_index = BAG + i
		slot.item_dropped.connect(func(from: int): _drop_on_bag(Vector2.ZERO, from))
		%BagGrid.add_child(slot)
		_bag.append(slot)
