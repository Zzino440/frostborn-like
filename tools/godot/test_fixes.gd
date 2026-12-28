extends SceneTree
## Prova headless dei difetti corretti il 2026-12-22. Il numero davanti a ogni controllo dice quale:
## 1 morto a metà colpo · 2 vestito che cura · 2b attrezzo trascinato su uno uguale · 3 smantella con poco posto ·
## 4 uscita dalla mappa da morto · 5 nemico nella fascia d'uscita · 6 mappa del mondo nera con un pannello aperto ·
## 7 colpi a metà nella base · 8 e 15 orologio indietro · 9 disco pieno · 10 copie del salvataggio · 11 vita salvata ·
## 12 tasto Indietro · 13 oggetto sparito a metà gesto · 14 zaino pieno · 16 contenitore nella fascia d'uscita ·
## 17 zaino pieno accanto a un contenitore · 18 dita alzate a comandi fermi · 19 scheda dell'oggetto rimasta aperta ·
## 20 raccolta da terra e contenitore lasciati col joystick o con la schivata.
## timeout 90 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_fixes.gd
## Deve dare FIXES ok. Scrive su un file di prova (user://test_fixes/), mai sul salvataggio vero.

const DIR := "user://test_fixes/"
const SAVE := DIR + "character.json"
const BASE := "res://data/places/place_base.tres"          ## caricati quando servono: tirano dentro le mappe, che usano gli autoload
const PINE := "res://data/places/place_pine_forest.tres"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const PLANK: ItemData = preload("res://data/items/resources/res_plank_base.tres")
const HIDE: ItemData = preload("res://data/items/resources/res_hide_wolf.tres")
const AXE: ItemData = preload("res://data/items/tools/tool_axe_base.tres")
const PICKAXE: ItemData = preload("res://data/items/tools/tool_pickaxe_base.tres")
const SWORD: ItemData = preload("res://data/items/weapons/weapon_sword_steel.tres")
const PLANK_RECIPE: RecipeData = preload("res://data/recipes/recipe_res_plank_base.tres")
const WALL := Vector3i(5, 7, 0)        ## un muro della casetta iniziale
const BENCH := Vector3i(2, 2, 3)

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _hud: Node
var _save: Node
var _full_notices := 0
var _looted := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	_save = root.get_node("SaveGame")   # in headless non salva: si riaccende su un altro file
	_save.path = SAVE
	_save.enabled = true
	GameEvents.notice.connect(func(_icon: Texture2D, title: String, _text: String) -> void:
		if title == "Zaino pieno":
			_full_notices += 1)
	GameEvents.looted.connect(func(_item: ItemData, quantity: int) -> void: _looted += quantity)
	await _start()
	await _death_mid_hit()
	await _max_health()
	await _drag_same_tool()
	await _dismantle()
	await _freed_target()
	await _full_bag()
	await _exit_band()
	await _container_at_the_edge()
	await _full_bag_by_a_container()
	await _leave_the_pickup()
	await _lost_release()
	await _sheet_left_open()
	await _back_button()
	await _half_hits()
	await _clock_back()
	await _health_saved()
	await _disk_full()
	await _copies()
	await _day_copy_only()
	print("FIXES ok" if _fails == 0 else "FIXES: %d errori" % _fails)
	quit(1 if _fails else 0)


## 1. Morto prima che il colpo arrivi: niente legno nello zaino appena svuotato, e il nodo non perde il colpo.
func _death_mid_hit() -> void:
	for by_hand in [false, true]:
		_bag([AXE])
		var node: ResourceNode = await _stand_by("Pickups" if by_hand else "Trees")
		var hits := node.hits
		await _start_gesture()
		_player.health.damage(100000.0)
		_player.gathering = false
		await _frames(60)
		_check(_player.dead and _items() == 0, "1. morto a metà %s: lo zaino resta vuoto" % ("presa" if by_hand else "colpo"))
		_check(is_instance_valid(node) and node.hits == hits and not _player._busy, "1. il nodo non ha perso il colpo, gesto finito")
		await _frames(150)
		_check(not _player.dead and _items() == 0, "1. rinato con lo zaino vuoto")
		_leave_death()


## 2. Vita massima: con un vestito la vita resta com'è, con un livello i punti arrivano pieni.
func _max_health() -> void:
	var health: Health = _player.health
	var worn := {on = false}
	_player.stats.add_source(&"prova", func(stat: StatModifier.Stat) -> float:
		return 20.0 if worn.on and stat == StatModifier.Stat.MAX_HEALTH else 0.0)
	health.reset()
	health.health = 50.0
	for i in 3:
		for on in [true, false]:
			worn.on = on
			_player.stats.refresh()
	_check(health.health == 50.0 and health.max_health == 100.0, "2. +20 di vita massima messo e tolto tre volte: vita %.0f" % health.health)
	worn.on = true
	_player.stats.refresh()
	health.reset()
	worn.on = false
	_player.stats.refresh()
	_check(health.health == 100.0, "2. tolto da 120 su 120: tagliata al massimo (%.0f)" % health.health)
	health.health = 50.0
	var progress: Node = root.get_node("Progress")
	progress._load({})
	progress.add(progress.cost())
	_check(progress.level == 2 and health.max_health == 103.0 and is_equal_approx(health.health, 53.0),
			"2. livello nuovo: %.0f / %.0f" % [health.health, health.max_health])
	progress._load({})
	health.reset()
	await _frames(1)


