extends SceneTree
## Prova headless di Raccogli tenuto premuto (docs/gameplay.md → «Tenere premuto Raccogli»): cinque rami presi uno dopo
## l'altro, che cosa lo ferma (joystick, dito alzato, nemico che dà la caccia, zaino pieno, ostacolo, attrezzo debole), mai un
## secondo albero nella base, mai un contenitore, mai verso l'uscita della mappa; in una zona passa da un pino all'altro.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_gather_walk.gd
## Deve dare `GATHER WALK ok`. Scrive su un file di prova, mai sul salvataggio vero.

const SAVE := "user://test_gather_walk/character.json"
const BRANCH := "res://game/world/pickup/pickup_branch.tscn"
const STONE := "res://game/world/pickup/pickup_stone.tscn"
const TREE := "res://game/world/tree_pine/tree_pine.tscn"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _at: Vector3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	await _ready_map()
	await _five_branches()
	await _joystick()
	await _let_go()
	await _hunter()
	await _full_bag()
	await _blocked()
	await _by_a_container()
	await _edge()
	await _one_tree_in_the_base()
	_rings()
	_main._show_world_map(false)
	_main._on_place_entered(load("res://data/places/place_pine_forest.tres"))
	await _ready_map()
	_check(not _main.map.persistent, "nel bosco di pini")
	await _trees_in_a_zone()
	print("GATHER WALK ok" if _fails == 0 else "GATHER WALK %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Il filo dell'anello di raccolta gira attorno a quello che si vede, non alla collisione, larga perché il dito trovi le cose piccole.
func _rings() -> void:
	for plant: String in ["pickup_fiber", "pickup_berry_bush", "pickup_branch", "pickup_stone"]:
		var node: Node3D = load("res://game/world/pickup/%s.tscn" % plant).instantiate()
		_main.map.add_child(node)
		var wire: float = load("res://game/systems/combat/target_ring.gd").diameter_of_model(node) * 0.43
		_check(wire > 0.3 and wire < 0.8, "%s: anello di %.2f m di raggio" % [plant, wire])
		node.free()


func _five_branches() -> void:
	var branches := await _lay(BRANCH, [Vector3(0.9, 0, 0), Vector3(3.5, 0, 1), Vector3(5.5, 0, -2), Vector3(2, 0, -4), Vector3(-2.5, 0, -3)])
	_player.gathering = true
	var ring_ahead := false
	for i in 900:
		await physics_frame
		var next: Node3D = _player._next
		if next and _player._gather_ring.visible and _flat(_player._gather_ring.global_position - next.global_position) < 0.05:
			ring_ahead = true
		if branches.all(_gone):
			break
	_check(branches.all(_gone), "5 rami entro 6 m: presi tutti tenendo premuto (%d rimasti)" % branches.filter(func(b: Variant) -> bool: return not _gone(b)).size())
	_check(ring_ahead, "l'anello di raccolta è sul prossimo mentre ci va")
	await _frames(70)
	_check(_player.is_free() and _speed() < 0.1 and not _player._gather_ring.visible, "finiti i rami sta fermo, libero, senza anello")
	# Lo stesso genere: un sasso lontano non lo attira.
	var mixed := await _lay(BRANCH, [Vector3(0.9, 0, 0)]) + await _lay(STONE, [Vector3(4, 0, 0)], false)
	await _press_until(func() -> bool: return _gone(mixed[0]))
	await _frames(150)
	_check(not _gone(mixed[1]) and _speed() < 0.1, "partito da un ramo non cammina verso un sasso")
	_player.gathering = false


func _joystick() -> void:
	var branches := await _lay(BRANCH, [Vector3(0.9, 0, 0), Vector3(5, 0, 0)])
	await _press_until(func() -> bool: return _player._next != null)
	Input.action_press(&"move_up")
	await _frames(6)
	Input.action_release(&"move_up")
	await _frames(120)
	_check(_player._next == null and _speed() < 0.1 and not _gone(branches[1]), "il joystick lo ferma, e non riparte da solo")
	_player.gathering = false
	await _frames(2)
	_player.global_position = _ground(_at + Vector3(4.2, 0, 0))
	await _frames(5)
	_player.gathering = true
	await _frames(60)
	_player.gathering = false
	_check(_gone(branches[1]), "una pressione nuova raccoglie di nuovo")


func _let_go() -> void:
	var branches := await _lay(BRANCH, [Vector3(0.9, 0, 0), Vector3(5, 0, 0)])
	await _press_until(func() -> bool: return _player._next != null)
	await _frames(10)
	_player.gathering = false
	await _frames(20)
	_check(_speed() < 0.1 and not _gone(branches[1]) and not _player._gather_ring.visible, "lasciato il pulsante si ferma")


func _hunter() -> void:
	var branches := await _lay(BRANCH, [Vector3(0.9, 0, 0), Vector3(5, 0, 0)])
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	wolf.process_mode = Node.PROCESS_MODE_DISABLED   # basta che ci sia
	_main.map.add_child(wolf)
	wolf.global_position = _ground(_at + Vector3(0, 0, 8.5))
	await _press_until(func() -> bool: return _player._next != null)
	_check(_player._next != null, "un lupo che non l'ha visto non lo ferma")
	await _frames(8)
	wolf.state = 1                     # Enemy.State.CHASE
	await _frames(90)
	_check(_player._next == null and _speed() < 0.1 and not _gone(branches[1]), "un nemico che gli dà la caccia a meno di 10 m sì")
	wolf.free()
	await _frames(60)
	_check(_speed() < 0.1 and not _gone(branches[1]), "sparito lui, serve una pressione nuova")
	_player.gathering = false


func _full_bag() -> void:
	var branches := await _lay(BRANCH, [Vector3(0.9, 0, 0), Vector3(5, 0, 0)])
	var wood: Resource = branches[0].drop
	for slot in _player.inventory.slots:
		slot.item = wood
		slot.quantity = wood.max_stack
	_player.inventory.slots[0].quantity -= branches[0].drop_per_hit
	await _press_until(func() -> bool: return _gone(branches[0]))
	await _frames(150)
	_check(_gone(branches[0]) and not _gone(branches[1]) and _speed() < 0.1 and _flat(_player.global_position - _at) < 1.0, "zaino pieno: non si muove")
	_player.gathering = false
	_player.inventory.clear()


func _blocked() -> void:
	var branches := await _lay(BRANCH, [Vector3(0.9, 0, 0), Vector3(5, 0, 0)])
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 4.0, 14.0)
	wall.add_child(shape)
	_main.map.add_child(wall)
	wall.global_position = _at + Vector3(2.5, 0, 0)
	await _press_until(func() -> bool: return _player._next != null)
	await _frames(120)
	_check(_player._next == null and _speed() < 0.1 and not _gone(branches[1]), "contro un muro rinuncia dopo mezzo secondo")
	_player.gathering = false
	wall.free()


