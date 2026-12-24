extends SceneTree
## Prova headless di ricompense e ritorno a casa (docs/ui.md → «Notifica di creazione», «Scheda del ritorno», «Segno sulle
## stazioni»): un «Prendi tutto» si vede intero, un pezzo raro non lo caccia nessuno, l'annuncio del livello ha le sue caselle,
## il viaggio si somma e si racconta con quello che manca al pezzo più vicino, la stazione che finisce lo dice una volta.
##   timeout 170 godot --headless --fixed-fps 60 --path . --script tools/godot/test_rewards.gd      → REWARDS ok

const ITEMS := "res://data/items/"

var _bad := 0
var _main: Node
var _hud: Node
var _player: CharacterBody3D
var _toasts: Node
var _card: Control
var _progress: Node
var _events: Script
var _told := 0                         ## stazioni che hanno detto di aver finito


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_rewards/character.json"
	save_game.enabled = false
	root.get_node("Saga").plays_scenes = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_player.shield(INF)
	_toasts = _hud.get_node("%ItemToasts")
	_card = _hud.get_node("%Homecoming")
	_progress = root.get_node("Progress")
	_events = load("res://game/systems/events/game_events.gd")
	root.get_node("Folk")._load({})
	await _notices()
	await _level()
	await _station()
	await _trip()
	print("REWARDS ok" if _bad == 0 else "REWARDS %d errori" % _bad)
	quit(1 if _bad else 0)


func _notices() -> void:
	var haul := {_item("resources/res_wood_base"): 3, _item("resources/res_bone_base"): 2, _item("resources/res_rune_shard"): 1,
			_item("weapons/weapon_sword_warden"): 1, _item("resources/res_hide_wolf"): 2, _item("resources/res_silver_barrow"): 4}
	await _take(haul)
	_check(_toasts.get_child_count() <= 3, "mai più di tre avvisi (%d)" % _toasts.get_child_count())
	var seen := _seen()
	_check(haul.keys().all(func(item: ItemData) -> bool: return seen.get(item) == haul[item]), "sei tipi insieme si vedono tutti, con la quantità: %s" % [_names(seen)])
	var sword := _toast(_item("weapons/weapon_sword_warden"))
	_check(sword != null and sword.prize, "la spada rara ha il suo avviso")
	for id: String in ["wood_base", "stone_base", "bone_base", "fiber_base", "hide_wolf"]:
		_player.gathered.emit(_item("resources/res_" + id), 1)
		await process_frame
		await process_frame
	_check(_toast(_item("weapons/weapon_sword_warden")) == sword, "dopo cinque avvisi la spada c'è ancora")
	_check(_toasts.get_child_count() == 3 and _toast(_item("resources/res_hide_wolf")) != null, "e l'ultimo arrivato pure")
	_player.gathered.emit(_item("resources/res_hide_wolf"), 2)
	await process_frame
	await process_frame
	_check(_toast(_item("resources/res_hide_wolf")).quantity == 3, "la raccolta di un oggetto solo si somma sul posto")
	await _wait(4.5)
	_check(_toasts.get_child_count() == 0, "poi se ne vanno tutti")
	# Due pezzi rari a schermo e un mucchio di roba: la fila non la caccia nessuno
	await _take({_item("weapons/weapon_sword_warden"): 1, _item("weapons/weapon_spear_warden"): 1})
	var pile := {_item("resources/res_wood_base"): 1, _item("resources/res_bone_base"): 2, _item("resources/res_rune_shard"): 3, _item("resources/res_silver_barrow"): 4}
	await _take(pile)
	seen = _seen()
	_check(_toasts.get_child_count() == 3 and seen.size() == 6 and pile.keys().all(func(item: ItemData) -> bool: return seen.get(item) == pile[item]),
			"con due pezzi rari a schermo si vede anche tutto il mucchio dopo: %s" % [_names(seen)])
	await _wait(5.0)
	# La propria spada ripresa da un baule di casa: un avviso come gli altri, nessuna festa
	await _take({_item("weapons/weapon_sword_warden"): 1}, true)
	_check(not _toast(_item("weapons/weapon_sword_warden")).prize, "la spada ripresa dal baule non è una festa")
	await _wait(3.0)
	var many := {}
	for id: String in ["wood_base", "stone_base", "bone_base", "fiber_base", "hide_wolf", "berry_base", "resin_base", "rope_base"]:
		many[_item("resources/res_" + id)] = 1
	await _take(many)
	var row := _toasts.get_child(0) as ItemToasts.Toast
	_check(_toasts.get_child_count() == 1 or _toasts.get_child_count() <= 3, "otto comuni in pochi avvisi")
	_check(_seen().size() + row.quantity == 8, "sei caselle e «+N» (%d + %d)" % [_seen().size(), row.quantity])
	await _wait(4.0)