## 2b. Un attrezzo trascinato dal cadavere sullo stesso attrezzo nello zaino: si prende, non si scambia.
func _drag_same_tool() -> void:
	_bag([AXE])
	var body := _container(_player.global_position, {AXE: 1, WOOD: 1})
	_hud._toggle(_hud._loot, true)
	_hud._loot.open(body.get_node("Loot"))
	_looted = 0
	for i in 5:
		_hud._loot._drop_on_bag_slot(0, 0)
	_check(_looted == 1 and _player.inventory.get_item_count(AXE) == 2, "2b. cinque trascinamenti: %d accetta presa" % _looted)
	_hud.close_panels()
	body.queue_free()
	await _frames(2)


## 3. Smantellare un muro di livello 2 (legno, assi e chiodi) con una casella sola libera: non si può, e resta com'è.
func _dismantle() -> void:
	var plot: Node = _main.map.get_node("BasePlot")
	plot.upgrade(WALL)
	await _frames(2)
	var refund: Dictionary = plot.refund(WALL)
	_check(refund.size() == 3, "3. rimborso di tre materiali")
	_fill_bag(1)
	_hud._toggle(_hud._build, true)
	_hud._build._set_target(WALL)
	_hud._build._on_remove()
	_check(plot.node_at(WALL) != null and not _player.inventory.has_item(WOOD), "3. una casella libera: muro al suo posto")
	_fill_bag(3)
	_hud._build._on_remove()
	_check(plot.node_at(WALL) == null and refund.keys().all(func(item: ItemData) -> bool:
		return _player.inventory.get_item_count(item) == refund[item]), "3. tre caselle: torna tutto")
	_hud.close_panels()
	await _frames(2)


## 13. Un nodo tolto (stagioni, eventi) mentre il PG ci si china sopra o lo colpisce: il gesto finisce e si riparte.
func _freed_target() -> void:
	for by_hand in [true, false]:
		_bag([AXE])
		var node: ResourceNode = await _stand_by("Pickups" if by_hand else "Trees")
		await _start_gesture()
		_player.gathering = false
		node.free()
		await _frames(240)
		_check(not _player._busy and _items() == 1, "13. %s sparito a metà gesto: il PG è libero" % ("ramo" if by_hand else "albero"))
	var asker := Timer.new()   # chi chiede un gesto e sparisce prima dell'impatto (una pietra, un altare)
	root.add_child(asker)
	_player.play_action(load("res://data/actions/action_pickup_right.tres"), asker.start)
	asker.free()
	await _frames(240)
	_check(not _player._busy and _player.is_free(), "13. sparito chi ha chiesto il gesto: il PG è libero")
	var alone: ResourceNode = await _stand_by("Trees")
	_check(_hud._gather.visible, "13. accanto a un albero il pulsante Raccogli si vede")
	alone.free()
	_player.global_position += Vector3(0.0, 0.0, 0.01)
	_hud._refresh()
	await _frames(3)
	_check(_player.target == null or is_instance_valid(_player.target), "13. bersaglio sparito: niente nodo fantasma")
	_place(_main.map.spawn_point.global_position)
	await _frames(5)
	var last: ResourceNode = await _stand_by("Trees")
	for other: ResourceNode in _player._nodes_in(_player.reach + 1.0):
		if other != last:
			other.free()
	last.free()
	await _frames(3)
	_check(not _hud._gather.visible or _player.container != null, "13. sparito l'unico nodo vicino: il pulsante si nasconde")


## 14. Zaino pieno: il gesto non parte, avviso ogni 3 s, niente si perde e il nodo resta intatto.
func _full_bag() -> void:
	for by_hand in [false, true]:
		_fill_bag(0, [AXE])
		var node: ResourceNode = await _stand_by("Pickups" if by_hand else "Trees")
		var hits := node.hits
		await _frames(200)   # l'ultimo avviso è lontano
		_full_notices = 0
		_player.gathering = true
		var moved := false
		for i in 170:
			await physics_frame
			moved = moved or _player._busy
		_check(not moved and node.hits == hits and _full_notices == 1, "14. zaino pieno, %s: niente gesto, un avviso in 3 s" % ("a mano" if by_hand else "accetta"))
		await _frames(30)
		_check(_full_notices == 2, "14. tenendo premuto l'avviso torna dopo 3 s")
		_player.gathering = false
	# Posto per un pezzo solo: un colpo, poi la serie si ferma da sola.
	_fill_bag(0, [AXE])
	_player.inventory.slots[1].item = WOOD
	_player.inventory.slots[1].quantity = WOOD.max_stack - 1
	var tree: ResourceNode = await _stand_by("Trees")
	var full := tree.hits
	_player.gathering = true
	await _frames(240)
	_player.gathering = false
	_check(is_instance_valid(tree) and tree.hits == full - 1 and _player.inventory.get_item_count(WOOD) == WOOD.max_stack
			and not _player._busy, "14. posto per un pezzo: un colpo solo (%d di %d rimasti)" % [tree.hits, full])
	# Lo zaino si riempie mentre l'accetta è in aria: il colpo non conta.
	_player.inventory.slots[1].quantity = WOOD.max_stack - 1
	await _start_gesture()
	_player.inventory.slots[1].quantity = WOOD.max_stack
	await _frames(240)
	_player.gathering = false
	_check(tree.hits == full - 1 and not _player._busy, "14. pieno a metà gesto: l'albero non perde il colpo")
	# Roccia: pietra e minerale insieme, con posto solo per uno dei due non si perde niente.
	var rock := StaticBody3D.new()
	rock.set_script(load("res://game/systems/harvest/resource_node.gd"))
	rock.drop = WOOD
	rock.drop_per_hit = 1
	rock.extra_drop = PLANK
	rock.extra_per_hit = 1
	_main.map.add_child(rock)
	_fill_bag(1)
	_player._harvest(rock)
	_check(rock.hits == 4 and _player.inventory.get_item_count(WOOD) == 0, "14. due materiali, una casella: il colpo non conta")
	_fill_bag(2)
	_player._harvest(rock)
	_check(rock.hits == 3 and _player.inventory.has_item(WOOD) and _player.inventory.has_item(PLANK), "14. due caselle: entrano tutti e due")
	rock.free()


