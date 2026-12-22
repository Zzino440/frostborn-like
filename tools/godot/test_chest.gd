extends SceneTree
## Prova headless dei bauli della base (docs/gameplay.md → «Bauli»): piazzamento solo su pavimento, al massimo 4,
## verso, deposita e prendi, smantella solo vuoto, pavimento sotto un baule bloccato, il PG lo trova come contenitore,
## salvataggio e rilettura, morte del PG col baule intatto. Salvataggio in un file temporaneo (user://test_chest/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_chest.gd
## Esce con 0 se tutto passa (riga finale `CHEST ok`), 1 altrimenti.

const SAVE := "user://test_chest/character.json"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")
const CHEST: Resource = preload("res://data/build/build_chest_wood.tres")
const CHEST_ITEM: ItemData = preload("res://data/items/build/build_chest_wood.tres")
const FLOOR: Resource = preload("res://data/build/build_floor_wood.tres")

## Niente nomi di classe del gioco: con --script si compilano prima degli autoload (SaveGame).
const SPOT_CHEST := 2

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	await _start()
	var plot: Node3D = _main.map.get_node("BasePlot")
	# La casa parte in rovina (BasePlot.starter_layout): qui serve intera
	plot.place(load("res://data/build/build_floor_wood.tres"), Vector2i(6, 8))
	for edge: Vector3i in [Vector3i(6, 9, 0), Vector3i(7, 7, 1), Vector3i(7, 8, 1)]:
		plot.place(load("res://data/build/build_wall_wood.tres"), edge)
	_check(CHEST in plot.pieces, "il baule è tra i pezzi del recinto")

	# 1. Piazzamento: serve un pavimento, uno per casella, al massimo 4
	var a := Vector3i(5, 7, SPOT_CHEST)
	_check(plot.check(CHEST, Vector3i(0, 0, SPOT_CHEST)) == "Serve un pavimento", "senza pavimento: rifiutato")
	_check(plot.check(CHEST, a) == "", "sul pavimento della casetta: si può (%s)" % plot.check(CHEST, a))
	plot.place(CHEST, a, 1)
	var chest: Node3D = plot.node_at(a)
	_check(chest != null and plot.check(CHEST, a) == "Occupato", "piazzato, la casella è occupata")
	var fwd: Vector3 = chest.global_transform.basis.z
	_check(fwd.is_equal_approx(Vector3(1, 0, 0)), "verso 1 = un quarto di giro (davanti %s)" % fwd)
	for c in [Vector2i(6, 7), Vector2i(5, 8), Vector2i(6, 8)]:
		plot.place(CHEST, Vector3i(c.x, c.y, SPOT_CHEST))
	plot.place(FLOOR, Vector2i(7, 7))
	_check(plot.check(CHEST, Vector3i(7, 7, SPOT_CHEST)) == "Massimo 4 bauli", "il quinto: rifiutato")
	_check(plot.piece_at(plot.cell_transform(Vector2i(5, 7)).origin) == a, "toccando la casella si sceglie il baule, non il pavimento")

	# 2. Contenitore: 20 caselle, il PG lo trova; il fantasma no
	var loot: Node = chest.get_node("Loot")
	_check(loot.inventory.slots.size() == 20, "20 caselle (%d)" % loot.inventory.slots.size())
	_place(chest.global_position + Vector3(0.0, 0.0, 1.2))
	await _frames(5)
	_check(_player.container != null and _player.container.get_parent() in plot.chests.values(),
			"il PG vicino ai bauli ne ha uno come contenitore")
	var ghost: Node3D = CHEST.scene.instantiate()
	ghost.collision_layer = 0
	plot.add_child(ghost)
	_check(not ghost.is_in_group(&"containers"), "il fantasma della Costruzione non è un contenitore")
	ghost.free()

	# 3. Deposita e prendi
	_player.inventory.clear()
	_player.inventory.add_item(STONE, 7)
	_player.inventory.add_item(WOOD, 30)
	_check(loot.put(0, _player) == 7 and loot.inventory.get_item_count(STONE) == 7
			and _player.inventory.get_item_count(STONE) == 0, "deposita una casella")
	loot.put_all(_player)
	_check(loot.inventory.get_item_count(WOOD) == 30 and _player.inventory.get_item_count(WOOD) == 0, "Deposita tutto")
	_check(loot.take(0, _player) == 7 and _player.inventory.get_item_count(STONE) == 7, "prende una casella")

	# 3b. Pannello Zaino | Baule: zaino toccabile, Deposita tutto, coperchio
	var panel: Control = _main.get_node("Hud/Root/LootPanel")
	_main.get_node("Hud")._open_loot(loot)
	await _frames(2)
	var creaked := _sounds(chest, chest.open_sound) == 1   # subito: a suono finito il suo player sparisce
	var shown: int = panel._slots.filter(func(s: Control) -> bool: return s.visible).size()
	_check(panel.visible and panel.get_node("%LootTitle").text == "Baule" and shown == 20
			and panel.get_node("%PutAll").visible, "pannello del baule: titolo, 20 caselle, Deposita tutto")
	var bag_i := -1
	for i in _player.inventory.slots.size():
		if _player.inventory.slots[i].item == STONE:
			bag_i = i
	panel._tap(panel.BAG + bag_i)
	panel._tap(panel.BAG + bag_i)
	_check(_player.inventory.get_item_count(STONE) == 0 and loot.inventory.get_item_count(STONE) == 7,
			"doppio tocco su una casella dello zaino: deposita")
	_check(panel._can_drop_on_loot(Vector2.ZERO, panel.BAG + bag_i) == false, "casella vuota dello zaino: non si trascina")
	_player.inventory.add_item(STONE, 2)
	panel._put_all()
	_check(_player.inventory.get_item_count(STONE) == 0 and loot.inventory.get_item_count(STONE) == 9, "Deposita tutto dal pannello")
	await _frames(40)
	var lid: Node3D = chest.lid
	_check(lid.rotation.x < -1.0, "coperchio aperto (%.2f)" % lid.rotation.x)
	_check(creaked, "suono d'apertura sul bus SFX")
	panel._take_all()
	await _frames(2)
	_check(loot.is_empty() and panel.visible, "baule svuotato con Prendi tutto: il pannello resta aperto")
	loot.put_all(_player)                     # di nuovo dentro: 30 legno e 9 pietra
	panel.hide()
	_check(_sounds(chest, chest.close_sound) == 1, "suono di chiusura sul bus SFX")   # subito: 0,5 s e il player sparisce
	await _frames(40)
	_check(absf(lid.rotation.x) < 0.01, "chiuso il pannello, coperchio chiuso")

	# 4. Smantella: solo vuoto; il pavimento sotto un baule no
	_check(plot.removal_block(a) == "Svuota il baule", "baule pieno: non si smantella")
	_check(plot.removal_block(Vector2i(6, 7)) == "C'è un baule", "pavimento sotto un baule: non si smantella")
	var b := Vector3i(6, 8, SPOT_CHEST)
	_check(plot.removal_block(b) == "" and plot.refund(b).get(CHEST_ITEM, 0) == 1, "baule vuoto: si smantella, torna il baule")
	plot.remove(b)
	await process_frame
	_check(not plot.chests.has(b) and plot.removal_block(Vector2i(6, 8)) == "", "smantellato, il pavimento torna libero")

	# 5. Salvataggio: contenuto e verso restano
	save_game.save()
	await _restart()
	plot = _main.map.get_node("BasePlot")
	chest = plot.node_at(a)
	_check(chest != null and plot.chests.size() == 3, "riletti 3 bauli (%d)" % plot.chests.size())
	if chest:
		loot = chest.get_node("Loot")
		_check(loot.inventory.get_item_count(WOOD) == 30 and loot.inventory.get_item_count(STONE) == 9,
				"contenuto riletto (legno %d)" % loot.inventory.get_item_count(WOOD))
		_check(int(chest.get_meta(&"turn")) == 1 and chest.global_transform.basis.z.is_equal_approx(Vector3(1, 0, 0)),
				"verso riletto")

	# 6. Morte del PG: lo zaino si perde, il baule no
	_player.inventory.add_item(STONE, 3)
	_player.health.damage(1000.0)
	await _frames(5)
	_check(_player.inventory.get_item_count(STONE) == 0, "morto: zaino vuoto")
	_check(chest != null and chest.get_node("Loot").inventory.get_item_count(WOOD) == 30, "il baule ha ancora tutto")

	print("CHEST ok" if _fails == 0 else "CHEST %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")   # come il gioco: la schermata di caricamento cerca current_scene
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:   # schermata di caricamento: PG fuori dalla fisica
		await process_frame
	await _frames(10)


func _restart() -> void:
	_main.queue_free()
	await process_frame
	await _start()


func _place(at: Vector3) -> void:
	var height: float = _main.map.terrain.data.get_height(at)
	_player.global_position = Vector3(at.x, height + 0.1, at.z)
	_player.velocity = Vector3.ZERO


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1


## Player del coperchio partiti col suono dato (in headless non finiscono, quindi restano figli del baule).
func _sounds(chest: Node, stream: AudioStream) -> int:
	return chest.get_children().filter(func(n: Node) -> bool:
		return n is AudioStreamPlayer3D and n.stream == stream and n.bus == &"SFX" and stream != null).size()
