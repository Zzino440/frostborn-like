extends SceneTree
## Prova headless delle misure della UI (art/style-guide.md → «Interfaccia»): ogni pannello, coi dati di una partita avanzata (35
## caselle, tutte le ricette, tre re caduti), su tre schermi (16:9, 20:9, 4:3). Niente testo sotto 19 px, niente pulsante sotto
## 64 px da toccare (disegnato più basso = `RoomyButton`), niente testo tagliato, niente fuori dallo schermo.
## Un pannello nuovo entra da solo se è uno `ScreenPanel` figlio di `Hud/Root`; se ha bisogno di dati si aggiunge in `_views`.
## Uso: godot --headless --fixed-fps 60 --path . --script tools/godot/test_screens.gd → SCREENS ok

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1024, 768)]
const MIN_TEXT := 19
const MIN_TOUCH := 64.0
const DEBUG := ["Cheat", "DebugOverlay"]     ## solo nelle build di prova

var _fails := 0
var _problems := {}                    ## problema → dove si è visto la prima volta
var _views := 0
var _main: Node
var _hud: Node
var _player: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["  ok  " if ok else "  NO  ", what])


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	root.size = SIZES[0]
	root.get_node(^"SaveGame").enabled = false
	root.get_node(^"Saga").plays_scenes = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null or current_scene.name != "Main":
		await process_frame
	_main = current_scene
	_hud = _main.get_node(^"Hud")
	_player = _main.get_node(^"Player")
	while _main.get_node(^"LoadingScreen").visible:
		await process_frame
	_late_game()
	await _frames(3)
	_check(not root.physics_object_picking, "il motore non cerca corpi sotto il puntatore (docs/optimization.md → «Gioco piantato da un raggio guasto»)")

	await _look(_hud.get_node(^"Root"), "HUD")
	await _bag()
	await _crafting()
	await _stations()
	await _build()
	await _home()
	await _panels()
	await _cheat()
	await _oaths()
	await _world_map()

	for problem: String in _problems:
		print("       %s: %s" % [_problems[problem], problem])
	_check(_problems.is_empty(), "%d schermate a tre misure: testi interi e leggibili, pulsanti da toccare, tutto nello schermo" % _views)
	print("SCREENS ok" if _fails == 0 else "SCREENS: %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Livello 24, tre re caduti, focolare 6, zaino da 35 caselle con pile grandi e addosso l'outfit più alto.
func _late_game() -> void:
	root.get_node(^"Progress")._load({"level": 24, "fame": 1210, "kings": ["enemy_king_hunter", "enemy_king_smith", "enemy_king_frost"],
			"songs": ["galdr_flame", "galdr_stoneskin"], "slots": ["galdr_flame"], "carved": ["rune_fehu", "rune_tiwaz"],
			"gifts": ["gift_hunter_1", "gift_smith_2", "gift_frost_1"], "seals": {"1": 4, "2": 1, "3": 3}, "firsts": ["place:place_dark_wood", "open:place_barrow_frost"]})
	root.get_node(^"Hearth")._load({"level": 6})
	_player.inventory.clear()
	_player.inventory.grow_to(35)
	for path: String in ["weapons/weapon_hammer_smith", "tools/tool_axe_hard", "consumables/con_stew_hunter"]:
		_player.inventory.add_item(load("res://data/items/%s.tres" % path))
	for id: String in ["wood_base", "stone_base", "plank_base", "ingot_iron_base", "leather_base", "silver_barrow", "ore_iron_base", "hide_wolf"]:
		_player.inventory.add_item(load("res://data/items/resources/res_%s.tres" % id), 57)
	_player.hold_item(load("res://data/items/weapons/weapon_sword_steel.tres"))


# --- schermate ---------------------------------------------------------------------------------------------------------------

func _bag() -> void:
	_hud._toggle(_hud._inventory, true)
	await _look(_hud._inventory, "Zaino")
	# Ogni oggetto del gioco nelle righe della descrizione.
	var text: Label = _hud._inventory.get_node(^"%ItemDescription")
	root.size = SIZES[0]
	await _frames(3)
	for path in _files("res://data/items"):
		var item := load(path) as ItemData
		if item == null:
			continue
		text.text = item.description
		if item.can_wear() or item.can_equip():   # dei pezzi qui si leggono i numeri: la descrizione intera sta nella scheda a pressione lunga
			continue
		if text.get_line_count() > 3:
			_problems["descrizione di %d righe su 3: %s" % [text.get_line_count(), item.display_name]] = "Zaino"
	_hud.close_panels()


func _crafting() -> void:
	_hud._open_crafting()
	for tab: int in _hud._crafting._tabs:
		_hud._crafting._on_tab(tab)
		await _look(_hud._crafting, "Crafting %d" % tab)
	_hud.close_panels()


func _stations() -> void:
	var plot: Node = _main.map.get_node(^"BasePlot")
	for id: String in ["build_forge", "build_cauldron", "build_rune_altar"]:
		var piece: BuildPieceData = load("res://data/build/%s.tres" % id)
		var where := Vector3i(-1, 0, 0)
		for i in 144:
			if where.x < 0 and plot.check(piece, Vector3i(i % 12, i / 12, 3)) == "":
				where = Vector3i(i % 12, i / 12, 3)
		_check(where.x >= 0, "un posto nella base per %s" % piece.display_name)
		if where.x < 0:
			continue
		plot.place(piece, where)
		var node: Node3D = plot.node_at(where)
		_player.global_position = node.global_position + Vector3(0.0, 0.1, 1.2)
		await _frames(2)
		_hud._open_loot(node.get_node(^"Loot"))
		if _hud._station.visible:
			await _look(_hud._station, piece.display_name)
			_hud._station._show_recipes()
			await _look(_hud._station, piece.display_name + ", ricette")
		else:
			await _look(_hud._crafting, piece.display_name)
		_hud.close_panels()
		plot.stations.erase(where)
		node.queue_free()
		await _frames(2)


func _build() -> void:
	_player.global_position = _main.map.get_node(^"BasePlot").global_position + Vector3(3.0, 0.2, 4.0)
	_hud._toggle(_hud._build, true)
	for tab in 2:
		_hud._build._on_tab(tab)
		await _look(_hud._build, "Costruzione %d" % tab)
	_hud.close_panels()


## Orto e taglialegna: con e senza capanno, vuoti e pieni.
func _home() -> void:
	var plot: Node = _main.map.get_node(^"BasePlot")
	var bersi: Resource = load("res://data/folk/folk_bersi.tres")
	_player.global_position = plot.global_position + Vector3(3.0, 0.2, 4.0)
	_hud.open_panel(&"FolkPanel").tell(bersi)
	await _look(_hud.get_node(^"%FolkPanel"), "Taglialegna senza capanno")
	_hud.close_panels()
	var placed: Array[Vector3i] = []
	for id: String in ["build_garden", "build_woodcutter", "build_chopping_block"]:
		var piece: BuildPieceData = load("res://data/build/%s.tres" % id)
		var where := Vector3i(-1, 0, 0)
		for i in 144:
			if where.x < 0 and plot.check(piece, Vector3i(i % 12, i / 12, 3)) == "":
				where = Vector3i(i % 12, i / 12, 3)
		_check(where.x >= 0, "un posto nella base per %s" % piece.display_name)
		plot.place(piece, where)
		placed.append(where)
	await _frames(3)
	root.get_node(^"Folk").here.append(&"folk_bersi")
	for full in [false, true]:
		var garden: Node = plot.stations[placed[0]]
		if full:
			for i in 4:
				garden.plants[i] = load("res://data/plants/plant_%s.tres" % ["berry", "fiber"][i % 2])
			garden.since.assign([1.0, 1.0, 1.0, 1.0])
			plot.stations[placed[1]].output.inventory.add_item(load("res://data/items/resources/res_wood_base.tres"), 20)
		_hud._open_loot(garden.get_node(^"Loot"))
		await _look(_hud.get_node(^"%GardenPanel"), "Orto %s" % ("pieno" if full else "vuoto"))
		_hud._open_loot(plot.stations[placed[1]].get_node(^"Loot"))
		await _look(_hud.get_node(^"%FolkPanel"), "Taglialegna, catasta %s" % ("piena" if full else "vuota"))
		_hud.close_panels()
	root.get_node(^"Folk").here.erase(&"folk_bersi")
	for where in placed:
		var node: Node = plot.stations[where]
		plot.stations.erase(where)
		node.queue_free()
	await _frames(2)


## Gli altri a tutto schermo, con ogni linguetta che hanno.
## I giuramenti all'ultimo gradino: tutte le terre aperte, tre scelti; e la finestra di chi ha giurato la vede `_world_map`.
func _oaths() -> void:
	var hearth: Node = root.get_node(^"Hearth")
	hearth.level = 7
	for ring in 4:
		root.get_node(^"Progress").firsts["ring:%d" % ring] = true
	var panel: Control = _hud.open_panel(&"HearthPanel")
	panel._show_tab(&"oaths")
	for i in 3:
		panel.get_node(^"%Body").get_child(0)._toggle(hearth.oaths.all()[i + 3])
	await _look(panel, "Giuramenti")
	_check(panel._promise.size() == 3, "ridisegnato il pannello, le scelte restano")
	hearth.oaths.swear(panel._promise)
	panel.refresh()
	await _look(panel, "Giuramenti, già giurato")
	_hud.close_panels()


func _cheat() -> void:
	_hud._toggle(_hud._cheat, true)
	for i in _hud._cheat._sections.size():
		_hud._cheat._show_section(i)
		await _look(_hud._cheat, "Cheat, " + _hud._cheat._sections[i][0])
	_hud.close_panels()


func _panels() -> void:
	for panel: Control in _hud._screens:
		if panel in [_hud._inventory, _hud._crafting, _hud._station, _hud._loot]:
			continue
		var gifts: Array = root.get_node(^"Progress").gifts
		var taken := gifts.duplicate()
		if panel.name == &"GiftPanel":
			gifts.clear()                          # un re caduto con la forza ancora da scegliere
		_hud._toggle(panel, true)
		if panel.name == &"DeathPanel":
			panel.tell(load("res://data/places/place_iron_peaks.tres"),
					_player.inventory.slots.filter(func(s: Inventory.Slot) -> bool: return not s.is_empty()).map(func(s: Inventory.Slot) -> Array: return s.to_save()), 40)
		var tabs := panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
			return b.is_visible_in_tree() and b.get_parent().name == &"Header")      # le linguette stanno nella testata
		await _look(panel, panel.name)
		for tab: Button in tabs:
			tab.pressed.emit()
			await _look(panel, "%s, %s" % [panel.name, tab.text])
		if panel.name == &"HeroPanel":             # le parole che tornano coi re, e le loro schede coi testi più lunghi
			var kings: Array = root.get_node(^"Progress").kings
			var seals: Dictionary = root.get_node(^"Progress").seals
			var fallen := kings.duplicate()
			var had := seals.duplicate()
			kings.clear()
			panel.get_node(^"%SongsButton").pressed.emit()
			await _look(panel, "HeroPanel, Urli prima dei re")
			kings.assign(fallen.slice(0, 2))
			gifts.assign(taken.slice(0, 1))
			seals.clear()
			var firsts: Dictionary = root.get_node(^"Progress").firsts
			firsts.erase("open:place_barrow_frost")     # la porta che chiede un sigillo da ognuna delle due terre
			panel.get_node(^"%GiftsButton").pressed.emit()
			await _look(panel, "HeroPanel, una forza da scegliere e i sigilli da trovare")
			firsts["open:place_barrow_frost"] = true
			kings.assign(fallen)
			panel.get_node(^"%GiftsButton").pressed.emit()
			await _look(panel, "HeroPanel, due forze da scegliere")
			gifts.assign(taken)
			root.get_node(^"Hearth").level = 5          # e quella che vuole anche il focolare
			panel.get_node(^"%GiftsButton").pressed.emit()
			await _look(panel, "HeroPanel, l'ultima porta")
			root.get_node(^"Hearth").level = 6
			seals.merge(had)
		_hud.close_panels()
		gifts.assign(taken)