## 4, 6. Nella nebbia: camminandoci dentro si esce, lungo il bordo no; da morto non si esce, i pannelli si chiudono.
func _exit_band() -> void:
	_bag([AXE])
	var edge: Node = _main.map.get_node("MapEdge")
	var out: float = edge.fog_full - 1.0
	_place(Vector3(edge.exit_at + 0.5, 0, 0))
	await _frames(60)
	_check(_main._world_map == null, "4. fermo appena dentro la nebbia non si esce")
	await _run_to("move_down", 60)
	_check(_player.global_position.z > 2.0 and _main._world_map == null and edge._gone == 0.0, "4. di corsa lungo il bordo non si esce")
	Input.action_press("move_right")
	await _frames(20)
	_check(edge._gone > 0.2 and edge.veil.visible and _main._world_map == null, "4. andando in fuori la foschia si chiude (%.2f)" % edge._gone)
	Input.action_release("move_right")
	await _run_to("move_left", 30)
	_check(edge._gone == 0.0 and not edge.veil.visible, "4. voltandosi si riapre")
	_place(Vector3(edge.exit_at - 1.0, 0, 0))
	await _run_to("move_right", 75)
	_check(_main._world_map != null and _player.global_position.x < edge.fog_full - 0.5, "4. camminando nella nebbia si esce, senza arrivare in fondo (%.1f m)" % _player.global_position.x)
	await _frames(90)
	_check(not edge.veil.visible, "4. la nebbia è passata: la mappa del mondo si vede")
	_main._world_map.go_back()
	_main._world_map.go_back()
	await _frames(30)
	var facing: Vector3 = _player.visual.global_basis * Vector3.FORWARD
	_check(_main._world_map == null and _player.global_position.x < edge.exit_at - 2.0 and facing.x < -0.9, "4. «Torna»: dentro dal bordo, girato verso la mappa")
	await _frames(90)
	_check(not edge.veil.visible and _main._world_map == null, "4. e ci resta")

	_place(Vector3(out, 0, 0))
	_hud._toggle(_hud._inventory, true)
	await _frames(2)
	_check(root.disable_3d, "6. zaino aperto: 3D fermo")
	await _frames(50)
	_check(_main._world_map == null and _hud._inventory.visible, "6. con lo zaino aperto non si esce")
	_hud.close_panels()
	await _frames(50)
	_check(_main._world_map != null and not root.disable_3d, "6. chiuso lo zaino si esce, 3D acceso")
	_main._on_world_map_back()
	await _frames(10)
	_hud._toggle(_hud._inventory, true)
	await _frames(2)
	_main._show_world_map(false)
	await _frames(3)
	_check(not root.disable_3d and not _hud._inventory.visible, "6. mappa del mondo aperta con lo zaino aperto: lo chiude, 3D acceso")
	_main._on_world_map_back()
	await _frames(10)

	_place(Vector3(out, 0, 0))
	await _frames(20)
	_player.health.damage(100000.0)
	await _frames(100)
	_check(_main._world_map == null and not edge.veil.visible, "4. morto nella nebbia: la mappa del mondo non si apre, la foschia se ne va")
	await _frames(100)
	_check(not _player.dead and _main._world_map == null and _hud.visible, "4. rinato nella base")
	_leave_death()

	_main._show_world_map(false)
	await _frames(5)
	_player.health.damage(100000.0)
	await _frames(200)
	_check(not _player.dead and _main._world_map == null and _hud.visible and _player.visible and _save.save_position,
			"4. morto con la mappa del mondo aperta: si chiude e si rinasce nella base")
	_leave_death()


