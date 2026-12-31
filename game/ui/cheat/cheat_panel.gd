extends ScreenPanel
## Menu cheat, solo nelle build di debug (docs/ui.md → «Menu cheat»): F1 o il pulsante in alto dell'HUD.
## Sezioni a sinistra (`_sections`), la pagina scelta a destra, in alto la riga che dice com'è andata l'ultima azione.
## Un cheat nuovo è una riga `_action(griglia, "Titolo", func() -> String)`: rende cosa è successo, o perché non si può.
## Non sta nel gruppo `screen_panel`: sotto la pagina Grafica il mondo 3D continua (`shows_world`), se no i suoi tempi non
## direbbero niente; sotto le altre si ferma come in ogni pannello.

signal section_shown

const ITEMS_DIR := "res://data/items/"
const ATMOSPHERES := [["overcast", "Coperto"], ["sunset", "Tramonto"], ["night", "Notte"], ["rain", "Pioggia"], ["storm", "Temporale"], ["snowfall", "Nevicata"], ["blizzard", "Bufera"]]
const SNOW := [[0.0, "Senza neve"], [0.35, "Poca neve"], [0.7, "Tanta neve"]]
## Effetti spegnibili: chiave di Ambience.debug_off.
const EFFECTS := [["shadows", "Ombre del sole"], ["clouds", "Ombre di nuvole"], ["tonemap", "Resa colore"], ["adjust", "Regolazioni colore"], ["fog", "Nebbia"]]
const CATEGORIES := [["Risorse", ["resources"]], ["Attrezzi e zaini", ["tools", "bags"]], ["Armi", ["weapons"]], ["Vestiti", ["wear"]], ["Cibo e cure", ["consumables"]], ["Arredi", ["build"]]]
const PILE := 0                         ## quantità «una pila»
const TOUCH := 64
const TILE := 96
const CLOSE_STRIP := 104.0             ## la fascia della X, a destra
const NARROW := 0.55                    ## quota dello schermo in Grafica: accanto si vede il mondo mentre cambia
const WOLF_SCENE := preload("res://game/world/enemies/wolf.tscn")
## «Corredo di prova»: attrezzi e armi per provare senza rifare la partita da capo.
const KIT: Dictionary[ItemData, int] = {
	preload("res://data/items/tools/tool_pickaxe_iron.tres"): 1,
	preload("res://data/items/tools/tool_axe_iron.tres"): 1,
	preload("res://data/items/weapons/weapon_spear_base.tres"): 1,
	preload("res://data/items/weapons/weapon_sword_steel.tres"): 1,
	preload("res://data/items/weapons/weapon_seax_iron.tres"): 1,
	preload("res://data/items/weapons/weapon_sword_raven.tres"): 1,
	preload("res://data/items/weapons/weapon_axe_war.tres"): 1,
	preload("res://data/items/weapons/weapon_hammer_smith.tres"): 1,
	preload("res://data/items/weapons/weapon_bow_base.tres"): 1,
	preload("res://data/items/weapons/weapon_bow_horn.tres"): 1,
	preload("res://data/items/weapons/weapon_bow_raven.tres"): 1,
	preload("res://data/items/weapons/weapon_staff_base.tres"): 1,
	preload("res://data/items/weapons/weapon_staff_seer.tres"): 1,
	preload("res://data/items/weapons/weapon_staff_stag.tres"): 1,
	preload("res://data/items/weapons/weapon_staff_cinder.tres"): 1,
	preload("res://data/items/resources/res_wood_base.tres"): 20,
	preload("res://data/items/resources/res_stone_base.tres"): 20,
}

@onready var _sections: Array = [["Oggetti", _items_page], ["Progressi", _progress_page], ["Mondo", _world_page], ["Grafica", _graphics_page], ["Partita", _game_page]]

var shows_world := false                ## la pagina aperta è la Grafica: l'HUD lascia acceso il 3D
var _section := 0
var _category := 0
var _quantity := 1
var _asked: Callable                    ## quello che si fa se la domanda ha un sì
var _times: Label
var _swallow_tap := false               ## scheda dell'oggetto appena aperta: il rilascio non dà l'oggetto


func _ready() -> void:
	super()
	if not OS.is_debug_build():
		return
	%Ask.confirmed.connect(func() -> void: _tell(_asked.call()))
	for i in _sections.size():
		var tab := _button(_sections[i][0], &"IconButton")
		tab.pressed.connect(_show_section.bind(i))
		%Rail.add_child(tab)


