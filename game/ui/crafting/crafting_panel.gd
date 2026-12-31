extends Control
## Schermata Crafting (bozza CraftingD kit D del canvas UI, docs/ui.md → «Crafting»): a sinistra le ricette, una sezione per
## categoria (`RecipeData.category`) e una linguetta per vederne una sola; a destra la scheda con icona, numeri, ingredienti e Crea.
## Le ricette vengono da data/recipes/ (RecipeBook), tranne quelle che si lavorano nelle caselle di una stazione (`queued`,
## game/ui/station/). In fondo a ogni sezione, sbiadite, quelle che si apriranno: a un livello di Fama (`RecipeData.level`) o con
## una stazione costruita (`RecipeData.STATIONS`), o un arredo a un gradino del focolare (Hearth.item_needs). Così si vede sempre il prossimo pezzo.
## Segni sulle tessere: spunta = si può creare adesso, freccia in su = più Forza di quello che si porta, «Nuova» = appena aperta e
## mai guardata (non per un pezzo che non è meglio di quello che si usa), lucchetto con «Liv. 8» o la stazione = chiusa.
## Gli ingredienti si contano nello zaino e, dentro il recinto, anche nei bauli (Supplies); chi migliora un pezzo lo può avere
## addosso (Crafting.uses_worn). Toccando un ingrediente si va alla sua ricetta («Torna a: …» riporta
## indietro di un passo) o si legge dove si trova.
## «Segna» tiene la ricetta fra gli obiettivi sullo schermo (Saga.pin). Su un arredo che si ha già, a casa, al suo posto c'è «Posa»:
## la Costruzione si apre con quello in mano.
## Crea: barra «Creazione…» lunga RecipeData.craft_time con passate di coltello e colpetti di martello a caso,
## poi Crafting.craft_for, suono di fine e l'icona che sobbalza. Chiudere non ferma niente: la barra finisce anche a menu chiuso (gli ingredienti si tolgono a barra piena).
## Di quello che si impila se ne fanno fino a MOST di fila (− / +): una barra per pezzo, gli ingredienti se ne vanno pezzo per
## pezzo; un tocco sulla barra ferma dopo quello in corso.
## Suoni: tools/audio/build_crafting_sounds.py, bus SFX.

## Creazione finita (anche a pannello chiuso): l'HUD mostra la notifica «Creato».
signal crafted(item: ItemData, quantity: int)
## Quante ricette appena aperte non si sono ancora guardate: il numero sul pulsante dell'HUD.
signal news_changed(count: int)
## «Posa» toccato: apre la Costruzione l'HUD.
signal place_asked(item: ItemData)

const CRAFT_TEXT := {
	Crafting.Check.OK: "Crea",
	Crafting.Check.MISSING: "Mancano materiali",
	Crafting.Check.FULL: "Zaino pieno",
}
const LOCK := preload("res://assets/ui/icons/ui_lock.tres")
const PART := &"recipes"                 ## parte del salvataggio: le ricette già guardate
const COLUMNS := 4
const TILE := Vector2(132, 132)
const PIN := preload("res://assets/ui/icons/ui_pin.tres")
const INGREDIENT := 84.0                 ## lato di un ingrediente; da CROWD in su si stringono, la fila non esce dalla scheda
const CROWD := 6
const CLOSED := Color(0.72, 0.76, 0.8, 0.5)   ## tessera di una ricetta ancora chiusa
const MOST := 10                         ## pezzi di fila al massimo
const STOP_AFTER := 0.4                  ## s: prima, il tocco sulla barra è il doppio tocco su Crea e non ferma niente
const NOTES := 2                         ## righe «dove si trova» al massimo
const WORK_BEAT := Vector2(0.30, 0.42)   ## pausa a caso tra due passate di coltello (s)
const TAP_EVERY := 3                     ## un colpetto di martello ogni 3 passate…
const TAP_DELAY := Vector2(0.08, 0.14)   ## …subito dopo la passata

var recipes: Array[RecipeData] = RecipeBook.by_hand()