## 16. Un cadavere al bordo si riesce ad aprire: mentre ci si china, e col suo pannello davanti, non si esce. E un gesto finito
## quando la mappa del mondo è già aperta non ci apre sopra il pannello (plastico senza 3D).
func _container_at_the_edge() -> void:
	_bag([AXE])
	var edge: Node = _main.map.get_node("MapEdge")
	var deep: float = edge.fog_full - 1.5   # dove si esce anche da fermi
	var body := _container(Vector3(deep - 1.1, 0, 0), {WOOD: 1})
	for still in [8, 25]:   # fotogrammi da fermo prima di toccare il pulsante: si esce a 42
		_place(Vector3(deep - 8.0, 0, 0))
		await _frames(4)
		_place(Vector3(deep, 0, 0))
		await _frames(still)
		await _press(&"gathering")
		await _frames(75)
		_check(_hud._loot.visible and _main._world_map == null, "16. fermo %d ms al bordo, poi il pulsante: si apre il cadavere" % (still * 1000 / 60))
		_hud.close_panels()
		await _frames(50)
		_check(_main._world_map != null and not root.disable_3d, "16. chiuso il cadavere si esce")
		_main._on_world_map_back()
		await _frames(3)
	_place(Vector3(deep - 2.2, 0, 0))
	await _until_free()
	await _frames(4)
	_check(_player.container != null, "16. il cadavere è a portata")
	await _press(&"gathering")
	_check(_player._busy, "16. si china sul cadavere")
	_main._show_world_map(false)
	await _frames(60)
	_check(not _hud._loot.visible and not root.disable_3d, "16. mappa del mondo aperta a metà del gesto: niente pannello, 3D acceso")
	_main._on_world_map_back()
	await _frames(90)
	_check(_player.is_free() and not _hud._loot.visible, "16. «Torna»: il gesto finisce e il PG è libero")
	body.free()


## 17. Zaino pieno: un nodo che non può dare niente lascia il pulsante al contenitore accanto. Con del posto vince il nodo.
func _full_bag_by_a_container() -> void:
	_bag([AXE])
	var stick: ResourceNode = await _stand_by("Pickups")
	var body := _container(_player.global_position + Vector3(0.8, 0, 0), {WOOD: 1})
	await _frames(3)
	_check(_player.target == stick and _player.container == null, "17. con del posto vince il ramo o il sasso")
	_fill_bag(0)
	await _frames(3)
	_check(_player.target == null and _player.container != null, "17. zaino pieno: il pulsante apre il contenitore")
	await _press(&"gathering")
	await _frames(60)
	_check(_hud._loot.visible and is_instance_valid(stick), "17. e si apre, il ramo resta a terra")
	_hud.close_panels()
	body.free()
	await _frames(3)
	_check(_player.target == stick, "17. senza contenitore resta il ramo, con l'avviso «Zaino pieno»")

	_bag([PICKAXE])
	var rock: ResourceNode = await _stand_by("Rocks")
	var tier := rock.tier
	rock.tier = 9
	await _frames(3)
	_check(_player.target == rock and _player.container == null, "17. roccia troppo dura da sola: bersaglio per l'avviso")
	body = _container(_player.global_position + Vector3(0.8, 0, 0), {WOOD: 1})
	await _frames(3)
	_check(_player.target == null and _player.container != null, "17. con un contenitore accanto lascia il pulsante a lui")
	rock.tier = tier
	body.free()
	await _frames(3)


## 20. Con l'oggetto già in mano il joystick (o una schivata) lascia il gesto: libero entro 3 fotogrammi, scudo e arma al loro
## posto. A joystick fermo la clip dura sempre 0,9 s. Lo stesso su un cadavere; morire a metà non lascia niente di storto.
func _leave_the_pickup() -> void:
	var shielded: ItemData = SWORD.duplicate()   # nessuna arma ha ancora lo scudo: una spada con la sua seconda parte
	shielded.off_hand_scene = load("res://assets/items/weapons/shield/weapon_shield_round_model_v01.glb")
	for how: String in ["joystick", "schivata", "fermo", "morto"]:
		_bag([])
		_player.restore({}, shielded)
		var stick: ResourceNode = await _stand_by("Pickups")
		await _frames(80)
		var id := stick.get_instance_id()
		await _press(&"gathering")
		_check(_player._busy and _player.model._off_hand == null, "20. %s: si china, lo scudo sparisce" % how)
		if how == "morto":
			_player.health.damage(10000.0)
		for i in 60:
			if not is_instance_id_valid(id) or instance_from_id(id).is_queued_for_deletion() or how == "morto" and not _player._busy:
				break
			await physics_frame
		match how:
			"joystick":
				Input.action_press(&"move_right")
			"schivata":
				_player.dodge()
		var free := 0
		while _player._busy and free < 90 and _player._dodge_left <= 0.0:
			free += 1
			await physics_frame
		match how:
			"joystick", "schivata":
				_check(free <= 3, "20. %s dopo la presa: libero in %d fotogrammi" % [how, free])
			"fermo":
				_check(free > 20, "20. joystick fermo: la clip finisce (%d fotogrammi)" % free)
			"morto":
				_check(not _player._busy and is_instance_id_valid(id), "20. morto a metà: gesto chiuso, il ramo resta a terra")
		var at := _player.global_position
		await _frames(10)
		if how == "joystick":
			_check(at.distance_to(_player.global_position) > 0.25, "20. e cammina (%.2f m in 0,17 s)" % at.distance_to(_player.global_position))
			Input.action_release(&"move_right")
		await _frames(60)
		_check(not _player._busy and _player.held == shielded and _player.model.held_model() != null and _player.model._off_hand != null,
				"20. %s: arma e scudo di nuovo in mano" % how)
		_check(_player.model._tree.get_animation(_player.model._strike_clip(0).animation) == _player.model._at_pace(_player.model.for_body(SWORD.action.clip), SWORD.action.speed), "20. %s: pronto il gesto dell'arma" % how)
		if how == "morto":
			_player.health.reset()
			await _frames(30)
			_leave_death()
			_player.frozen = false
	_player.restore({}, null)
	_player.shield(0.0)
	_place(_main.map.spawn_point.global_position)
	var body := _container(_player.global_position + Vector3(0.8, 0, 0), {WOOD: 1})
	await _frames(3)
	_player.choose_container(body.get_node(^"Loot"))
	await _press(&"gathering")
	for i in 60:
		if _hud._loot.visible:
			break
		await physics_frame
	_check(_hud._loot.visible and _player._busy, "20. sul cadavere: il pannello si apre a gesto in corso")
	Input.action_press(&"move_right")
	await _frames(3)
	Input.action_release(&"move_right")
	_check(_player.is_free(), "20. e il joystick lascia il gesto")
	_hud.close_panels()
	body.free()
	await _frames(3)