func _world_map() -> void:
	_main._show_world_map(false)
	await _frames(8)
	var map: Node = _main._world_map
	var ui: Node = map.get_node(^"UI")
	await _look(ui, "Mappa del mondo")
	for spot: Node3D in map.get_node(^"Places").get_children():
		if spot != map._here:
			map._select(spot)
			await create_timer(0.6).timeout
			await _look(ui, "Mappa, " + spot.place.title, [SIZES[0], SIZES[2]])
	map._deselect()
	for spot: Node3D in map.get_node(^"Places").get_children():
		map._here = spot
		map._open_modal()
		await _look(map.get_node(^"%Modal"), "Finestra del viaggio, " + spot.place.title)
		map.get_node(^"%Modal").hide()
	# Un re già caduto, coi bracieri accesi: la finestra più alta
	var progress: Node = root.get_node(^"Progress")
	var fallen: Array = progress.kings.duplicate()
	progress.kings.assign(progress.KINGS)
	progress.seals[3] = 9
	for spot: Node3D in map.get_node(^"Places").get_children():
		if spot.place.king != &"":
			map._here = spot
			map._open_modal()
			for i in 3:
				map.get_node(^"%BarrowCard").get_node(^"%Braziers").get_child(i).button_pressed = true
			await _look(map.get_node(^"%Modal"), "Finestra del viaggio, %s coi bracieri" % spot.place.title)
			map.get_node(^"%Modal").hide()
	progress.kings.assign(fallen)
	# Le ultime due porte quando dicono tutto quello che manca
	root.get_node(^"Hearth").level = 5
	progress.seals.clear()
	progress.firsts.erase("open:place_barrow_frost")
	for spot: Node3D in map.get_node(^"Places").get_children():
		if spot.place.id in [&"place_barrow_frost", &"place_barrow_nameless"]:
			_check(not map.get_node(^"%BarrowCard").ready_to_open(spot.place), "%s: porta chiusa" % spot.place.title)
			map._here = spot
			map._open_modal()
			await _look(map.get_node(^"%Modal"), "Finestra del viaggio, %s chiuso" % spot.place.title)
			map.get_node(^"%Modal").hide()
			map._here = map.get_node(^"Places").get_child(0)
			map._select(spot)
			await create_timer(0.6).timeout
			await _look(ui, "Mappa, %s chiuso" % spot.place.title, [SIZES[0], SIZES[2]])