var _shown: Array[RecipeData] = []       ## ricette visibili, sezione per sezione: prima le aperte
var _category := -1                      ## linguetta scelta (RecipeData.Category); -1 = tutte
var _tabs: Dictionary[int, Button] = {}  ## categoria → linguetta
var _player: Node
var _tiles: Array[ItemSlot] = []
var _names: Array[Label] = []
var _badges: Array[Label] = []
var _locks: Array[TextureRect] = []
var _marks: Array[Panel] = []            ## il segno «scelta», sopra il nome
var _built := {}                         ## stazione → c'è nella base (riletto a ogni apertura)
var _drawn := ""                         ## linguetta e ricette chiuse quando si è fatta la griglia: uguale = non si rifà
var _seen := {}                          ## ricette già guardate (nome del file): le altre aperte da un livello sono «Nuova»
var _asked: ItemData                     ## ingrediente toccato: la riga in basso parla di lui
var _selected := 0
var _trail: Array[RecipeData] = []       ## ricette da cui si è arrivati toccando un ingrediente: «Torna a: …»
var _amount := 1                         ## quanti farne di fila (− / +)
var _left := 0                           ## quanti ne restano dopo quello in corso
var _done := 0                           ## fatti in questa fila
var _crafting: RecipeData                ## ricetta in corso; null = barra ferma
var _elapsed := 0.0
var _next_beat := 0.0
var _beat := 0
var _was_visible := false
var _step := &""                         ## passo della saga per cui il pannello si è già aperto sulla sua ricetta

@onready var _craft: Button = %Craft
@onready var _progress: ProgressBar = %Progress


func _ready() -> void:
	%Close.pressed.connect(hide)
	_craft.pressed.connect(_on_craft)
	%Pin.pressed.connect(_on_pin)
	%Place.pressed.connect(func() -> void: place_asked.emit(_shown[_selected].result))
	%Less.pressed.connect(_change_amount.bind(-1))
	%More.pressed.connect(_change_amount.bind(1))
	%TrailBack.pressed.connect(_on_trail_back)
	_progress.gui_input.connect(_on_bar_input)
	%Ingredients.resized.connect(_fit_ingredients)
	visibility_changed.connect(_on_visibility_changed, CONNECT_DEFERRED)
	set_process(false)
	for category in [-1] + RecipeData.Category.values():
		var tab := RoomyButton.new()
		tab.text = "Tutto" if category < 0 else RecipeData.CATEGORY_NAMES[category]
		tab.custom_minimum_size = Vector2(76 if tab.text.length() < 10 else 102, 52)   # «Cibo e cure», scelta, toccava il bordo
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(_on_tab.bind(category))
		%Tabs.add_child(tab)
		_tabs[category] = tab
	SaveGame.register_part(PART, func() -> Dictionary: return {"seen": _seen.keys()}, _restore)
	Progress.changed.connect(_on_progress)
	Hearth.changed.connect(_on_progress)
	GameEvents.built.connect(_on_progress.unbind(1), CONNECT_DEFERRED)   # la stazione nuova apre le sue ricette
	Saga.changed.connect(_show_pin)


func _exit_tree() -> void:
	SaveGame.unregister_part(PART)


func _restore(saved: Dictionary) -> void:
	_seen = {}
	var names: Variant = saved.get("seen")
	if names is Array:
		for file in names:
			_seen[str(file)] = true
	news_changed.emit(_news())


func bind(player: Node) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)
	player.equipment.changed.connect(_refresh)
	player.held_changed.connect(_refresh.unbind(1))
	player.equipment.changed.connect(_count_news)   # un pezzo più forte addosso o nello zaino: quelli più deboli non sono più «Nuova»
	player.held_changed.connect(_count_news.unbind(1))
	player.inventory.changed.connect(_count_news)
	_build_grid()


## Numero delle ricette nuove sull'angolo del pulsante che apre il pannello (HUD).
func count_on(button: Button) -> void:
	var badge := Label.new()
	badge.theme_type_variation = &"NewBadge"
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(badge)
	var show_count := func(count: int) -> void:
		badge.text = str(count)
		badge.visible = count > 0
	news_changed.connect(show_count)
	show_count.call(_news())


# --- ricette aperte e chiuse ----------------------------------------------

## Cosa manca per aprire la ricetta («Livello 8», «Serve la fucina», «Focolare 2»); "" = aperta.
func why_closed(recipe: RecipeData) -> String:
	if Progress.level < recipe.level:
		return "Livello %d" % recipe.level
	if recipe.station != &"" and not _has_station(recipe.station):
		return "Serve %s" % RecipeData.STATIONS[recipe.station].name
	return Hearth.item_needs(recipe.result)   # un arredo che il focolare non apre ancora: «Focolare 3»