## All'apertura: la pagina dell'ultima volta, rifatta (gli interruttori della Grafica sono quelli della mappa di adesso).
func _refresh() -> void:
	_show_section(_section)


func _show_section(index: int) -> void:
	_section = index
	_times = null
	_tell("")
	for i in %Rail.get_child_count():
		%Rail.get_child(i).theme_type_variation = &"SlotSelected" if i == index else &"IconButton"
	for child in %Page.get_children():
		%Page.remove_child(child)
		child.queue_free()
	shows_world = _sections[index][1] == _graphics_page
	%Panel.anchor_right = NARROW if shows_world else 1.0
	%Panel.offset_right = 0.0 if shows_world else -CLOSE_STRIP
	%Dim.anchor_right = NARROW if shows_world else 1.0   # il resto del mondo si vede; i tocchi li ferma il pannello
	_sections[index][1].call()
	section_shown.emit()


func _process(_delta: float) -> void:
	if _times and is_visible_in_tree() and Engine.get_process_frames() % 30 == 0:
		_times.text = "Fotogramma %.1f ms (%d FPS) · GPU %.1f ms · risoluzione 3D %d%%" % [
			1000.0 / maxf(Engine.get_frames_per_second(), 1.0), Engine.get_frames_per_second(),
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
			roundi(get_tree().root.scaling_3d_scale * 100.0)]


# --- Oggetti -----------------------------------------------------------------------------------------------------------------

func _items_page() -> void:
	var tabs := _row(%Page)
	for i in CATEGORIES.size():
		var tab := _button(CATEGORIES[i][0], &"SlotSelected" if i == _category else &"IconButton")
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func() -> void:
			_category = i
			_show_section(_section))
		tabs.add_child(tab)
	var amounts := _row(%Page)
	var one := ButtonGroup.new()
	for amount: Array in [["1", 1], ["10", 10], ["Pila", PILE]]:
		var button := _choice(amounts, amount[0], amount[1] == _quantity, func() -> void: _quantity = amount[1])
		button.button_group = one
		button.custom_minimum_size.x = 84
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amounts.add_child(gap)
	_action(amounts, "Corredo di prova", func() -> String: return _give_all(KIT, "Corredo di prova"))
	_action(amounts, "+50 di ogni risorsa", func() -> String:
		var all: Dictionary[ItemData, int] = {}
		for item in _items(ITEMS_DIR + "resources/"):
			all[item] = 50
		return _give_all(all, "+50 di ogni risorsa"))
	var grid := HFlowContainer.new()
	_spaced(grid)
	_scroll(grid)
	var items: Array[ItemData] = []
	for dir: String in CATEGORIES[_category][1]:
		items.append_array(_items(ITEMS_DIR + dir + "/"))
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool: return _order(a) < _order(b))
	for item in items:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(TILE, TILE)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS   # il dito che trascina fa scorrere l'elenco
		slot.long_pressed.connect(func() -> void: _swallow_tap = true)
		slot.button_down.connect(func() -> void: _swallow_tap = false)
		slot.pressed.connect(func() -> void:
			if not _swallow_tap:
				_tell(_give(item)))
		grid.add_child(slot)
		slot.show_item(item, 1, false)


## Vestiti: un outfit dopo l'altro, per tipo e grado. Il resto: per grado e nome.
func _order(item: ItemData) -> Array:
	return [item.armor, item.rarity, item.id.get_slice("_", 2) if item.can_wear() else "", item.display_name]


func _give(item: ItemData) -> String:
	var count := item.max_stack if _quantity == PILE else mini(_quantity, item.max_stack)
	var left: int = _player.inventory.add_item(item, count)
	if left == count:
		return "Zaino pieno: %s non ci sta" % item.display_name
	return "+%d %s" % [count - left, item.display_name] + (" · zaino pieno, %d fuori" % left if left > 0 else "")


func _give_all(items: Dictionary[ItemData, int], what: String) -> String:
	var out := 0
	for item in items:
		if _player.inventory.add_item(item, items[item]) > 0:
			out += 1
	return what + (": tutto nello zaino" if out == 0 else ": zaino pieno, %d oggetti su %d non ci stanno" % [out, items.size()])


# --- Progressi ---------------------------------------------------------------------------------------------------------------