# --- controllo ---------------------------------------------------------------------------------------------------------------

func _look(top: Node, where: String, sizes := SIZES) -> void:
	_views += 1
	for size: Vector2i in sizes:
		root.size = size
		await _frames(3)
		_lint(top, "%s a %d×%d" % [where, size.x, size.y])


func _lint(top: Node, where: String) -> void:
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	for c: Control in top.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.modulate.a < 0.05 or String(c.name) in DEBUG or String(c.get_parent().name) in DEBUG:
			continue
		var rect := c.get_global_rect()
		var clipped := _clipped(c)
		if (c is Label or c is Button) and c.text.strip_edges() != "":
			var text: String = c.text.left(40).replace("\n", " / ")
			var font_size := c.get_theme_font_size(&"font_size")
			if font_size < MIN_TEXT:
				_note(where, "testo a %d px «%s» (%s)" % [font_size, text, c.name])
			if not clipped and not screen.encloses(rect):
				_note(where, "fuori dallo schermo «%s» (%s)" % [text, c.name])
			var one_line: bool = c.name == &"ItemDescription" and c.max_lines_visible == 1   # un pezzo: i puntini sono voluti
			if c is Label and not one_line and _cut(c, font_size):
				_note(where, "testo tagliato «%s» (%s)" % [text, c.name])
			if c is Button and c.get_minimum_size().x > rect.size.x + 1.0:
				_note(where, "pulsante stretto «%s» (%s)" % [text, c.name])
		if c is BaseButton and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			if not c is RoomyButton and minf(rect.size.x, rect.size.y) < MIN_TOUCH - 0.5:
				_note(where, "da toccare %d×%d «%s» (%s)" % [rect.size.x, rect.size.y, c.get(&"text"), c.name])
			if not clipped and not screen.encloses(rect):
				_note(where, "pulsante fuori dallo schermo (%s)" % c.name)


## Il testo non ci sta: a capo oltre le righe visibili, o più largo della sua riga.
func _cut(label: Label, font_size: int) -> bool:
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return label.get_line_count() > label.get_visible_line_count()
	var shown := label.text.to_upper() if label.uppercase else label.text
	var width := label.get_theme_font(&"font").get_multiline_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return width > label.size.x + 1.5


## Dentro qualcosa che scorre: può stare oltre il bordo.
func _clipped(c: Control) -> bool:
	var up := c.get_parent()
	while up and up != root:
		if up is ScrollContainer or (up is Control and up.clip_contents):
			return true
		up = up.get_parent()
	return false


func _note(where: String, problem: String) -> void:
	if not _problems.has(problem):
		_problems[problem] = where


func _files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".tres"):
			out.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(sub)))
	return out