## 18. Joystick e Attacco tenuti con due dita mentre i comandi si fermano; le dita si alzano lì. Tornando il PG non cammina e
## non colpisce da solo, e la prima pressione conta. Tocchi veri: è il motore a non dire più che il dito si è alzato.
func _lost_release() -> void:
	_bag([AXE, SWORD])
	_player.hold_item(SWORD)
	_place(_main.map.spawn_point.global_position)
	await _frames(20)
	var stick: Vector2 = _hud.get_node("Joystick").get_global_rect().get_center()
	var attack: Vector2 = _hud._attack.get_global_rect().get_center()
	for how in ["mappa del mondo", "gioco in pausa", "Costruzione"]:
		_touch(attack, true, 0)
		_touch(stick, true, 1)
		await _frames(2)
		_drag(stick + Vector2(80, 0), Vector2(80, 0), 1)
		await _frames(2)
		_check(_player.attacking and _player._move_input(), "18. %s: due dita, Attacco e joystick" % how)
		match how:
			"mappa del mondo": _main._show_world_map(false)
			"gioco in pausa": paused = true
			"Costruzione": _hud._toggle(_hud._build, true)
		for i in 3:
			await process_frame
		_touch(attack, false, 0)
		_touch(stick + Vector2(80, 0), false, 1)
		for i in 3:
			await process_frame
		match how:
			"mappa del mondo": _main._on_world_map_back()
			"gioco in pausa": paused = false
			"Costruzione": _hud.close_panels()
		await _frames(3)
		_check(not _player.attacking and not _player._attack_pressed and not _player._move_input(), "18. %s: alzate le dita, tutto lasciato" % how)
		_touch(attack, true, 0)
		await _frames(2)
		_check(_player.attacking, "18. %s: la prima pressione di Attacco conta" % how)
		_touch(attack, false, 0)
		await _until_free()

	_player.attacking = true
	await _frames(5)
	_player.attacking = false
	await _press(&"attacking")   # a metà colpo: resta in attesa
	_player.health.damage(100000.0)
	_check(_player.dead and not _player._attack_pressed, "18. morto con un colpo in attesa: rinato non lo dà")
	await _frames(200)
	_leave_death()


## 19. Pannello chiuso col dito ancora sulla casella (Indietro, morte): la scheda sparisce con lui, e riaprendo il primo tocco conta.
func _sheet_left_open() -> void:
	var bag: Control = _hud._inventory
	for how in ["Indietro", "morte"]:
		_bag([AXE], 5)
		_hud._toggle(bag, true)
		await _frames(5)
		var cell: Vector2 = bag._slots[0].get_global_rect().get_center()
		_touch(cell, true)
		await _frames(40)
		var sheet: Control = bag._slots[0].sheet()
		_check(sheet.visible, "19. %s: scheda aperta tenendo premuto" % how)
		if how == "Indietro":
			await _back()
		else:
			_player.health.damage(100000.0)
		await _frames(2)
		_check(not bag.visible and not sheet.visible, "19. %s: zaino e scheda chiusi" % how)
		_touch(cell, false)
		await _frames(200 if how == "morte" else 5)
		if how == "morte":
			_leave_death()
	_hud.close_panels()
	_bag([AXE], 5)
	_hud._toggle(bag, true)
	await _frames(5)
	var other: Vector2 = bag._slots[1].get_global_rect().get_center()
	_touch(other, true)
	await _frames(2)
	_touch(other, false)
	await _frames(3)
	_check(bag._selected == 1, "19. riaperto lo zaino, il primo tocco sceglie la casella")
	_hud.close_panels()


## 12. Indietro del telefono: una finestra alla volta, poi le Impostazioni; mai chiudere il gioco.
func _back_button() -> void:
	_check(not quit_on_go_back, "12. Indietro non chiude il gioco")
	await _back()
	_check(_hud._settings.visible, "12. nel gioco: Impostazioni")
	await _back()
	_check(not _hud._settings.visible, "12. di nuovo: si chiudono")
	_bag([AXE])
	_hud._toggle(_hud._inventory, true)
	_hud._inventory.get_node("%DestroyDialog").show()
	await _back()
	_check(_hud._inventory.visible and not _hud._inventory.get_node("%DestroyDialog").visible, "12. prima la conferma")
	await _back()
	_check(not _hud._inventory.visible, "12. poi lo zaino")
	_hud._toggle(_hud._build, true)
	await _back()
	_check(not _hud._build.visible and not _hud._settings.visible, "12. Costruzione aperta: si esce")
	_check(not _hud.close_top_panel(), "12. niente di aperto: lo dice")

	_main._show_world_map(false)
	await _frames(3)
	var world: Node = _main._world_map
	world._open_modal()
	await _back()
	_check(not world.get_node("%Modal").visible and _main._world_map == world, "12. mappa del mondo: prima la modale")
	world._select(world.get_node("Places").get_child(1))
	await _back()
	_check(world._selected == null and _main._world_map == world, "12. poi la selezione")
	world._traveling = true
	world.get_node("%Back").hide()
	await _back()
	_check(_main._world_map == world, "12. in viaggio: niente")
	world.get_node("%Back").show()
	await _back()
	await _frames(30)   # la nebbia si chiude prima di tornare
	_check(_main._world_map == null and _hud.visible, "12. poi «Torna»")
	await _frames(10)