func _progress_page() -> void:
	var grid := _grid()
	for levels: int in [1, 5]:
		_action(grid, "+1 livello" if levels == 1 else "+%d livelli" % levels, func() -> String:
			for i in levels:
				Progress.add(Progress.cost() - Progress.fame, "", true)
			return "Livello %d" % Progress.level)
	_action(grid, "+1 sigillo da ogni terra", func() -> String:
		var lands := 0
		for land in Catalog.places():
			if land.difficulty != PlaceData.Difficulty.NONE and land.kind != PlaceData.Kind.BARROW:
				Progress.add_seal(land.difficulty, land.id)
				lands += 1
		return "+1 sigillo da %d terre" % lands)
	_action(grid, "Abbatti il prossimo re", func() -> String:
		for king: StringName in Progress.KINGS:
			if not Progress.has_beaten(king):
				Progress.beat_king(king)
				return "Caduto: %s" % Saga.king_name(king)
		return "I re sono già caduti tutti")
	_action(grid, "Focolare su di un gradino", func() -> String:
		if Hearth.next() == null:
			return "Il focolare è già all'ultimo gradino"
		if not Hearth.can_raise():
			return "Prima deve cadere %s" % Saga.king_name(Hearth.next().king)
		Hearth.raise()
		return "Focolare al gradino %d" % Hearth.level)
	_action(grid, "+1 tacca in questa terra", func() -> String:
		var place := _place()
		if not Notches.has_notches(place):
			return "Qui non ci sono tacche: vai in una terra"
		var before := Saga.notches.count(place)
		Saga.notches.give()
		var now := Saga.notches.count(place)
		return "%s: %d tacche" % [place.title, now] if now > before else "%s ha già tutte le tacche" % place.title)


# --- Mondo -------------------------------------------------------------------------------------------------------------------

## Quello che si guarda succedere chiude il pannello; se non si può, resta aperto e lo dice.
func _world_page() -> void:
	var grid := _grid()
	_action(grid, "Un lupo davanti a te", func() -> String:
		var wolf: Node3D = WOLF_SCENE.instantiate()
		_map().add_child(wolf)   # fuori da Enemies: non entra nel salvataggio
		var ahead: Vector3 = -_player.visual.global_basis.z
		wolf.global_position = _player.global_position + ahead * 8.0
		wolf.look_at(_player.global_position, Vector3.UP, true)   # il lupo guarda +Z
		hide()
		return "")
	_action(grid, "Il branco arriva fra 20 secondi", func() -> String:
		var hunt := _map().get_node_or_null(^"Hunt") as Hunt
		if not hunt:
			return "Qui il branco non arriva: vai in una terra"
		hunt.hurry(20.0)
		hide()
		return "")
	for foe: bool in [false, true]:
		_action(grid, "Un viandante ostile" if foe else "Un viandante in pace", func() -> String:
			var props := _map().get_node_or_null(^"Props") as ZoneProps
			if not props or not props.place:
				return "Qui i viandanti non passano: vai in una terra"
			Seasons.wanderers.add(props, props.place, foe, _player.global_position - _player.visual.global_basis.z * 9.0)
			hide()
			return "")
	_action(grid, "Un presagio su ogni terra aperta", func() -> String:
		var omens := Seasons.omens.all().duplicate()
		var fallen := 0
		omens.shuffle()
		for place in Catalog.places():
			for omen: OmenData in omens:
				if Notches.has_notches(place) and Progress.is_open(place) and Seasons.omens.can_fall(omen, place):
					Seasons.omens.fall(omen, place)
					omens.erase(omen)
					fallen += 1
					break
		return "Presagi caduti: %d, si vedono sulla mappa del mondo" % fallen)
	_action(grid, "Rigenera alberi, rocce e lupi", func() -> String:
		_player.target = null
		_player.target_changed.emit(null)
		_map().reset_resources()
		return "Alberi, rocce, raccoglibili e lupi come all'inizio")
	_action(grid, "Torna alla base", func() -> String:
		hide()
		get_tree().current_scene.go_home()
		return "")


# --- Grafica -----------------------------------------------------------------------------------------------------------------