func _has_station(station: StringName) -> bool:
	if not _built.has(station):
		_built[station] = Hearth.has_station(station)
	return _built[station]


func _key(recipe: RecipeData) -> String:
	return recipe.resource_path.get_file().get_basename()


func _is_new(recipe: RecipeData) -> bool:
	return recipe.level > 1 and not _seen.has(_key(recipe)) and _worth_it(recipe.result) and why_closed(recipe) == ""


## Armi e vestiti meritano «Nuova» solo se danno più Forza (uno zaino, più caselle) di quello che si usa, addosso o nello zaino.
func _worth_it(item: ItemData) -> bool:
	if not _player or not (item.can_wear() or item.can_equip()):
		return true
	return ItemTooltip.is_better(item) and not _player.inventory.slots.any(func(slot: Inventory.Slot) -> bool:
		return slot.item and slot.item.power >= item.power and slot.item.bag_size >= item.bag_size and slot.item.kind == item.kind and (item.can_equip() or slot.item.slot == item.slot))


func _news() -> int:
	return recipes.filter(_is_new).size()


func _count_news() -> void:
	news_changed.emit(_news())


## Guardata: via il segno «Nuova».
func _look(recipe: RecipeData) -> void:
	if recipe.level > 1 and not _seen.has(_key(recipe)) and why_closed(recipe) == "":
		_seen[_key(recipe)] = true
		SaveGame.save_soon()
		news_changed.emit(_news())


## Livello o focolare saliti, stazione costruita, anche a pannello aperto: si riaprono sezioni e segni.
func _on_progress() -> void:
	_built.clear()
	news_changed.emit(_news())
	if is_visible_in_tree() and not _crafting:
		_build_grid()


# --- griglia --------------------------------------------------------------

func _on_tab(category: int) -> void:
	if _crafting or category == _category:
		return
	_category = category
	_amount = 1
	_trail.clear()   # la ricetta scelta può cambiare: «Torna a: …» non vale più
	_asked = null
	%Scroll.scroll_vertical = 0
	_build_grid()


## Aperto da una stazione dove si lavora a mano (CraftingPlace): si parte dalla sua linguetta.
func open_tab(category: int) -> void:
	_on_tab(category)


## Ricette di una categoria nell'ordine in cui si vedono: le aperte, poi le chiuse dalla più vicina.
func _of_category(category: int) -> Array[RecipeData]:
	var open: Array[RecipeData] = []
	var closed: Array[RecipeData] = []
	for recipe in recipes:
		if recipe.category == category:
			(open if why_closed(recipe) == "" else closed).append(recipe)
	var place := {}
	for i in closed.size():   # il numero di «Livello 8» o «Focolare 2»; a pari numero resta l'ordine della categoria
		place[closed[i]] = why_closed(closed[i]).to_int() * 1000 + i
	closed.sort_custom(func(a: RecipeData, b: RecipeData) -> bool: return place[a] < place[b])
	return open + closed


func _build_grid() -> void:
	_built.clear()
	var state := str([_category, recipes.map(why_closed)])
	news_changed.emit(_news())
	if state == _drawn:
		_refresh()
		return
	_drawn = state
	var picked: RecipeData = _shown[_selected] if _selected < _shown.size() else null
	for child in %Sections.get_children():
		%Sections.remove_child(child)
		child.queue_free()
	_shown.clear()
	_tiles.clear()
	_names.clear()
	_badges.clear()
	_locks.clear()
	_marks.clear()
	for category in _tabs:
		_tabs[category].theme_type_variation = &"SlotSelected" if category == _category else &"IconButton"
	for category in RecipeData.Category.values():
		var here := _of_category(category)
		_tabs[category].visible = not here.is_empty()   # una categoria ancora vuota non si mostra
		if not here.is_empty() and _category in [-1, category]:
			_add_section(category, here)
	_selected = maxi(0, _shown.find(picked))
	_refresh()


func _add_section(category: int, here: Array[RecipeData]) -> void:
	if _category < 0:   # con una linguetta sola il nome è già lì
		var title := Label.new()
		title.text = RecipeData.CATEGORY_NAMES[category]
		title.theme_type_variation = &"SectionLabel"
		%Sections.add_child(title)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	%Sections.add_child(grid)
	for recipe in here:
		grid.add_child(_tile(recipe))
		_shown.append(recipe)