func _level() -> void:
	var told: Array = []
	var listen := func(title: String, text: String, icons: Array) -> void: told.append([title, text, icons])
	_events.announced_with.connect(listen)
	_progress._load({"level": 4})
	_progress.add(_progress.cost())
	var icons: Array = told[0][2] if told else []
	var opened: Array = RecipeBook.opened_at(5).map(func(r: RecipeData) -> ItemData: return r.result)
	_check(told.size() == 1 and opened.all(func(item: ItemData) -> bool: return item in icons), "livello 5: le caselle delle ricette nuove (%d)" % icons.size())
	_check(not icons.is_empty() and icons[-1] is Texture2D, "e in fondo la runa da incidere")
	_check(told and opened[0].display_name in told[0][1], "il testo dice i nomi: %s" % [told[0][1] if told else ""])
	var announcer: Node = _hud.get_node("%Announcer")
	await _wait(1.0)
	_check(announcer.get_node("%Icons").get_child_count() == icons.size(), "a schermo le stesse caselle")
	told.clear()
	_progress._load({"level": 1})
	_progress.add(100 + 200 + 300 + 400 + 500)
	_check(told.size() == 1 and told[0][2].size() == 5 and "altre" in told[0][1], "cinque livelli insieme: cinque caselle e «altre N» (%s)" % [told[0][1] if told else ""])
	_events.announced_with.disconnect(listen)
	while announcer.is_busy():
		await process_frame


func _station() -> void:
	root.get_node("Hearth").level = 3
	var plot: Node = _main.map.get_node("BasePlot")
	var piece: Resource = load("res://data/build/build_workbench.tres")
	var spot: Variant = null
	for x in plot.cells:
		for z in plot.cells:
			if spot == null and plot.check(piece, Vector3i(x, z, plot.SPOT_STATION)) == "":
				spot = Vector3i(x, z, plot.SPOT_STATION)
	plot.place(piece, spot)
	var bench: CraftingStation = plot.node_at(spot)
	await process_frame
	await process_frame
	var mark: Node3D = bench.get_node("Sign")
	_check(not mark.visible, "niente di pronto, niente segno")
	_events.station_ready.connect(_on_ready_told)
	var plank: ItemData = _item("resources/res_plank_base")
	_work(bench, 3)
	await process_frame
	_check(mark.visible and mark.get_node("Count").text == "×%d" % bench.ready_slot().quantity, "assi pronte: il segno c'è (%s)" % mark.get_node("Count").text)
	_check(_told == 1 and _toast(plank) != null and _toast(plank).quantity == bench.ready_slot().quantity, "tre assi finite insieme: un avviso solo")
	await _wait(3.0)
	_work(bench, 1)
	await process_frame
	_check(_toast(plank) == null, "finisce di nuovo dopo tre secondi: non lo ridice")
	_check(mark.get_node("Count").text == "×%d" % bench.ready_slot().quantity, "ma il segno conta anche quella")
	bench.output.take_all(_player)
	await process_frame
	_check(not mark.visible, "ritirate: il segno sparisce")
	_hud._ready_told.clear()
	await _wait(3.0)
	_hud._toggle(_hud._station, true)
	_hud._station.open(bench)
	_work(bench, 1)
	await process_frame
	_check(_toast(plank) == null, "davanti al suo pannello niente avviso")
	_hud.close_panels()
	# Lavoro finito a base scarica: contato al caricamento, senza avvisi
	var state := bench.to_save()
	bench.output.take_all(_player)
	_told = 0
	var other: CraftingStation = piece.scene.instantiate()
	_main.map.add_child(other)
	state["started_at"] = CraftingStation.now() - 1.0
	other.load_saved(state)
	await _wait(0.5)
	_check(other.get_node("Sign").visible and _told == 0, "pronto da prima: segno sì, avviso no")
	other.queue_free()
	_hud._ready_told.clear()
	_work(bench, 2)                       # resta pronto per la scheda del ritorno
	await _wait(3.0)


