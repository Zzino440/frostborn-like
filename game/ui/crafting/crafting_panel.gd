extends Control
## Schermata Crafting (bozza CraftingD kit D del canvas UI, docs/ui.md): ricette a sinistra, scheda a destra con
## l'icona grande su un alone, ingredienti «posseduti / richiesti» (rossi se mancano) e Crea.
## Le ricette vengono da data/recipes/ (RecipeBook), con una linguetta per categoria (`RecipeData.category`) e l'elenco che
## scorre. Si vedono quelle che non si lavorano nelle caselle di una stazione (`queued`, pannello in game/ui/station/); quelle con
## `station` (oggetti di ferro: fucina) solo se quella stazione è nella base (Hearth.has_station; docs/gameplay.md →
## «Stazioni e metallo»). Un arredo che il focolare non apre ancora si vede spento con «Focolare N». L'elenco si rifà a ogni apertura.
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

var recipes: Array[RecipeData] = RecipeBook.by_hand()

var _shown: Array[RecipeData] = []       ## ricette visibili, nell'ordine di `recipes`
var _category := -1                      ## linguetta scelta (RecipeData.Category); -1 = tutte
var _tabs: Dictionary[int, Button] = {}  ## categoria → linguetta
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


func _ready() -> void:
	%Close.pressed.connect(hide)
	_craft.pressed.connect(_on_craft)
	visibility_changed.connect(_on_visibility_changed, CONNECT_DEFERRED)
	set_process(false)
	for category in [-1] + RecipeData.Category.values():
		var tab := Button.new()
		tab.text = "Tutto" if category < 0 else RecipeData.CATEGORY_NAMES[category]
		tab.custom_minimum_size = Vector2(76, 52)
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(_on_tab.bind(category))
		%Tabs.add_child(tab)
		_tabs[category] = tab
	_build_grid()


func _on_tab(category: int) -> void:
	if _crafting or category == _category:
		return
	_category = category
	%Scroll.scroll_vertical = 0
	_build_grid()


## Aperto da una stazione dove si lavora a mano (CraftingPlace): si parte dalla sua linguetta.
func open_tab(category: int) -> void:
	_on_tab(category)


## Ricette che si possono vedere adesso, di tutte le categorie.
func _open_recipes() -> Array[RecipeData]:
	return recipes.filter(func(r: RecipeData) -> bool:
		return Hearth.has_station(r.station))


func _build_grid() -> void:
	for child in %Grid.get_children():
		%Grid.remove_child(child)
		child.queue_free()
	_tiles.clear()
	_names.clear()
	var picked: RecipeData = _shown[_selected] if _selected < _shown.size() else null
	var open := _open_recipes()
	for category in _tabs:   # una categoria ancora vuota non si mostra
		_tabs[category].visible = category < 0 or open.any(func(r: RecipeData) -> bool: return r.category == category)
		_tabs[category].theme_type_variation = &"SlotSelected" if category == _category else &"IconButton"
	_shown = open.filter(func(r: RecipeData) -> bool: return _category < 0 or r.category == _category)
	_selected = maxi(0, _shown.find(picked))
	for i in _shown.size():
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(132, 132)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS   # il dito che trascina fa scorrere l'elenco
		slot.pressed.connect(_select.bind(i))
		var label := Label.new()   # nome dentro la tessera, in basso a sinistra sopra l'icona (pannelli F)
		var locked := Hearth.item_needs(_shown[i].result)   # arredo da focolare più alto: si vede, spento, con quale serve
		label.text = _shown[i].result.display_name if locked == "" else locked
		slot.modulate.a = 1.0 if locked == "" else 0.5
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_left = 8
		label.offset_right = -6
		label.offset_bottom = -4
		label.grow_vertical = Control.GROW_DIRECTION_BEGIN
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 2
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_constant_override(&"outline_size", 6)
		label.add_theme_color_override(&"font_outline_color", Color(0.06, 0.08, 0.1, 0.85))
		label.add_theme_constant_override(&"line_spacing", -4)
		slot.add_child(label)
		%Grid.add_child(slot)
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
	_next_beat = randf_range(WORK_BEAT.x, WORK_BEAT.y)


func _finish() -> void:
	var recipe := _crafting
	_stop()
	if not Crafting.craft(recipe, _player.inventory):   # lo zaino cambia → _refresh
		return
	%DoneSound.play()
	crafted.emit(recipe.result, recipe.result_quantity)
	GameEvents.crafted.emit(recipe.result, recipe.result_quantity)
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
	if visible and not _crafting:
		_build_grid()   # stazioni costruite o smantellate nel frattempo
	_refresh()


func _refresh() -> void:
	if not _player or not is_visible_in_tree():   # chiuso: si aggiorna all'apertura (ogni cambio arma costava ~1 ms)
		return
	if _shown.is_empty():
		return
	for i in _tiles.size():
		_tiles[i].show_item(_shown[i].result, _shown[i].result_quantity, i == _selected)
		if i == _selected:   # stessa misura, solo più chiaro: il nome non salta
			_names[i].add_theme_color_override(&"font_color", Color("#ffffff"))
		else:
			_names[i].add_theme_color_override(&"font_color", Color("#c3cdd2"))
	var recipe := _shown[_selected]
	%BigIcon.texture = recipe.result.icon
	%RecipeName.text = recipe.result.display_name
	%RecipeDescription.text = recipe.result.description
	for child in %Ingredients.get_children():
		child.queue_free()
	for item in recipe.ingredients:
		%Ingredients.add_child(_ingredient(item, recipe.ingredients[item]))
	var check := Crafting.check(recipe, _player.inventory)
	var locked := Hearth.item_needs(recipe.result)   # arredo che il focolare non apre ancora: «Focolare 3»
	_craft.disabled = check != Crafting.Check.OK or locked != ""
	_craft.text = locked if locked != "" else CRAFT_TEXT[check]


## Ingrediente: casella 96×96 con l'icona e dentro, in basso a destra, «posseduti/richiesti», rosso se non bastano.
## Tenendola premuta si apre la scheda dell'oggetto (ItemSlot), come nello Zaino.
func _ingredient(item: ItemData, need: int) -> ItemSlot:
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(96, 96)
	slot.show_item(item, 1, false)
	var have: int = _player.inventory.get_item_count(item)
	var label := Label.new()
	label.text = "%d/%d" % [have, need]
	label.theme_type_variation = &"NameLabel" if have >= need else &"MissingLabel"
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	label.offset_right = -6
	label.offset_bottom = -2
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.add_theme_constant_override(&"outline_size", 6)
	label.add_theme_color_override(&"font_outline_color", Color(0.06, 0.08, 0.1, 0.9))
	slot.add_child(label)
	return slot