## 7. Alberi e rocce della base colpiti a metà: uscendo, rientrando e riaprendo il gioco gli restano gli stessi colpi.
func _half_hits() -> void:
	var tree := _nodes("Trees")[0]
	var cut := _nodes("Trees")[1]
	var rock := _nodes("Rocks")[0]
	var at := {tree = tree.global_position, cut = cut.global_position, rock = rock.global_position}
	for i in tree.hits - 1:
		tree.hit(tree.global_position + Vector3.RIGHT)
	for i in cut.hits:
		cut.hit(cut.global_position + Vector3.RIGHT)
	for i in 2:
		rock.hit(rock.global_position + Vector3.RIGHT)
	var left := rock.hits
	for again in ["rientrando", "riaprendo il gioco"]:
		if again == "rientrando":
			await _travel(PINE)
			await _travel(BASE)
		else:
			await _restart()
		tree = _node_at(at.tree)
		rock = _node_at(at.rock)
		_check(tree != null and tree.hits == 1, "7. %s: all'albero resta un colpo" % again)
		_check(rock != null and rock.hits == left, "7. %s: alla roccia %d colpi" % [again, left])
		_check(_node_at(at.cut) == null, "7. %s: quello tagliato resta un ceppo" % again)
	tree.hit(tree.global_position + Vector3.RIGHT)
	_check(tree.is_queued_for_deletion() and _main.map._state.get("%.2f,%.2f" % [at.tree.x, at.tree.z]) == "cut", "7. l'ultimo colpo lo taglia")
	# Ferro: tornano anche i cristalli rimasti (nello stesso posto la roccia nasce uguale).
	var iron: PackedScene = load("res://game/world/rock/rock_iron.tscn")
	var struck: ResourceNode = iron.instantiate()
	_main.map.add_child(struck)
	var same := true
	while struck.hits > 1:
		struck.hit(struck.global_position + Vector3.RIGHT)
		var back: ResourceNode = iron.instantiate()
		_main.map.add_child(back)
		back.restore_hits(struck.hits)
		same = same and back.hits == struck.hits and back._run == struck._run and back._clusters.multimesh.instance_count == struck._clusters.multimesh.instance_count
		back.free()
	struck.free()
	_check(same, "7. ferro colpito a metà: gli restano gli stessi cristalli")


## 8 e 15. Orologio del telefono spostato indietro, a gioco aperto e a gioco chiuso: il lavoro fatto resta e va avanti.
func _clock_back() -> void:
	var step := PLANK_RECIPE.craft_time
	var plot: Node = _main.map.get_node("BasePlot")
	plot.place(load("res://data/build/build_workbench.tres"), BENCH)
	var bench: CraftingStation = plot.stations[BENCH]
	bench.put(WOOD, 8)
	CraftingStation.clock_offset += step * 0.5
	CraftingStation.now()
	CraftingStation.clock_offset -= 3600.0
	_check(bench.progress() > 0.49, "8. un'ora indietro a gioco aperto: asse a metà (%.2f)" % bench.progress())
	CraftingStation.clock_offset += step * 0.6
	bench.update()
	_check(bench.output.inventory.get_item_count(PLANK) == 1 and bench.progress() < 0.2, "8. e poi va avanti: asse pronta")
	CraftingStation.clock_offset += step * 0.6
	await _close()
	CraftingStation.clock_offset -= 86400.0
	await _start()
	bench = _main.map.get_node("BasePlot").stations[BENCH]
	_check(bench.output.inventory.get_item_count(PLANK) == 1 and bench.progress() > 0.65 and bench.progress() < 0.8,
			"8. un giorno indietro a gioco chiuso: %.2f" % bench.progress())
	await _close()
	CraftingStation.clock_offset += step * 0.5
	await _start()
	bench = _main.map.get_node("BasePlot").stations[BENCH]
	_check(bench.output.inventory.get_item_count(PLANK) == 2, "15. a gioco chiuso lavora ancora, anche con l'orologio indietro")
	# File scritto con l'orologio avanti da una versione senza la parte `clock`: si perde al più il pezzo in corso.
	await _close()
	var data: Dictionary = _read(SAVE)
	data.parts.erase("clock")
	for piece in data.base.pieces:
		if piece.data.has("started_at"):
			piece.data.started_at += 864000.0
	_write(SAVE, JSON.stringify(data))
	await _start()
	bench = _main.map.get_node("BasePlot").stations[BENCH]
	CraftingStation.clock_offset += step + 1.0
	bench.update()
	_check(bench.output.inventory.get_item_count(PLANK) == 3, "15. file vecchio con l'ora nel futuro: la stazione riparte")


