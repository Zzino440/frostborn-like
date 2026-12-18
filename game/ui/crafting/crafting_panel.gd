extends Control
## Schermata Crafting (bozza CraftingD kit D del canvas UI, docs/ui.md): ricette a sinistra, scheda a destra con
## l'icona grande su un alone, ingredienti «posseduti / richiesti» (rossi se mancano) e Crea.
## Le ricette sono quelle elencate qui (data/recipes/), non si cercano nelle cartelle. Aperto col tasto C mostra quelle
## senza stazione; aperto da una stazione (`use_station`, docs/gameplay.md → «Stazioni e metallo») solo le sue.
## Ricette in coda (`RecipeData.queued`, fusioni della fucina): «Metti in coda» paga subito e la stazione lavora da sola;
## sotto gli ingredienti la coda col tempo che manca e i pezzi pronti con «Ritira».
## Crea: barra «Creazione…» lunga RecipeData.craft_time con passate di coltello e colpetti di martello a caso,
## poi Crafting.craft, suono di fine e l'icona che sobbalza. Chiudere non ferma niente: la barra finisce anche a menu chiuso (gli ingredienti si tolgono a barra piena).
## Suoni: tools/audio/build_crafting_sounds.py, bus SFX.

## Creazione finita (anche a pannello chiuso): l'HUD mostra la notifica «Creato».
signal crafted(item: ItemData, quantity: int)

const CRAFT_TEXT := {
	Crafting.Check.OK: "Crea",
	Crafting.Check.MISSING: "Mancano materiali",
	Crafting.Check.FULL: "Zaino pieno",
}
const WORK_BEAT := Vector2(0.30, 0.42)   ## pausa a caso tra due passate di coltello (s)
const TAP_EVERY := 3                     ## un colpetto di martello ogni 3 passate…
const TAP_DELAY := Vector2(0.08, 0.14)   ## …subito dopo la passata

@export var recipes: Array[RecipeData] = []

var station: CraftingStation             ## stazione da cui è aperto; null = pannello C (ricette senza stazione)
var _shown: Array[RecipeData] = []       ## ricette della stazione, nell'ordine di `recipes`
var _player: Node
var _tiles: Array[ItemSlot] = []
var _names: Array[Label] = []
var _selected := 0
var _crafting: RecipeData                ## ricetta in corso; null = barra ferma
var _elapsed := 0.0
var _next_beat := 0.0
var _beat := 0
var _was_visible := false

@onready var _craft: Button = %Craft
@onready var _progress: ProgressBar = %Progress
@onready var _title: Label = $Panel/Content/Header/Title
@onready var _whittle: AudioStream = %WorkSound.stream   ## coltello: lavoro senza stazione o di una stazione senza suono
var _queue_box := HBoxContainer.new()    ## coda della stazione: stato e Ritira
var _queue_label := Label.new()
var _take := Button.new()
var _tick := Timer.new()                 ## 1 s, a pannello aperto su una stazione con coda: tempo che manca


func _ready() -> void:
	%Close.pressed.connect(hide)
	_craft.pressed.connect(_on_craft)
	visibility_changed.connect(_on_visibility_changed, CONNECT_DEFERRED)
	set_process(false)
	_queue_label.theme_type_variation = &"DimLabel"
	_queue_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_queue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_queue_box.add_child(_queue_label)
	_take.text = "Ritira"
	_take.focus_mode = Control.FOCUS_NONE
	_take.custom_minimum_size = Vector2(120, 44)
	_take.pressed.connect(_on_take)
	_queue_box.add_child(_take)
	%Ingredients.add_sibling(_queue_box)
	_tick.wait_time = 1.0
	_tick.timeout.connect(_on_tick)
	add_child(_tick)
	_build_grid()


## Apre sulle ricette della stazione (null = quelle senza stazione, pannello C).
func use_station(s: CraftingStation) -> void:
	if station and station.changed.is_connected(_refresh):
		station.changed.disconnect(_refresh)
	station = s
	if station:
		station.changed.connect(_refresh)
		station.update()
	_title.text = station.title if station else "Crafting"
	%WorkSound.stream = station.work_sound if station and station.work_sound else _whittle
	_build_grid()


func _build_grid() -> void:
	for child in %Grid.get_children():
		%Grid.remove_child(child)
		child.queue_free()
	_tiles.clear()
	_names.clear()
	var id := station.station if station else &""
	_shown = recipes.filter(func(r: RecipeData) -> bool: return r.station == id)
	_selected = 0
	for i in _shown.size():
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override(&"separation", 6)
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(96, 96)
		slot.pressed.connect(_select.bind(i))
		tile.add_child(slot)
		var label := Label.new()
		label.text = _shown[i].result.display_name
		label.theme_type_variation = &"DimLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(label)
		%Grid.add_child(tile)
		_tiles.append(slot)
		_names.append(label)
	_refresh()


func bind(player: Node) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)
	_refresh()


func _select(index: int) -> void:
	if _crafting:
		return
	_selected = index
	_refresh()