## Tessera: la casella con l'icona, il nome dentro in basso e il segno in alto a destra, che resta leggibile anche se è sbiadita.
func _tile(recipe: RecipeData) -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = TILE
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slot := ItemSlot.new()
	slot.set_anchors_preset(Control.PRESET_FULL_RECT)
	slot.mouse_filter = Control.MOUSE_FILTER_PASS   # il dito che trascina fa scorrere l'elenco
	slot.pressed.connect(_select.bind(_shown.size()))
	cell.add_child(slot)
	var shade := Panel.new()   # dietro il nome: sopra un'icona piena di dettagli non si leggerebbe
	shade.theme_type_variation = &"NameShade"
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.anchor_top = 0.42
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(shade)
	var label := Label.new()
	label.text = recipe.result.display_name
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_left = 8
	label.offset_right = -6
	label.offset_bottom = -4
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 2
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_constant_override(&"outline_size", 6)
	label.add_theme_color_override(&"font_outline_color", Color(Ink.NIGHT, 0.85))
	label.add_theme_constant_override(&"line_spacing", -4)
	cell.add_child(label)
	var mark := Panel.new()
	mark.theme_type_variation = &"ChosenMark"
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(mark)
	var lock := TextureRect.new()
	lock.texture = LOCK
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.position = Vector2(6, 5)
	lock.size = Vector2(28, 28)
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(lock)
	var badge := Label.new()
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_top = 5
	badge.offset_right = -5
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(badge)
	_tiles.append(slot)
	_names.append(label)
	_badges.append(badge)
	_locks.append(lock)
	_marks.append(mark)
	return cell


func _select(index: int) -> void:
	if _crafting:
		return
	_selected = index
	_amount = 1
	_trail.clear()
	_asked = null
	_look(_shown[index])
	_refresh()


## Passo nuovo della saga che chiede di creare qualcosa: la prima volta ci si trova già davanti alla sua ricetta.
func _open_on_step() -> void:
	var step: ObjectiveData = Saga.current()
	if not step or step.id == _step or not _player.can_process():   # sotto la schermata di caricamento (Hud.warm_up) non vale
		return
	_step = step.id
	var recipe: RecipeData = Saga.recipe_now()
	if recipe and why_closed(recipe) == "":
		open_recipe(recipe)


## Porta alla ricetta, nella linguetta dov'è.
func open_recipe(recipe: RecipeData) -> void:
	if _crafting or not recipe in recipes:
		return
	if _category >= 0 and _category != recipe.category:
		_category = recipe.category
		_build_grid()
	_select(_shown.find(recipe))
	await get_tree().process_frame   # la griglia rifatta si misura al frame dopo
	if is_visible_in_tree():
		%Scroll.ensure_control_visible(_tiles[_selected])


# --- creazione ------------------------------------------------------------

func _on_craft() -> void:
	var recipe := _shown[_selected]
	if why_closed(recipe) != "" or Crafting.check_for(recipe, _player) != Crafting.Check.OK:
		return
	_done = 0
	_left = _amount
	_craft.hide()
	%Amount.hide()
	_progress.show()
	_start_one(recipe)


func _start_one(recipe: RecipeData) -> void:
	_crafting = recipe
	_left -= 1
	_elapsed = 0.0
	_next_beat = 0.0
	_beat = 0
	_progress.value = 0.0
	_show_bar_text()
	set_process(true)


func _show_bar_text() -> void:
	var text := "Creazione…"
	if _left > 0:
		text = "%d di %d · tocca per fermare" % [_done + 1, _done + 1 + _left]
	elif _done > 0 or _amount > 1:
		text = "L'ultimo…"
	%ProgressLabel.text = text


## Un tocco sulla barra: finisce il pezzo in corso e si ferma, il resto degli ingredienti non si tocca.
func _on_bar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _left > 0 \
			and (_done > 0 or _elapsed > STOP_AFTER):
		_left = 0
		_show_bar_text()


func _change_amount(by: int) -> void:
	_amount = clampi(_amount + by, 1, MOST)
	_refresh()


func _process(delta: float) -> void:
	_elapsed += delta
	_progress.value = _elapsed / _time_of(_crafting)
	_next_beat -= delta
	if _next_beat <= 0.0:
		_work_beat()
	if _elapsed >= _time_of(_crafting):
		_finish()