## 11. La vita si salva; quasi morti si riparte almeno dal 20%; un file vecchio senza vita la dà piena.
func _health_saved() -> void:
	var health: Health = _player.health
	health.reset()
	health.health = 60.0
	await _restart()
	_check(_player.health.health >= 60.0 and _player.health.health < 63.0, "11. vita 60 riaprendo: %.0f" % _player.health.health)
	_player.health.health = 5.0
	await _restart()
	_check(_player.health.health >= 20.0 and _player.health.health < 23.0, "11. vita 5: si riparte da %.0f" % _player.health.health)
	await _close()
	var data: Dictionary = _read(SAVE)
	data.player.erase("health")
	_write(SAVE, JSON.stringify(data))
	await _start()
	_check(_player.health.health == _player.health.max_health, "11. file vecchio senza vita: piena")


## 9. Disco pieno: il file nuovo non si scrive (o esce tagliato), quelli di prima restano buoni.
func _disk_full() -> void:
	_save.save()
	_save.save()
	var main_was := FileAccess.get_file_as_string(SAVE)
	var bak_was := FileAccess.get_file_as_string(SAVE + ".bak")
	_bag([AXE, WOOD])
	DirAccess.make_dir_absolute(SAVE + ".tmp")   # il file nuovo non si apre
	_save.save()
	_check(FileAccess.get_file_as_string(SAVE) == main_was and FileAccess.get_file_as_string(SAVE + ".bak") == bak_was, "9. non si scrive: file e .bak intatti")
	DirAccess.remove_absolute(SAVE + ".tmp")
	if OS.get_name() == "Linux":   # si scrive senza errori ma il file tiene solo le prime lettere, come a disco pieno
		var process_name := FileAccess.open("/proc/self/comm", FileAccess.READ).get_line()
		DirAccess.open(DIR).create_link("/proc/self/comm", "character.json.tmp")
		_save.save()
		FileAccess.open("/proc/self/comm", FileAccess.WRITE).store_string(process_name)
		_check(FileAccess.get_file_as_string(SAVE) == main_was and FileAccess.get_file_as_string(SAVE + ".bak") == bak_was, "9. scritto a metà: file e .bak intatti")
		_check(not FileAccess.file_exists(SAVE + ".tmp"), "9. il pezzo scritto a metà si butta")
	_save.save()
	_check(_read(SAVE).player.inventory[1][0] == WOOD.resource_path and FileAccess.get_file_as_string(SAVE + ".bak") == main_was, "9. tornato lo spazio si salva")


## 10. Copie: `.bak` se manca il file, copia del giorno se sono rovinati tutti e due, partita nuova che salva di nuovo.
func _copies() -> void:
	_bag([AXE], 11)
	_save.save()
	_save.save()
	await _close()
	DirAccess.remove_absolute(SAVE)
	await _start()
	_check(_player.inventory.get_item_count(WOOD) == 11, "10. file sparito: si riparte dal .bak")
	_check(FileAccess.file_exists(SAVE + ".day.bak"), "10. la copia del giorno c'è")

	var day_was := FileAccess.get_file_as_string(SAVE + ".day.bak")
	_bag([AXE], 12)
	_save.save()
	_check(FileAccess.get_file_as_string(SAVE + ".day.bak") == day_was, "10. entro un giorno non si riscrive")
	_save.day_copy_age = 0.0
	_save.save()
	_save.day_copy_age = 86400.0
	_check(_read(SAVE + ".day.bak").player.inventory == _read(SAVE).player.inventory, "10. dopo un giorno sì")
	_bag([AXE], 13)
	_save.save()
	_save.save()
	_main.queue_free()
	await process_frame
	_write(SAVE, "{ tagliato a me")
	_write(SAVE + ".bak", "")
	await _start()
	_check(_player.inventory.get_item_count(WOOD) == 12, "10. file e .bak illeggibili: copia del giorno")
	_check(Array(DirAccess.get_files_at(DIR)).any(func(f: String) -> bool: return f.begins_with("character.2")), "10. quello illeggibile è tenuto da parte")

	# File di una versione più nuova: non si tocca, ma «Nuova partita» torna a salvare.
	await _close()
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with("character.2"):
			DirAccess.remove_absolute(DIR + f)
	var newer := JSON.stringify({"version": 99})
	_write(SAVE, newer)
	await _start()
	_save.save()
	_check(FileAccess.get_file_as_string(SAVE) == newer, "10. file di una versione più nuova: non si sovrascrive")
	_save.new_game()
	await process_frame
	await _ready_again()
	_check(_read(SAVE).version == _save.VERSION and _read(SAVE + ".day.bak").player.inventory == _read(SAVE).player.inventory, "10. partita nuova: si salva di nuovo, senza copie della vecchia")
	var kept := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.begins_with("character.2"))
	_check(kept.size() == 1 and FileAccess.get_file_as_string(DIR + kept[0]) == newer, "10. il file di prima è tenuto da parte")


## 10. Resta solo la copia del giorno: si riparte da lì, e «Nuova partita» la tiene da parte come farebbe col file.
func _day_copy_only() -> void:
	_bag([AXE], 14)
	_save.save()
	await _close()
	var text := FileAccess.get_file_as_string(SAVE)
	_only_day_copy(text)
	_check(_save.has_save(), "10. solo la copia del giorno: una partita c'è")
	await _start()
	_check(_player.inventory.get_item_count(WOOD) == 14, "10. e si riparte da lì (%d legna)" % _player.inventory.get_item_count(WOOD))
	_only_day_copy(text)
	_save.new_game()
	var kept := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.begins_with("character.2"))
	_check(kept.size() == 1 and FileAccess.get_file_as_string(DIR + kept[0]) == text, "10. partita nuova: la copia del giorno è tenuta da parte")
	await process_frame
	await _ready_again()