func _on_craft() -> void:
	var recipe := _shown[_selected]
	if recipe.queued:
		if station and station.enqueue(recipe, _player.inventory):
			%TapSound.play()
			_refresh()
		return
	if Crafting.check(recipe, _player.inventory) != Crafting.Check.OK:
		return
	_crafting = recipe
	_elapsed = 0.0
	_next_beat = 0.0
	_beat = 0
	_progress.value = 0.0
	_craft.hide()
	_progress.show()
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	_progress.value = _elapsed / _crafting.craft_time
	_next_beat -= delta
	if _next_beat <= 0.0:
		_work_beat()
	if _elapsed >= _crafting.craft_time:
		_finish()


func _work_beat() -> void:
	%WorkSound.play()
	_beat += 1
	if _beat % TAP_EVERY == 0:
		get_tree().create_timer(randf_range(TAP_DELAY.x, TAP_DELAY.y)).timeout.connect(%TapSound.play)
	var beat := station.work_beat if station and station.work_beat != Vector2.ZERO else WORK_BEAT
	_next_beat = randf_range(beat.x, beat.y)


func _finish() -> void:
	var recipe := _crafting
	_stop()
	if not Crafting.craft(recipe, _player.inventory):   # lo zaino cambia → _refresh
		return
	%DoneSound.play()
	crafted.emit(recipe.result, recipe.result_quantity)
	Input.vibrate_handheld(40)
	var icon: Control = %BigIcon
	icon.pivot_offset = icon.size / 2
	var tween := create_tween()
	tween.tween_property(icon, ^"scale", Vector2(1.18, 1.18), 0.09).set_ease(Tween.EASE_OUT)
	tween.tween_property(icon, ^"scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _stop() -> void:
	_crafting = null
	set_process(false)
	_progress.hide()
	_craft.show()


## Differito: Hud._toggle nasconde e riapre nello stesso frame, conta solo lo stato finale.
func _on_visibility_changed() -> void:
	if visible == _was_visible:
		return
	_was_visible = visible
	(%OpenSound if visible else %CloseSound).play()
	if visible and station and station.queue_size > 0:
		_tick.start()
	else:
		_tick.stop()
	_refresh()


func _on_tick() -> void:
	if station:
		station.update()   # se esce un pezzo, `changed` → _refresh
	_refresh()


func _on_take() -> void:
	if station:
		station.output.take_all(_player)


func _refresh() -> void:
	if not _player or not is_visible_in_tree():   # chiuso: si aggiorna all'apertura (ogni cambio arma costava ~1 ms)
		return
	_queue_box.visible = station != null and station.queue_size > 0
	if _queue_box.visible:
		_show_queue()
	if _shown.is_empty():
		return
	for i in _tiles.size():
		_tiles[i].show_item(_shown[i].result, _shown[i].result_quantity, i == _selected)
		if i == _selected:   # stessa misura, solo più chiaro: il nome non salta
			_names[i].add_theme_color_override(&"font_color", Color("#f2f2ee"))
		else:
			_names[i].remove_theme_color_override(&"font_color")
	var recipe := _shown[_selected]
	%BigIcon.texture = recipe.result.icon
	%RecipeName.text = recipe.result.display_name
	%RecipeDescription.text = recipe.result.description
	for child in %Ingredients.get_children():
		child.queue_free()
	for item in recipe.ingredients:
		%Ingredients.add_child(_ingredient(item, recipe.ingredients[item]))
	if recipe.queued:
		var missing := recipe.ingredients.keys().any(
				func(item: ItemData) -> bool: return not _player.inventory.has_item(item, recipe.ingredients[item]))
		var full := station == null or station.queue.size() >= station.queue_size
		_craft.disabled = missing or full
		_craft.text = "Mancano materiali" if missing else ("Coda piena" if full else "Metti in coda")
		return
	var check := Crafting.check(recipe, _player.inventory)
	_craft.disabled = check != Crafting.Check.OK
	_craft.text = CRAFT_TEXT[check]


## «In coda 3/10 · prossimo tra 12 s · pronti: 2 Lingotto di ferro» e Ritira acceso se c'è qualcosa.
func _show_queue() -> void:
	var parts: PackedStringArray = []
	if station.queue.is_empty():
		parts.append("Coda vuota")
	else:
		var left := ceili((1.0 - station.progress()) * station.queue[0].craft_time)
		parts.append("In coda %d/%d · prossimo tra %d s" % [station.queue.size(), station.queue_size, left])
	var done := {}
	for slot in station.output.inventory.slots:
		if not slot.is_empty():
			done[slot.item] = done.get(slot.item, 0) + slot.quantity
	for item: ItemData in done:
		parts.append("pronti: %d %s" % [done[item], item.display_name])
	_queue_label.text = " · ".join(parts)
	_take.disabled = done.is_empty()


## Ingrediente: slot 64×64 con l'icona e sotto «posseduti / richiesti», rosso se non bastano.
func _ingredient(item: ItemData, need: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(64, 64)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.show_item(item, 1, false)
	box.add_child(slot)
	var have: int = _player.inventory.get_item_count(item)
	var label := Label.new()
	label.text = "%d / %d" % [have, need]
	label.theme_type_variation = &"NameLabel" if have >= need else &"MissingLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	return box