func _graphics_page() -> void:
	_times = Label.new()
	_times.text = "Misuro…"
	_times.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Page.add_child(_times)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var box := VBoxContainer.new()
	_spaced(box)
	_scroll(box)
	_heading(box, "Tempo e neve")
	var skies := HFlowContainer.new()
	_spaced(skies)
	box.add_child(skies)
	for sky: Array in ATMOSPHERES:   # sfuma in 4 s, come il ciclo del giorno e il tempo
		_action(skies, sky[1], func() -> String:
			_ambience().set_atmosphere(load("res://data/world/light/%s.tres" % sky[0]), 4.0)
			return "%s: sfuma in 4 secondi" % sky[1])
	for snow: Array in SNOW:
		_action(skies, snow[1], func() -> String:
			Seasons.show_snow(snow[0])
			return snow[1])
	_heading(box, "Effetti (tornano al cambio di mappa)")
	var effects := HFlowContainer.new()
	_spaced(effects)
	box.add_child(effects)
	for effect: Array in EFFECTS:
		var check := _choice(effects, "", not _ambience().debug_off.get(effect[0], false), Callable())
		check.custom_minimum_size.x = 226
		var say := func(on: bool) -> void: check.text = "%s: %s" % [effect[1], "sì" if on else "no"]
		say.call(check.button_pressed)
		check.toggled.connect(func(on: bool) -> void:
			say.call(on)
			_ambience().debug_off[effect[0]] = not on
			_ambience().apply(_ambience().preset))


# --- Partita -----------------------------------------------------------------------------------------------------------------

func _game_page() -> void:
	var grid := _grid()
	_danger(grid, "Azzera le costruzioni", "Azzerare le costruzioni?", "Torna la casetta iniziale. Quello che hai costruito si perde, senza rimborso.", func() -> String:
		var plot := _map().get_node_or_null(^"BasePlot") as BasePlot
		if not plot:
			return "Si può solo nella base"
		plot.reset_pieces()
		return "Costruzioni azzerate: è tornata la casetta iniziale")
	_danger(grid, "Nuova partita", "Cancellare tutto e ripartire?", "Zaino, base, progressi e mappe tornano da zero. Resta una copia del salvataggio di adesso.", func() -> String:
		SaveGame.new_game()
		return "")


# --- pezzi -------------------------------------------------------------------------------------------------------------------

func _tell(text: String) -> void:
	%Result.text = text


func _map() -> GameMap:
	return get_tree().get_first_node_in_group(&"game_map") as GameMap


func _place() -> PlaceData:
	return get_tree().current_scene.place


func _ambience() -> Node:
	return get_tree().get_first_node_in_group(&"ambience")


func _button(text: String, look := &"SecondaryButton") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = look
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = TOUCH
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # il dito che trascina fa scorrere la pagina
	return b


## Pulsante che fa una cosa e scrive in alto com'è andata.
func _action(into: Container, text: String, act: Callable) -> Button:
	var b := _button(text)
	b.pressed.connect(func() -> void: _tell(act.call()))
	into.add_child(b)
	return b


## Come `_action`, ma prima chiede. Chiuso il pannello la domanda sparisce (AskDialog).
func _danger(into: Container, text: String, title: String, what: String, act: Callable) -> void:
	var b := _button(text, &"DangerButton")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		_asked = act
		%Ask.ask(title, what, text))
	into.add_child(b)


func _choice(into: Container, text: String, on: bool, act: Callable) -> Button:
	var b := _button(text, &"ChoiceButton")
	b.toggle_mode = true
	b.button_pressed = on
	if act.is_valid():
		b.pressed.connect(act)
	into.add_child(b)
	return b


func _row(into: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	into.add_child(row)
	return row


func _heading(into: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"NameLabel"
	into.add_child(label)


## Due colonne di pulsanti larghi uguali, dentro una pagina che scorre.
func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	_spaced(grid)
	_scroll(grid)
	grid.child_entered_tree.connect(func(b: Node) -> void: (b as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL)
	return grid


func _spaced(box: Container) -> void:
	for gap: StringName in [&"separation", &"h_separation", &"v_separation"]:
		box.add_theme_constant_override(gap, 10)


func _scroll(inside: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inside)
	%Page.add_child(scroll)


## Tutti gli ItemData di `dir`. ResourceLoader.list_directory vede anche i file rimappati nell'export (sul telefono
## DirAccess darebbe i .remap).
static func _items(dir: String) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for entry in ResourceLoader.list_directory(dir):
		var item := load(dir + entry) as ItemData if entry.ends_with(".tres") else null
		if item:
			out.append(item)
	return out