func _only_day_copy(text: String) -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	_write(SAVE + ".day.bak", text)


# --- aiuti ----------------------------------------------------------------

func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")   # la schermata di caricamento cerca current_scene
	await _ready_again()


## Aspetta scena e caricamento; il lupo della base sta fermo, o verrebbe a mordere durante le altre prove.
func _ready_again() -> void:
	while current_scene == null or not is_instance_valid(current_scene) or current_scene.is_queued_for_deletion():
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	await process_frame
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	if _main.map.has_node("Enemies"):
		for enemy in _main.map.get_node("Enemies").get_children():
			enemy.set_physics_process(false)
	await _frames(10)


## Uscita dalla mappa ed «Entra» in un'altra.
func _travel(where: String) -> void:
	_main._show_world_map(false)
	_main._on_place_entered(load(where))
	await _ready_again()


## Salva e chiude il gioco, come sul telefono.
func _close() -> void:
	_save.save()
	_main.queue_free()
	await process_frame


func _restart() -> void:
	await _close()
	await _start()


func _back() -> void:
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame


## Zaino con questi oggetti e `wood` legna.
func _bag(items: Array, wood := 0) -> void:
	_player.inventory.clear()
	for item: ItemData in items:
		_player.inventory.add_item(item)
	if wood > 0:
		_player.inventory.add_item(WOOD, wood)


## Zaino pieno di pelli tranne le prime caselle (`first`, un oggetto l'una) e le ultime `free`.
func _fill_bag(free: int, first: Array = []) -> void:
	_player.inventory.clear()
	for i in _player.inventory.slots.size() - free:
		_player.inventory.slots[i].item = first[i] if i < first.size() else HIDE
		_player.inventory.slots[i].quantity = 1 if i < first.size() else HIDE.max_stack
	_player.inventory.changed.emit()


func _items() -> int:
	return _player.inventory.slots.filter(func(slot: Inventory.Slot) -> bool: return not slot.is_empty()).size()


## Nodi risorsa intatti di un gruppo di Props (Trees, Rocks, Pickups).
func _nodes(group: String) -> Array[ResourceNode]:
	var out: Array[ResourceNode] = []
	for node in _main.map.get_node("Props/" + group).get_children():
		if node is ResourceNode and not node.is_queued_for_deletion() and (group != "Trees" or node.hits >= 4):
			out.append(node)
	return out


func _node_at(at: Vector3) -> ResourceNode:
	for node: ResourceNode in _main.map.get_node("Props").find_children("*", "ResourceNode", true, false):
		if not node.is_queued_for_deletion() and node.global_position.distance_to(at) < 0.05:
			return node
	return null


## Mette il PG accanto al primo nodo del gruppo che diventa il suo bersaglio, e lo restituisce.
func _stand_by(group: String) -> ResourceNode:
	for node in _nodes(group):
		_place(node.global_position + Vector3(0.6 if group == "Pickups" else 0.95, 0, 0))
		await _frames(12)
		if _player.target == node:
			return node
	_check(false, "nessun nodo raggiungibile in %s" % group)
	return null


## Tiene premuto Raccogli finché il gesto parte.
func _start_gesture() -> void:
	_player.gathering = true
	for i in 120:
		if _player._busy:
			return
		await physics_frame
	_check(false, "il gesto non è partito")


## Chiude la schermata della morte come farebbe il giocatore, e toglie lo scudo di chi si è appena rialzato.
func _leave_death() -> void:
	_hud.close_panels()
	_player.shield(0.0)


## Cadavere di prova: un corpo col suo Bottino, a portata del pulsante contestuale.
func _container(at: Vector3, items: Dictionary) -> Node3D:
	var body := Node3D.new()
	var loot: LootContainer = load("res://game/systems/inventory/loot_container.gd").new()
	loot.name = "Loot"
	body.add_child(loot)
	_main.map.add_child(body)
	body.global_position = _ground(at)
	body.add_to_group(LootContainer.GROUP)
	loot.fill(items)
	return body


## Aspetta che il gesto in corso finisca.
func _until_free() -> void:
	for i in 300:
		if _player.is_free():
			return
		await physics_frame
	_check(false, "il PG non torna libero")


## Un tocco breve su Raccogli o Attacco.
func _press(button: StringName) -> void:
	_player.set(button, true)
	await _frames(2)
	_player.set(button, false)


## Il joystick tenuto da una parte per qualche fotogramma.
func _run_to(way: StringName, frames: int) -> void:
	Input.action_press(way)
	await _frames(frames)
	Input.action_release(way)


func _touch(at: Vector2, down: bool, finger := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = down
	_send(event, at, finger)


func _drag(at: Vector2, by: Vector2, finger := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.relative = by
	_send(event, at, finger)


func _send(event: InputEvent, at: Vector2, finger: int) -> void:
	event.index = finger
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _place(at: Vector3) -> void:
	_player.global_position = _ground(at) + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _main.map.terrain.data.get_height(at), at.z)


func _read(file_path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(file_path))


func _write(file_path: String, text: String) -> void:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
