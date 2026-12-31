extends SceneTree
## Prova headless del mondo che reagisce (docs/world.md → «Segni a terra», «Segni addosso», «Manto a terra», «Luoghi memorabili»,
## «Come finiscono i nemici»): l'erba si toglie da sotto un pavimento e ricresce uguale; camminando restano le orme e nel tumulo no;
## nella bufera il PG si imbianca e accanto al fuoco si asciuga; un non morto lascia il mucchietto e una bestia il corpo, anche dal
## salvataggio, e svuotati spariscono; chi ha addosso qualcosa di raro luccica finché non lo si apre; un cespuglio di bacche raccolto
## resta spoglio e le bacche passano per la mano; ogni terra ha il suo luogo e dentro lo scafo della nave non cresce niente; una
## raffica scrolla gli alberi, uno schianto alza i corvi, di notte sui tesori arde il fuoco azzurro.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_living_world.gd
## Esce con 0 se tutto passa (riga finale `LIVING ok`), 1 altrimenti.

const SAVE := "user://test_living_world/character.json"
const FLOOR: Resource = preload("res://data/build/build_floor_wood.tres")
const PLACES := {"stone_field": "BrokenColossus", "pine_forest": "FallenGiant", "rock_gorge": "GiantBones", "iron_peaks": "IceShip"}
const ROW := 20                 ## numeri per istanza nel MultiMesh: 12 di posizione, 4 di colore, 4 suoi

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
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	await _loaded()

	await _cover()
	await _steps()
	await _weather()
	await _endings()
	await _hand()
	await _air()
	for id: String in PLACES:
		await _landmark(id)
	_main.map.free()
	_main._load_place(load("res://data/places/place_barrow_hunter.tres"))
	await _loaded()
	_check(not _main.map.has_node("GroundMarks") and not _main.map.has_node("GroundCover"), "nel tumulo né segni né manto")

	print("LIVING ok" if _fails == 0 else "LIVING %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _cover() -> void:
	var plot: Node3D = _main.map.get_node("BasePlot")
	var cell := Vector2i(-1, -1)
	var before := 0
	for x in range(0, 12):
		for z in range(0, 12):
			var n := await _growing(plot.footprint(Vector2i(x, z)))
			if n > before and plot.check(FLOOR, Vector2i(x, z)) == "":
				before = n
				cell = Vector2i(x, z)
	_check(before > 5, "nella base cresce l'erba (%d ciuffi nella casella %s)" % [before, cell])
	plot.place(FLOOR, cell)
	_check(await _growing(plot.footprint(cell)) == 0, "sotto un pavimento non cresce niente")
	plot.remove(cell)
	_check(await _growing(plot.footprint(cell)) == before, "tolto il pavimento ricresce uguale")


func _steps() -> void:
	var marks: Node = _main.map.get_node("GroundMarks")
	root.get_node("Seasons").show_snow(0.0)
	marks._marks.clear()
	await _walk(40)
	_check(marks._marks.is_empty(), "senza neve niente orme")
	_check(marks._trod.count(255) < marks._trod.size(), "l'erba dove passa si schiaccia")
	root.get_node("Seasons").show_snow(0.6)
	await _walk(90)
	var prints := 0
	for tile: Array in marks._marks.values():
		prints += tile.size()
	_check(prints >= 3, "nella neve restano le orme (%d)" % prints)


func _weather() -> void:
	var worn: Node = _player.get_node("Weathering")
	var sky: Node = _main.map.get_node("Ambience")
	sky.set_atmosphere(load("res://data/world/light/blizzard.tres"))
	_away_from_fire()
	await _frames(60 * 12)
	_check(worn.snow > 0.1, "nella bufera si imbianca (%.2f)" % worn.snow)
	_player.global_position = get_first_node_in_group(&"hearth").global_position + Vector3(1.6, 0.3, 0.0)
	await _frames(60 * 6)
	_check(worn.snow < 0.02, "accanto al fuoco si asciuga (%.2f)" % worn.snow)
	sky.set_atmosphere(load("res://data/world/light/overcast.tres"))


func _endings() -> void:
	_player.health.invulnerable = true
	var pile: Node3D = await _kill("draugr")
	_check(pile.has_node("Remains") and not pile.get_node("Model").visible, "il draugr si sgretola e lascia il mucchietto")
	var body: Node3D = await _kill("wolf")
	_check(not body.has_node("Remains") and body.get_node("Model").visible, "il lupo resta dove è caduto")
	var again: Node3D = _spawn("draugr")
	again.restore_corpse(pile.save_state())
	_check(again.has_node("Remains") and not again.get_node("Model").visible, "dal salvataggio il mucchietto c'è subito")
	_check(not pile.has_node("Motes") and not body.has_node("Motes"), "roba comune: niente faville")
	var rich: Node3D = await _kill("draugr_frost", load("res://data/items/resources/res_frost_base.tres"))
	_check(rich.has_node("Motes") and rich.get_node("Motes").emitting, "chi ha addosso qualcosa di raro luccica")
	rich.get_node("Loot").open()
	await _frames(200)
	_check(not rich.has_node("Motes"), "guardato dentro, smette")
	rich.queue_free()
	for enemy: Node3D in [pile, body, again]:
		enemy._vanish()
	await _frames(60 * 3)
	_check(not is_instance_valid(pile) and not is_instance_valid(body) and not is_instance_valid(again), "svuotati si disfano e spariscono")


func _hand() -> void:
	var bush: Node3D = load("res://game/world/pickup/pickup_berry_bush.tscn").instantiate()
	_main.map.get_node("Props/Pickups").add_child(bush)
	bush.global_position = _player.global_position + Vector3(0.9, 0.0, 0.0)
	var at := bush.global_position
	var stumps := get_nodes_in_group(&"stump").size()
	await _frames(10)
	_player.gathering = true
	for i in 200:
		await process_frame
		if not is_instance_valid(bush) or bush.is_queued_for_deletion():
			break
	_player.gathering = false
	await _frames(3)
	var bare: Array = get_nodes_in_group(&"stump").filter(func(s: Node3D) -> bool: return s.global_position.distance_to(at) < 0.1)
	_check(bare.size() == 1 and get_nodes_in_group(&"stump").size() == stumps + 1 and not bare[0].find_child("berries").visible
			and bare[0].find_child("leaves").visible, "il cespuglio raccolto resta, senza bacche")
	var held := _player.find_children("*", "Handful", true, false)
	_check(held.size() == 1 and held[0].find_child("berries", true, false).visible and not held[0].find_child("leaves", true, false).visible, "le bacche sono nella mano")
	await _frames(60)
	_check(_player.find_children("*", "Handful", true, false).is_empty(), "e poi nella borsa")


func _air() -> void:
	var sky: Node = _main.map.get_node("Ambience")
	var wind: Node = sky.get_node("Wind")
	var dice: RandomNumberGenerator = load("res://game/world/marks/flurry.gd").dice
	var here := _player.global_position
	var tree: Node3D = load("res://game/world/tree_fir/tree_fir.tscn").instantiate()
	_main.map.add_child(tree)
	tree.global_position = here + Vector3(4.0, 0.0, 0.0)
	root.get_node("Seasons").show_snow(0.8)
	await _frames(30)
	var before := dice.state
	wind._test_gust = 1.0
	await _frames(60 * 4)
	_check(dice.state != before, "la raffica scrolla la neve dagli alberi vicini")
	wind._test_gust = 0.0
	root.get_node("Seasons").show_snow(0.0)

	var crows: Array[Node3D] = []
	for away: float in [12.0, 40.0]:
		var crow: Node3D = load("res://game/world/crow/crow.tscn").instantiate()
		_main.map.add_child(crow)
		crow.perch_at(here + Vector3(away, 0.0, 0.0), 0.0)
		crows.append(crow)
	while tree.hits > 0:
		tree.hit(here)
	await _frames(60 * 2 + 40)     # la chioma tocca terra a 2 secondi (Felling.CRASH)
	_check(crows[0].state != 1 and crows[1].state == 1, "allo schianto si alza il corvo vicino, non quello lontano")

	var chest: Node3D = load("res://game/world/ruins/ruin_chest.tscn").instantiate()
	_main.map.add_child(chest)
	chest.global_position = here + Vector3(-3.0, 0.0, 0.0)
	chest.dress(2)                 # ChestLoot.Kind.GOOD
	chest.fill({load("res://data/items/resources/res_nail_iron_base.tres"): 3})
	var fires := chest.get_children().filter(func(n: Node) -> bool: return n.get_script() == load("res://game/world/fire/grave_fire.gd"))
	_check(fires.size() == 1, "sul baule buono c'è il fuoco azzurro")
	await _frames(60 * 2)
	_check(not fires[0].visible, "di giorno non si vede")
	sky.set_atmosphere(load("res://data/world/light/night.tres"))
	await _frames(60 * 5)
	_check(fires[0].visible and fires[0]._level > 0.95, "di notte arde (%.2f)" % fires[0]._level)
	chest.get_node("Loot").open()
	await _frames(60 * 5)
	_check(not fires[0].visible, "aperto il baule si spegne")
	sky.set_atmosphere(load("res://data/world/light/overcast.tres"))
	for node: Node3D in [chest, crows[0], crows[1]]:
		node.queue_free()
	await process_frame


func _landmark(id: String) -> void:
	_main.map.free()   # come nel gioco: due terreni insieme dividono il materiale e il motore può cadere
	_main._load_place(load("res://data/places/place_%s.tres" % id))
	await _loaded()
	var mark := _main.map.get_node("Props/Landmarks").get_node_or_null(PLACES[id]) as Node3D
	_check(mark != null, "%s: c'è %s" % [id, PLACES[id]])
	var heights: Image = _main.map.get_node("Ambience/Wind")._mist_look.get_shader_parameter(&"ground").get_image()
	var off := 0.0
	for p in [Vector2i(60, 30), Vector2i(40, 70), Vector2i(75, 50)]:
		off = maxf(off, absf(heights.get_pixelv(p).r - _main.map.terrain.data.get_height(Vector3(p.x - 47.5, 0.0, p.y - 47.5))))
	_check(off < 0.01, "%s: i veli d'aria conoscono il suolo (scarto %.3f m)" % [id, off])
	if mark and mark.has_meta(&"bare"):
		var r: float = mark.get_meta(&"bare") - 0.5
		_check(await _growing(Rect2(mark.global_position.x, mark.global_position.z, 0.0, 0.0).grow(r)) == 0, "%s: dentro non cresce niente" % id)


## Quante piante e sassolini del manto stanno in quel rettangolo.
func _growing(area: Rect2) -> int:
	var cover: Node3D = _main.map.get_node("GroundCover")
	while cover._task >= 0:
		await process_frame
	await process_frame
	var n := 0
	for node: MultiMeshInstance3D in cover.get_children():
		var rows := node.multimesh.buffer
		for i in range(0, rows.size(), ROW):
			if area.has_point(Vector2(rows[i + 3], rows[i + 11])):
				n += 1
	return n


func _spawn(kind: String) -> Node3D:
	var enemy: Node3D = load("res://game/world/enemies/%s.tscn" % kind).instantiate()
	_main.map.get_node("Enemies").add_child(enemy)
	enemy.global_position = _player.global_position + Vector3(3.0, 0.0, 0.0)
	return enemy


## `carries` = quello che ha addosso di sicuro, invece che a sorte.
func _kill(kind: String, carries: ItemData = null) -> Node3D:
	var enemy := _spawn(kind)
	if carries:
		var sure: Dictionary[ItemData, float] = {carries: 1.0}
		enemy.data = enemy.data.duplicate()
		enemy.data.chance_drops = sure
	await _frames(20)
	enemy.health.damage(9999.0, _player.global_position, _player)
	await _frames(60 * 5)
	return enemy


func _away_from_fire() -> void:
	var fire: Vector3 = get_first_node_in_group(&"hearth").global_position
	var at := fire + (Vector3.ZERO - fire).normalized() * 9.0 if fire.length() > 1.0 else fire + Vector3(9.0, 0.0, 0.0)
	_player.global_position = Vector3(at.x, _main.map.terrain.data.get_height(at) + 0.1, at.z)


func _walk(frames: int) -> void:
	Input.action_press(&"move_down")
	await _frames(frames)
	Input.action_release(&"move_down")
	await _frames(10)


func _loaded() -> void:
	await process_frame
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