func _trip() -> void:
	var base: Resource = load("res://data/places/place_base.tres")
	var pines: Resource = load("res://data/places/place_pine_forest.tres")
	var stones: Resource = load("res://data/places/place_stone_field.tres")
	var wood := _item("resources/res_wood_base")
	var sword := _item("weapons/weapon_sword_warden")
	_card._opened = true
	_events.place_entered.emit(base)
	await _wait(1.5)
	_check(not _card.visible, "nessun viaggio, nessuna scheda")
	_events.gathered.emit(wood, 50)
	_events.place_entered.emit(pines)
	_events.gathered.emit(wood, 7)
	_events.enemy_killed.emit(load("res://data/enemies/enemy_wolf.tres"), null)
	_events.place_entered.emit(stones)
	_events.gathered.emit(wood, 5)
	_events.looted.emit(sword, 1)
	_events.looted.emit(_item("resources/res_bone_base"), 30)
	_events.enemy_killed.emit(load("res://data/enemies/enemy_wolf.tres"), null)
	_progress.seals[1] = 1
	_progress.seals_changed.emit()
	_check(_card.finds[wood] == 12 and _card.kills == 2 and _card.seals == 1 and _card.fame > 0, "due terre di fila si sommano, la legna di casa no (%d legna, %d nemici)" % [_card.finds[wood], _card.kills])
	_check(_card.best_finds()[0] == sword and _card.best_finds()[1] == _item("resources/res_bone_base"), "prima il più raro, poi il più numeroso")
	var fame: int = _card.fame
	_events.place_entered.emit(base)
	await _until(func() -> bool: return _card.visible)
	_check(_card.visible and _card.get_node("%Fame").text == "+%d Fama" % fame, "tornato: la scheda (%s)" % _card.get_node("%Fame").text)
	_check(_card.get_node("%Finds").get_child_count() == 3, "tre oggetti trovati")
	var lines: Array = _card.get_node("%Lines").get_children().map(func(b: Button) -> String: return b.text)
	_check(lines.size() >= 1 and lines[0].begins_with("Banco"), "e il banco da svuotare: %s" % [lines])
	await _wait(9.5)
	_check(not _card.visible, "dopo otto secondi se ne va da sola")
	# Viaggio vuoto, poi una morte
	_events.place_entered.emit(pines)
	_card.fame = 0
	_events.place_entered.emit(base)
	await _wait(1.5)
	_check(not _card.visible, "viaggio senza niente: nessuna scheda")
	_events.place_entered.emit(pines)
	_events.gathered.emit(wood, 5)
	_events.player_died.emit(pines)
	await _wait(1.5)
	_check(not _card.visible and not _card.has_news(), "dopo una morte niente scheda e il conto riparte")
	_events.place_entered.emit(base)
	await _wait(1.5)
	_check(not _card.visible, "nemmeno rientrando")
	# Gioco appena aperto nella base, con le assi pronte
	_card._opened = false
	_events.place_entered.emit(base)
	await _until(func() -> bool: return _card.visible)
	_check(_card.visible and _card.get_node("%Title").text == "Mentre eri via" and not _card.get_node("%Trip").visible, "aprendo il gioco: solo le stazioni")
	_card.get_node("%Lines").get_child(0).pressed.emit()
	await _wait(0.6)
	_check(not _card.visible, "un tocco la chiude")
	_card._opened = false
	_events.place_entered.emit(base)
	await _until(func() -> bool: return _card.visible)
	_player.health.damaged.emit(1.0, Vector3.ZERO)
	await _wait(0.6)
	_check(not _card.visible, "e anche un colpo preso")
	# Riaperto in una zona con «Torna»: nessun place_entered, il viaggio si conta lo stesso
	_card._away = false
	_main.map.persistent = false            # una zona, per l'HUD
	_hud.show_map(_main.map)
	_main.map.persistent = true
	_events.gathered.emit(wood, 3)
	_check(_card.finds.get(wood) == 3, "riaprendo il gioco in una zona il viaggio si conta")
	_hud.show_map(_main.map)
	_card._forget()
	# Stazioni svuotate mentre la scheda aspettava: niente scheda vuota
	_card._opened = false
	_events.place_entered.emit(base)
	for station: CraftingStation in _card._stations():
		station.output.take_all(_player)
	await _wait(1.5)
	_check(not _card.visible, "niente «Mentre eri via» senza niente da dire")
	# Un pezzo migliore che si può fare: la riga porta alla ricetta
	_progress._load({"level": 8})
	root.get_node("Hearth").level = 3
	_player.inventory.clear()
	var recipe: RecipeData = load("res://data/recipes/recipe_weapon_spear_base.tres")
	for item: ItemData in recipe.ingredients:
		_player.inventory.add_item(item, recipe.ingredients[item])
	_player.hold_item(null)
	var better: RecipeData = _card.better_recipe()
	_check(better != null and better.result.power > 0, "a mani vuote propone un'arma (%s)" % [better.result.display_name if better else "niente"])
	if better:
		await _card._open_recipe(better)
		await process_frame
		var panel: Node = _hud.get_node("%CraftingPanel")
		_check(panel.visible and panel._shown[panel._selected] == better, "toccandola si apre la sua ricetta")
	_hud.close_panels()
	# Quello a cui manca meno: cosa e dove; un tocco lo segna
	var saga: Node = root.get_node("Saga")
	_player.inventory.clear()
	for item: ItemData in recipe.ingredients:
		_player.inventory.add_item(item, recipe.ingredients[item] - int(item == wood))
	_check(_card.nearest_missing() == recipe, "manca un legno alla lancia: è la più vicina")
	var line: Dictionary = _card._next_steps().back()
	_check(line.text.begins_with("Lancia: ti manca\nLegno ×1 · Pini"), "la scheda dice cosa manca e dove: %s" % line.text.c_escape())
	saga.tracker_open = false
	line.action.call()
	_check(saga.pinned == recipe and saga.tracker_open, "un tocco la segna, e il segnalatore si apre")
	_player.inventory.clear()
	_check(_card._next_steps().back().text.begins_with("Lancia: ti manca"), "quello che si è segnato resta anche senza niente in mano")
	saga.pin(null)
	_check(_card.nearest_missing() == null, "senza un solo materiale non propone niente")