## Passando accanto a un baule, a un cadavere o a una stazione non li apre.
func _by_a_container() -> void:
	var branches := await _lay(BRANCH, [Vector3(0.9, 0, 0), Vector3(5, 0, 0)])
	var body := Node3D.new()
	var loot: Node = load("res://game/systems/inventory/loot_container.gd").new()
	loot.name = "Loot"
	body.add_child(loot)
	_main.map.add_child(body)
	body.global_position = _ground(_at + Vector3(2.6, 0, 0.8))
	body.add_to_group(&"containers")
	loot.fill({load("res://data/items/resources/res_hide_wolf.tres"): 1})
	var opened := [0]
	var count := func(_loot: Node) -> void: opened[0] += 1
	_player.container_opened.connect(count)
	await _press_until(func() -> bool: return _gone(branches[1]))
	_player.gathering = false
	_check(_gone(branches[1]) and opened[0] == 0, "un contenitore sulla strada non si apre")
	_player.container_opened.disconnect(count)
	body.free()


## Vicino al bordo prende solo quello che sta ben dentro l'uscita.
func _edge() -> void:
	var edge: Node3D = _main.map.get_node("MapEdge")
	var x: float = edge.exit_at - 9.0
	var branches := await _lay(BRANCH, [Vector3(0.9, 0, 0), Vector3(4.5, 0, 0), Vector3(8.0, 0, 0)], true, Vector3(x, 0, 0))
	_player.gathering = true
	var farthest := 0.0
	for i in 400:
		await physics_frame
		farthest = maxf(farthest, absf(_player.global_position.x))
	_player.gathering = false
	_check(_gone(branches[1]) and not _gone(branches[2]), "al bordo: prende quello dentro, non quello verso l'uscita")
	_check(farthest < edge.exit_at - 2.0 and not _main._world_map, "e non arriva mai all'uscita (%.1f m su %.1f)" % [farthest, edge.exit_at])


