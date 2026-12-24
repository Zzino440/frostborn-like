extends SceneTree
## Prova headless del passo al chiuso (docs/dungeon.md → «Muoversi»): in ogni stanza dei tumuli e delle cripte il PG va lungo ogni muro
## col joystick piegato verso la roccia e gira attorno a ogni sporgenza e a ogni ingombro. Dice dove si pianta e quanto passo perde.
## Uso: timeout 170 godot --headless --path . --script tools/godot/test_walk.gd [-- --all]     (--all = anche i tratti solo lenti)

const PLACES := {"hunter": [1, 2], "smith": [3], "frost": [4], "nameless": [5]}       ## tumulo → semi
const BLOCKS := "PplBDCt123$b~mic"
const LEAN := deg_to_rad(40.0)       ## quanto il joystick è piegato verso il muro
const STEP := 1.0 / 60.0

var _bad := 0
var _player
var _all := false
var _ratios: Array[float] = []
var _slow: Array[String] = []
var _stuck: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	_all = "--all" in OS.get_cmdline_user_args()
	root.get_node("SaveGame").enabled = false
	var world := Node3D.new()
	root.add_child(world)
	_player = load("res://game/player/player.tscn").instantiate()
	world.add_child(_player)
	_player.set_physics_process(false)
	await process_frame
	var plans: Array[String] = []
	for file in DirAccess.get_files_at("res://game/world/barrow/rooms"):
		if file.ends_with(".tscn"):
			plans.append("res://game/world/barrow/rooms/" + file)
	plans.append("res://game/world/crypt/crypt_vault.tscn")
	for place: String in PLACES:
		load("res://game/world/barrow/barrow_kit.gd").dress(load("res://data/barrows/barrow_%s.tres" % place))
		for seed_value: int in PLACES[place]:
			for plan in plans:
				await _room(world, plan, place, seed_value)
	_ratios.sort()
	_check(_stuck.is_empty(), "non si pianta mai: %d tratti, %d fermi" % [_ratios.size(), _stuck.size()])
	for what in _stuck:
		print("       ", what)
	var tenth := _ratios[_ratios.size() / 10]
	_check(tenth > 0.7, "lungo i muri tiene il passo: metà dei tratti sopra il %d%%, uno su dieci sotto il %d%%" % [_ratios[_ratios.size() / 2] * 100.0, tenth * 100.0])
	if _all:
		for what in _slow:
			print("       lento: ", what)
	print("WALK ok" if _bad == 0 else "WALK NO: %d" % _bad)
	quit(1 if _bad else 0)


func _room(world: Node3D, plan: String, place: String, seed_value: int) -> void:
	var room = load(plan).instantiate()
	world.add_child(room)
	room.build(seed_value, seed_value % 2 == 0)
	await physics_frame
	await physics_frame
	var called := "%s %s %d" % [plan.get_file().get_basename(), place, seed_value]
	for cell: Vector2i in room.cells:
		if not _open(room, cell):
			continue
		for along: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := cell + along
			if not _open(room, next):
				continue
			for side: Vector2i in [Vector2i(along.y, along.x), -Vector2i(along.y, along.x)]:
				if not room.is_solid(cell + side):
					continue
				var from: Vector3 = room.wall_at(cell, side) * Vector3(0.0, 0.0, 0.34 - (room.PROUD if room._craggy.has(Vector4i(cell.x, cell.y, side.x, side.y)) else 0.0))
				var to: Vector3 = room.at(next)
				if room.is_solid(next + side) and _open(room, next + along):       # in fondo c'è ancora strada: un angolo lo ferma e va bene
					var a := Vector3(along.x, 0.0, along.y)
					_walk(called, "muro", cell, next, from, a * cos(LEAN) + Vector3(side.x, 0.0, side.y) * sin(LEAN), a, 2.0, 2.0 / _player.speed)
				elif _open(room, next + side) and _free(room, room.at(next + side)):
					to = room.at(next + side)
					_walk(called, "spigolo", cell, next + side, from, Vector3.ZERO, to, from.distance_to(to) - 0.4, (from.distance_to(to) - 0.4) / _player.speed)
	for cell: Vector2i in room.cells:
		if not room.cells[cell] in "PB":
			continue
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if _open(room, cell - way) and _open(room, cell + way) and _free(room, room.at(cell + way)):
				var from: Vector3 = room.at(cell - way) + Vector3(way.y, 0.0, way.x) * 0.12
				_walk(called, "ingombro " + room.cells[cell], cell - way, cell + way, from, Vector3.ZERO, room.at(cell + way), 3.6, 3.6 / _player.speed)
	room.queue_free()
	await process_frame


## C'è posto per stare in piedi (niente massi nell'angolo).
func _free(room, where: Vector3) -> bool:
	for shape in room.body.get_children():
		if shape.shape is CylinderShape3D and _flat(shape.position, where) < shape.shape.radius + 0.5:
			return false
	return true


## Fa camminare il PG: joystick fermo in `stick` misurando i metri lungo `goal` (muro), o sempre puntato su `goal` (spigoli e ingombri).
func _walk(called: String, kind: String, cell: Vector2i, next: Vector2i, from: Vector3, stick: Vector3, goal: Vector3, far: float, best: float) -> void:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	var time := 0.0
	var still := 0.0
	var done := false
	while time < best * 3.0 + 0.3:
		var dir: Vector3 = stick if stick != Vector3.ZERO else (goal - _player.global_position) * Vector3(1.0, 0.0, 1.0)
		dir = dir.normalized()
		_steer(dir)
		var before: Vector3 = _player.global_position
		_player._physics_process(STEP)
		time += STEP
		still = still + STEP if before.distance_to(_player.global_position) < 0.004 else 0.0
		done = (_player.global_position - from).dot(goal) >= far if stick != Vector3.ZERO else _flat(_player.global_position, goal) < 0.4
		if done or still > 0.4:
			break
	_steer(Vector3.ZERO)
	var what := "%s: %s da %s a %s, fermo in (%.2f, %.2f) dopo %.1f s" % [called, kind, cell, next, _player.global_position.x, _player.global_position.z, time]
	if not done:
		_stuck.append(what)
		return
	_ratios.append(minf((best + 0.05) / time, 1.0))       # 0,05 s per prendere velocità
	if _ratios[-1] < 0.6:
		_slow.append("%s (%d%%)" % [what, _ratios[-1] * 100.0])


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _open(room, cell: Vector2i) -> bool:
	return room.cells.has(cell) and cell != room.exit_cell and not room.is_solid(cell) and not room.is_hidden(cell) and not room.cells[cell] in BLOCKS and not room.cells[cell] in room.SIDE


func _steer(dir: Vector3) -> void:
	for pair: Array in [[&"move_right", dir.x], [&"move_left", -dir.x], [&"move_down", dir.z], [&"move_up", -dir.z]]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