func _on_ready_told(_station: Node, _item: ItemData, _quantity: int) -> void:
	_told += 1


# --- attrezzi -------------------------------------------------------------

func _item(path: String) -> ItemData:
	return load(ITEMS + path + ".tres")


func _take(items: Dictionary, from_home := false) -> void:
	_player.inventory.clear()
	var loot := LootContainer.new()
	loot.keep = from_home
	_main.map.add_child(loot)
	loot.fill(items)
	loot.take_all(_player)
	loot.queue_free()
	await process_frame
	await process_frame


## Oggetto → quantità, avvisi e caselle della fila insieme.
func _seen() -> Dictionary:
	var out := {}
	for toast: ItemToasts.Toast in _toasts.get_children():
		if toast.item:
			out[toast.item] = toast.quantity
		for slot in toast.find_children("*", "Button", true, false):
			if slot is ItemSlot and slot.item and not toast.item:
				out[slot.item] = maxi(int(slot._quantity.text), 1)
	return out


func _names(seen: Dictionary) -> Array:
	return seen.keys().map(func(item: ItemData) -> String: return "%s %d" % [item.display_name, seen[item]])


func _toast(item: ItemData) -> ItemToasts.Toast:
	for toast: ItemToasts.Toast in _toasts.get_children():
		if toast.item == item and not toast.is_queued_for_deletion():
			return toast
	return null


## Materiale per `batches` prodotti, e il tempo che serve a finirli.
func _work(bench: CraftingStation, batches: int) -> void:
	var recipe: RecipeData = bench.recipes[0]
	for item: ItemData in recipe.ingredients:
		bench.put(item, recipe.ingredients[item] * batches)
	CraftingStation.clock_offset += recipe.craft_time * batches + 2.0
	bench.update()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _until(done: Callable) -> void:
	for i in 900:
		if done.call():
			return
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok  " if ok else "NO  ") + what)
	if not ok:
		_bad += 1