## Nella base niente ricresce: cade solo l'albero toccato, anche con un altro a portata di mano.
func _one_tree_in_the_base() -> void:
	_player.inventory.clear()
	_player.inventory.add_item(load("res://data/items/tools/tool_axe_base.tres"))
	for gap: float in [4.0, 1.7]:
		var trees := await _lay(TREE, [Vector3(1.0, 0, 0), Vector3(1.0, 0, gap)])
		var full: int = trees[1].hits
		await _press_until(func() -> bool: return _gone(trees[0]))
		await _frames(260)
		_check(_gone(trees[0]) and not _gone(trees[1]) and trees[1].hits == full and _speed() < 0.1 and _player.is_free(),
				"nella base il secondo albero a %.1f m non si tocca" % gap)
		_player.gathering = false
	var trees := await _lay(TREE, [Vector3(1.0, 0, 0)]) + await _lay(BRANCH, [Vector3(-0.9, 0, 0)], false)
	_player.inventory.add_item(load("res://data/items/resources/res_wood_base.tres"))
	_player.global_position = _ground(_at + Vector3(-0.3, 0, 0))
	await _press_until(func() -> bool: return _gone(trees[1]))
	await _frames(150)
	_check(_gone(trees[1]) and trees[0].hits == trees[0].get_script().new().hits, "né quello accanto a un ramo appena raccolto")
	_player.gathering = false
	await _frames(3)
	_player.global_position = _ground(_at)
	await _frames(10)
	await _press_until(func() -> bool: return _gone(trees[0]))
	_check(_gone(trees[0]), "con una pressione nuova sì")
	_player.gathering = false


func _trees_in_a_zone() -> void:
	_player.inventory.clear()
	_player.inventory.add_item(load("res://data/items/tools/tool_axe_base.tres"))
	var trees := await _lay(TREE, [Vector3(1.0, 0, 0), Vector3(1.0, 0, 5.0), Vector3(5.0, 0, 5.0)], true, Vector3.ZERO)
	trees[2].tier = 9                  # troppo duro
	await _press_until(func() -> bool: return _gone(trees[1]), 1500)
	_check(_gone(trees[0]) and _gone(trees[1]), "in una zona passa da un pino all'altro")
	await _frames(240)
	_check(not _main.map.persistent and not _gone(trees[2]) and _speed() < 0.1 and _player.is_free(), "ma non verso uno troppo duro per l'accetta")
	_player.gathering = false


# --- aiuti ----------------------------------------------------------------

## Aspetta mappa e caricamento, poi la svuota: restano terreno e bordo, e il PG in un punto aperto.
func _ready_map() -> void:
	await process_frame
	while _player.process_mode == Node.PROCESS_MODE_DISABLED or _main._world_map:
		await process_frame
	await _frames(10)
	for body in get_nodes_in_group(&"containers"):
		body.remove_from_group(&"containers")
	if _main.map.persistent:
		get_first_node_in_group(&"base_plot").decor.clear()      # i manichini, tolti da `_lay`, sono arredi della base


## Toglie i nodi che ci sono (se `clean`), mette il PG in `at` e i nodi nuovi a quelle distanze da lui.
func _lay(scene: String, offsets: Array, clean := true, at := Vector3(0, 0, -14)) -> Array:
	_player.gathering = false
	if clean:
		for body in get_nodes_in_group(&"targets"):   # i nemici della mappa verrebbero a mordere
			body.queue_free()
		_player.health.reset()
		for i in 300:
			if _player.is_free():
				break
			await physics_frame
		for node in _main.map.find_children("*", "StaticBody3D", true, false):
			if is_instance_valid(node) and (&"drop_per_hit" in node or node.get_parent().name in [&"Landmarks", &"Decor"]):       # il tronco gigante e quelli sparsi a caso chiudono la strada
				node.free()
		_at = at
		_player.global_position = _ground(at) + Vector3.UP * 0.05
		_player.velocity = Vector3.ZERO
	var out := []
	for offset: Vector3 in offsets:
		var node: Node3D = load(scene).instantiate()
		_main.map.get_node("Props").add_child(node)
		node.global_position = _ground(_at + offset)
		out.append(node)
	await _frames(12)
	return out


## Tiene premuto Raccogli finché `done`, e lo lascia premuto.
func _press_until(done: Callable, most := 600) -> void:
	_player.gathering = true
	for i in most:
		if done.call():
			return
		await physics_frame


static func _gone(node: Variant) -> bool:
	return not is_instance_valid(node) or node.is_queued_for_deletion()


func _speed() -> float:
	return _flat(_player.velocity)


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _main.map.terrain.data.get_height(at), at.z)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