## Con l'oro degli oggetti creati ci vuole la metà.
func _time_of(recipe: RecipeData) -> float:
	return recipe.craft_time * (0.5 if Saga.feats.golden(&"feat_made") else 1.0)


func _work_beat() -> void:
	%WorkSound.play()
	_beat += 1
	if _beat % TAP_EVERY == 0:
		get_tree().create_timer(randf_range(TAP_DELAY.x, TAP_DELAY.y)).timeout.connect(%TapSound.play)
	_next_beat = randf_range(WORK_BEAT.x, WORK_BEAT.y)


func _finish() -> void:
	var recipe := _crafting
	if not Crafting.craft_for(recipe, _player):   # finiti i materiali o lo spazio: ci si ferma, niente va perso
		_stop()
		_after_row()
		return
	_done += 1
	if _left > 0 and Crafting.check_for(recipe, _player) == Crafting.Check.OK:
		_start_one(recipe)
	else:
		_stop()
		_after_row()
	%DoneSound.play()
	if Saga.pinned == recipe:   # fatto: l'obiettivo segnato si toglie da solo
		Saga.pin(null)
	crafted.emit(recipe.result, recipe.result_quantity)
	GameEvents.crafted.emit(recipe.result, recipe.result_quantity)
	Haptics.buzz(40)
	var icon: Control = %BigIcon
	icon.pivot_offset = icon.size / 2
	var tween := create_tween()
	tween.tween_property(icon, ^"scale", Vector2(1.18, 1.18), 0.09).set_ease(Tween.EASE_OUT)
	tween.tween_property(icon, ^"scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Finita la fila: un livello salito o una stazione nuova nel frattempo hanno aspettato qui (_on_progress).
func _after_row() -> void:
	if is_visible_in_tree():
		_build_grid()


func _stop() -> void:
	_crafting = null
	_left = 0
	_amount = 1
	set_process(false)
	_progress.hide()
	_craft.show()


func _on_pin() -> void:
	var recipe := _shown[_selected]
	Saga.pin(null if Saga.pinned == recipe else recipe)


func _show_pin() -> void:
	if is_visible_in_tree() and _selected < _shown.size():
		var on := Saga.pinned == _shown[_selected]
		%Pin.text = "Segnata" if on else "Segna"
		%Pin.icon = ItemSlot.TICK_ON if on else PIN


## Differito: Hud._toggle nasconde e riapre nello stesso frame, conta solo lo stato finale.
func _on_visibility_changed() -> void:
	if visible == _was_visible:
		return
	_was_visible = visible
	(%OpenSound if visible else %CloseSound).play()
	_asked = null
	_trail.clear()
	if visible and not _crafting:
		_build_grid()   # stazioni costruite o smantellate, livelli saliti nel frattempo
		_open_on_step()
	else:
		_refresh()


# --- aggiornamento --------------------------------------------------------

func _refresh() -> void:
	if not _player or not is_visible_in_tree():   # chiuso: si aggiorna all'apertura (ogni cambio arma costava ~1 ms)
		return
	if _shown.is_empty():
		return
	var stored := Supplies.stored(_player)
	for i in _tiles.size():
		_show_tile(i, stored)
	var recipe := _shown[_selected]
	var old := _compared(recipe)
	%Power.text = "Forza %d" % _player.power()
	%BigIcon.texture = recipe.result.icon
	var upgrade := Crafting.base_of(recipe)
	%OldIcon.texture = upgrade.icon if upgrade else null
	%OldIcon.visible = upgrade != null
	%Arrow.visible = upgrade != null
	%RecipeName.text = recipe.result.display_name
	%RecipeDescription.text = recipe.result.description
	ItemFacts.show(%Facts, recipe.result, old, _player.inventory.slots.size())
	%TrailBack.visible = not _trail.is_empty() and not _crafting
	%TrailBack.text = "" if _trail.is_empty() else "Torna a: %s" % _trail[-1].result.display_name
	%Note.text = "\n".join(_notes(recipe, stored))
	%Note.visible = %Note.text != ""
	var closed := why_closed(recipe)
	var check := Crafting.check_for(recipe, _player)
	_craft.disabled = closed != "" or check != Crafting.Check.OK
	_craft.text = closed if closed != "" else ("Migliora" if upgrade and check == Crafting.Check.OK else CRAFT_TEXT[check])
	_show_amount(recipe)
	%Place.visible = recipe.result.is_furniture() and get_tree().has_group(&"base_plot") and Supplies.count(recipe.result, _player) > 0
	%Pin.visible = not %Place.visible   # tutti e due, con − e +, non ci stanno
	for child in %Ingredients.get_children():
		%Ingredients.remove_child(child)
		child.queue_free()
	for item in recipe.ingredients:
		_add_ingredient(recipe, item, int(stored.get(item, 0)))
	_fit_ingredients()
	_show_pin()


## − / + accanto a Crea: solo per quello che si impila, e se se ne può fare più di uno.
func _show_amount(recipe: RecipeData) -> void:
	if _crafting:
		return
	var most := 0 if _craft.disabled or recipe.result.max_stack <= 1 else Crafting.most_for(recipe, _player, MOST)
	_amount = clampi(_amount, 1, maxi(most, 1))
	%Amount.visible = most > 1
	%AmountText.text = "×%d" % (_amount * recipe.result_quantity)
	%Less.disabled = _amount <= 1
	%More.disabled = _amount >= most


func _show_tile(i: int, stored: Dictionary[ItemData, int]) -> void:
	var recipe := _shown[i]
	var closed := why_closed(recipe)
	_tiles[i].show_item(recipe.result, recipe.result_quantity, i == _selected)
	_tiles[i].modulate = Color.WHITE if closed == "" or i == _selected else CLOSED
	_tiles[i].show_better(closed == "" and ItemTooltip.is_better(recipe.result))
	_tiles[i].show_tick(1 if closed == "" and _has_all(recipe, stored) else -1)
	_names[i].add_theme_color_override(&"font_color", Ink.TEXT if i == _selected else (Ink.DIM if closed == "" else Ink.FAINT))
	_locks[i].visible = closed != ""
	_marks[i].visible = i == _selected
	var badge := _badges[i]
	if closed != "":
		badge.text = _short_need(recipe)
		badge.theme_type_variation = &"LockBadge"
	else:
		badge.text = "Nuova"
		badge.theme_type_variation = &"NewBadge"
	badge.visible = closed != "" or _is_new(recipe)


## Quello che manca, in due parole per la tessera: «Liv. 8», «Fucina», «Focolare 3».
func _short_need(recipe: RecipeData) -> String:
	if Progress.level < recipe.level:
		return "Liv. %d" % recipe.level
	if recipe.station != &"" and not _has_station(recipe.station):
		return RecipeData.STATIONS[recipe.station].short
	return Hearth.item_needs(recipe.result)


## Ingredienti tutti sotto mano. Lo spazio nello zaino si guarda solo per la ricetta scelta.
func _has_all(recipe: RecipeData, stored: Dictionary[ItemData, int]) -> bool:
	for item in recipe.ingredients:
		if _player.inventory.get_item_count(item) + int(stored.get(item, 0)) < recipe.ingredients[item] \
				and not (item.kind != ItemData.Kind.RESOURCE and Crafting.uses_worn(recipe, _player)):
			return false
	return true


## Con cosa si confronta il pezzo: quello che la ricetta migliora, o quello che si usa adesso al suo posto.
func _compared(recipe: RecipeData) -> ItemData:
	var base := Crafting.base_of(recipe)
	if base:
		return base
	if recipe.result.can_wear():
		return _player.equipment.get_item(recipe.result.slot)
	return _player.held if recipe.result.can_equip() and _player.held != recipe.result else null


## Ingrediente: casella con l'icona e «posseduti/richiesti» in basso a destra, rosso se non bastano; sotto, quanti stanno nei
## bauli o se è il pezzo che ha addosso. Facendone più di uno, quanti ne servono in tutto. Tenendola premuta si apre la scheda dell'oggetto (ItemSlot), come nello Zaino.
func _add_ingredient(recipe: RecipeData, item: ItemData, in_chests: int) -> void:
	var need: int = recipe.ingredients[item] * (1 if _crafting else _amount)
	var worn := item.kind != ItemData.Kind.RESOURCE and Crafting.uses_worn(recipe, _player)
	var have: int = need if worn else _player.inventory.get_item_count(item) + in_chests
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	%Ingredients.add_child(box)
	var slot := ItemSlot.new()
	slot.pressed.connect(_ask.bind(item))
	box.add_child(slot)
	slot.show_item(item, 1, item == _asked)
	var label := Label.new()
	label.text = "%d/%d" % [have, need]
	label.theme_type_variation = &"NameLabel" if have >= need else &"MissingLabel"
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	label.offset_right = -6
	label.offset_bottom = -2
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.add_theme_constant_override(&"outline_size", 6)
	label.add_theme_color_override(&"font_outline_color", Color(Ink.NIGHT, 0.9))
	slot.add_child(label)
	var where := Label.new()
	where.theme_type_variation = &"DimLabel"
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if worn:
		where.text = "in mano" if item == _player.held else "addosso"
	elif in_chests > 0:
		where.text = "bauli %d" % in_chests
	box.add_child(where)


## Gli ingredienti stanno in una fila sola, larga al massimo quanto la scheda: in tanti si stringono (in sei o sette, sugli schermi
## 16:9, spingevano tutto fuori dallo schermo).
func _fit_ingredients() -> void:
	var boxes: Array = %Ingredients.get_children()
	var gap := 10 if boxes.size() < CROWD else 4
	var side := minf(INGREDIENT, floorf((%Ingredients.size.x - gap * (boxes.size() - 1)) / maxi(boxes.size(), 1)))
	%Ingredients.add_theme_constant_override(&"h_separation", gap)
	for box in boxes:
		box.get_child(0).custom_minimum_size = Vector2(side, side)
		box.get_child(0).get_child(-1).add_theme_font_size_override(&"font_size", 24 if side > 78.0 else 20)


## Ingrediente toccato: si va alla sua ricetta se si fa a mano, altrimenti la riga in basso dice dove si trova.
func _ask(item: ItemData) -> void:
	for recipe in RecipeBook.making(item):
		if recipe in recipes:
			if _crafting:
				return
			var trail := _trail.duplicate()
			trail.append(_shown[_selected])
			_follow(recipe, trail)
			return
	_asked = item
	_refresh()


## Alla ricetta, ricordando da dove si viene.
func _follow(recipe: RecipeData, trail: Array[RecipeData]) -> void:
	open_recipe(recipe)
	_trail = trail
	_refresh()


## «Torna a: …»: un passo indietro.
func _on_trail_back() -> void:
	if not _crafting and not _trail.is_empty():
		var trail := _trail.duplicate()
		_follow(trail.pop_back(), trail)


## Righe sotto gli ingredienti: perché è chiusa, cosa succede al pezzo vecchio, cosa manca e dove si trova.
func _notes(recipe: RecipeData, stored: Dictionary[ItemData, int]) -> PackedStringArray:
	var out := PackedStringArray()
	if _asked:
		return [_asked.display_name + " · " + _source(_asked)]
	if Progress.level < recipe.level:
		out.append("Si apre al livello %d di Fama: adesso sei al %d." % [recipe.level, Progress.level])
	elif recipe.station != &"" and not _has_station(recipe.station):
		out.append("Si crea solo con %s nella base." % RecipeData.STATIONS[recipe.station].name)
	elif why_closed(recipe) != "":
		out.append("Si apre portando il fuoco di casa più in alto: %s." % why_closed(recipe))
	for item in recipe.ingredients:
		var missing: int = recipe.ingredients[item] - _player.inventory.get_item_count(item) - int(stored.get(item, 0))
		if missing > 0 and out.size() < NOTES and not (item.kind != ItemData.Kind.RESOURCE and Crafting.uses_worn(recipe, _player)):
			out.append("%s, ne %s %d · %s" % [item.display_name, "manca" if missing == 1 else "mancano", missing, _source(item)])
	if out.is_empty() and Crafting.uses_worn(recipe, _player):
		out.append("Migliora %s: il pezzo nuovo resta al suo posto." % ("l'arma che hai in mano" if recipe.result.can_equip() else "quello che hai addosso"))
	elif out.is_empty() and Crafting.lands(recipe, _player) == Crafting.Lands.BODY:
		out.append("Lo indossi appena fatto.")
	return out


## Dove si prende un materiale: `ItemData.found`, o chi lo fa.
func _source(item: ItemData) -> String:
	if item.found == "":
		for recipe in RecipeBook.making(item):
			return "Si crea a mano" if recipe.station == &"" else "Si fa con %s" % RecipeData.STATIONS[recipe.station].name
	return item.found
