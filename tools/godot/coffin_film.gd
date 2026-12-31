extends SceneTree
## Filma chi si alza dal sarcofago nella sua sala vera (docs/dungeon.md → «Come si alza dal sarcofago»), un JPG a fotogramma da montare con ffmpeg.
##   tools/godot/godot_bg.sh --path . --resolution 960x540 --fixed-fps 25 --script tools/godot/coffin_film.gd -- --place=frost --out=<cartella>
## `--place` è un tumulo (hunter, smith, frost, nameless) o una terra (dead_forest, iron_peaks…): allora si vede chi sta in fondo alla sua cripta.
## [--near] (camera di tre quarti sul sarcofago; senza, quella del gioco) [--side] (di fianco) [--dead=ottar] (nella cripta, questo morto)
## [--fps=25] (lo stesso di --fixed-fps) [--seconds=9] [--at=0.5,2,3.5] (solo questi istanti: la partenza è la prima mossa del coperchio) [--seed=5] [--weapon=weapon_axe_war] (in mano al PG:
## il Senza Nome la copia) [--z=5.5] (metri dal sarcofago a cui sta il PG).
## [--fight=shove,plant,charge,flank,hew,smash,sweep,kill] poi si battono: le mosse in quest'ordine, il PG le schiva; `flank` = lo prende
## di lato finché non cambia fase, `kill` = lo abbatte, `fury` = lo porta sotto la soglia, `stand` = la mossa dopo il PG non la
## schiva, `run` = la evita correndo, `drop` = cade l'altro dei due (Legati), `ram` = il PG si mette dietro un pilastro e si fa caricare. [--skip] = si filma solo lo scontro. [--rel=0,3.4,5.6] = camera che lo segue da lì.
## [--foe=raider_chief] = al posto del re, nella sua sala, questo nemico già in piedi.
## Con l'audio del gioco: `--write-movie <file>.avi` fra le opzioni di Godot; l'audio del filmato comincia al secondo scritto in `VIA`.

var _asked := {place = "frost", out = "user://coffin", seconds = "9", seed = "5", weapon = "weapon_sword_steel", z = "5.5", fps = "25"}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		_asked[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1) if "=" in arg else "si"
	DirAccess.make_dir_recursive_absolute(_asked.out)
	seed(int(_asked.seed))
	var save: Node = root.get_node("SaveGame")
	save.path = "user://coffin_film/character.json"
	save.enabled = false
	var world := Node3D.new()
	root.add_child(world)
	var player: Node3D = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.set_script(load("res://game/player/player_camera.gd"))
	camera.set(&"target", player)
	world.add_child(camera)
	await process_frame
	player.inventory.grow_to(30)
	for path: String in ["weapons/" + _asked.weapon, "wear/wear_helmet_hunter", "wear/wear_coat_hunter", "wear/wear_bracers_hunter", "wear/wear_trousers_hunter", "wear/wear_boots_hunter"]:
		var item: Resource = load("res://data/items/%s.tres" % path)
		player.inventory.add_item(item, 1)
		if path.begins_with("wear"):
			player.wear_item(item)
		else:
			player.hold_item(item)
	load("res://game/world/barrow/barrow.gd").next_seed = int(_asked.seed)
	var land := "res://data/places/place_%s.tres" % _asked.place
	var crypt := ResourceLoader.exists(land)
	var map: Node3D = load("res://game/world/crypt/crypt.tscn" if crypt else "res://game/world/barrow/barrow_%s.tscn" % _asked.place).instantiate()
	if crypt:
		map.land = load(land)
		if _asked.has("dead"):
			map.who = load("res://data/crypts/dead/dead_%s.tres" % _asked.dead)
	world.add_child(map)
	map.enter(player)
	map._omen.set_process(false)
	player.health.max_health = 1.0e6          # si fa colpire quanto serve
	player.health.reset()
	var room: Node3D = map.rooms[-1]
	for i in map.rooms.size() - 1:
		for enemy: Node in map.rooms[i].enemies:
			if is_instance_valid(enemy):
				enemy.set_physics_process(false)
		if map.doors[i]:
			map.doors[i].open(true)
	map.here = map.rooms.size() - 1
	map._show_rooms()
	map._know(map.here)                    # se no resta sotto la nebbia delle stanze non ancora viste (BarrowRift)
	var grave: Node3D = room._coffins[0] if crypt else room.coffin
	var coffin := grave.position
	var lid: Node3D = grave._lid
	player.global_position = room.to_global(coffin + Vector3(0.6, 0.1, float(_asked.z)))
	camera.call(&"snap")
	if _asked.has("near") or _asked.has("side"):
		camera.set_process(false)
		var from := Vector3(4.4, 3.4, 5.8) if _asked.has("near") else Vector3(6.4, 1.6, 1.2)
		camera.global_position = room.to_global(coffin + from)
		camera.look_at(room.to_global(coffin + Vector3(0.0, 1.05, 1.0)))
	var foe: Node3D = null
	if _asked.has("foe"):
		room._started = true
		await room._light_up()
		foe = load("res://game/world/enemies/%s.tscn" % _asked.foe).instantiate()
		foe.position = coffin + Vector3(0.0, 0.0, 3.0)
		room.add_child(foe)
		foe.wake(true)
	var still := lid.transform
	var waited := 0
	while not foe and lid.transform.is_equal_approx(still) and waited < 900:
		await process_frame
		waited += 1
	var fps := float(_asked.fps)
	var only := Array(String(_asked.get("at", "")).split(",", false)).map(func(at: String) -> int: return roundi(float(at) * fps))
	if _asked.has("fight"):
		_duel(player, foe if foe else room.dead.bodies[0] if crypt else room.king)
	if _asked.has("skip"):
		RenderingServer.render_loop_enabled = false        # quello che non si filma non si disegna nemmeno: minuti risparmiati senza scheda video
		while not _on:
			await process_frame
	var last: int = only.max() if only else roundi(float(_asked.seconds) * fps)
	var warm: int = only.min() - roundi(1.6 * fps) if only else 0      # polvere e faville vanno avanti solo coi fotogrammi disegnati
	print("VIA %.3f" % (Engine.get_frames_drawn() / fps))
	_first = Engine.get_process_frames()
	for pillar: Node in get_nodes_in_group(&"pillars"):
		pillar.fell.connect(func() -> void: print("CADE un pilastro a %.2f s" % _now()))
	for frame in last + 1:
		if frame >= warm:
			RenderingServer.render_loop_enabled = true
		if DisplayServer.get_name() != "headless" and (only.is_empty() or frame in only):      # senza schermo: solo la prova della scena
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [_asked.out, frame], 0.93)
		await process_frame
		if _over:
			last = frame
			break
	print("FILM %s: %d fotogrammi (sarcofago in %s)" % [_asked.out, last + 1, grave.global_position.snappedf(0.1)])
	quit()


# --- lo scontro ---------------------------------------------------------------------------------------------------------------------------

var _first := 0                        ## fotogramma da cui parte il filmato
var _on := false                       ## si battono
var _over := false                     ## è finita
var _pg: Node3D
var _foe: Node3D
var _middle := Vector3.ZERO            ## il mezzo della sala
var _stands := false                   ## la prossima non la schiva
var _runs := false                     ## …la evita correndo
var _behind: Node3D                    ## il pilastro dietro cui aspetta la carica


## Secondi di filmato: le righe che dicono quando succede una cosa servono a scegliere `--at`.
func _now() -> float:
	return (Engine.get_process_frames() - _first) / float(_asked.fps)


func _duel(player: Node3D, foe: Node3D) -> void:
	_pg = player
	_foe = foe
	_middle = foe.global_position + Vector3(0.0, 0.0, 3.0)
	while foe.asleep or not foe.is_physics_processing() or not foe.is_fighting():
		await physics_frame
	_on = true
	if _asked.has("rel"):
		var way: PackedStringArray = _asked.rel.split(",")
		_follow(Vector3(float(way[0]), float(way[1]), float(way[2])))
	for beat: String in String(_asked.fight).split(","):
		if beat in ["flank", "kill"]:
			await _press(beat)
		elif beat == "fury":
			await _enrage()
		elif beat == "drop":
			_foe.twin.health.damage(1.0e6, _pg.global_position, _pg)
			for i in 60 * 2:
				await physics_frame
		elif beat == "ram":
			await _ram()
		elif beat not in ["stand", "run"]:
			await _dodge(StringName(beat))
		_stands = beat in ["stand", "run"]
		_runs = beat == "run"
	_steer(Vector3.ZERO)
	for i in 60 * 3:
		await physics_frame
	_over = true


## Un colpo che lo porta appena sotto la prossima soglia: s'infuria.
func _enrage() -> void:
	for move in _foe._moves._moves:
		_foe._moves._ready_at[move] = INF
	var limits: PackedFloat32Array = _foe.data.phases
	var life: float = _foe.health.max_health * limits[_foe._moves.phase - 1]
	_foe.health.damage(_foe.health.health - life + 1.0, _pg.global_position, _pg)
	for i in 60 * 5:
		await physics_frame
		if _foe._held <= 0.0 and i > 5:
			break


## Dietro il pilastro in piedi più vicino a lui, e lì aspetta la carica.
func _ram() -> void:
	var standing: Array = get_nodes_in_group(&"pillars").filter(func(one: Node) -> bool: return one.stands)
	standing.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _far(a) < _far(b))
	_behind = standing[0] if standing else null
	_stands = true
	await _dodge(&"charge" if _foe._moves.phase == 1 else &"charges")
	_behind = null
	while _foe._held > 0.0:
		await physics_frame


## Un pilastro addosso a lui non gli lascia la corsa.
func _far(pillar: Node3D) -> float:
	var away: float = (pillar.global_position - _foe.global_position).length()
	return away if away > 2.6 else 99.0


## Una mossa sola pronta: gliela fa fare, e si scansa quando sta per arrivare.
func _dodge(id: StringName, and_go := false) -> void:
	var moves = _foe._moves
	var wanted: Resource = null
	for one: Node3D in _pair():
		for move in one._moves._moves:
			one._moves._ready_at[move] = INF
	for move in moves._moves:
		if move.id == id:
			wanted = move
	if wanted == null:
		print("FILM: %s non ha «%s»" % [_foe.data.id, id])
		return
	wanted.on_threat = false                  # uno scarto parte a comando, non solo contro un colpo
	_pg.health.max_health = 1.0e6             # chi sale di livello la ricalcola
	_pg.health.reset()
	var runs: bool = wanted.shape == 5 and wanted.id == &"charge"
	var near: float = clampf(wanted.distance.y - 0.7, 1.5, 4.0)
	for i in 60 * 8:
		if moves.current:
			break
		var side := Vector3(0.35, 0.0, 1.0) if not runs else Vector3(-1.0, 0.0, -0.9)      # davanti alla camera, col posto per scansarsi; la carica va verso il muro in fondo, dove si vede lo schianto
		var spot: Vector3 = _foe.global_position + side.normalized() * near
		if not runs and (spot - _middle).length() > 4.5:
			spot = _foe.global_position + (_middle - _foe.global_position).normalized() * near
		var both: bool = id in [&"snap", &"yank", &"mow", &"whirl"]
		if both:                                   # in due: dove c'è posto, poi ci si mettono loro
			spot = _foe._the_stage() + Vector3(0.0, 0.0, 1.6)
		if _behind:
			spot = _behind.global_position + ((_behind.global_position - _foe.global_position) * Vector3(1, 0, 1)).normalized() * 1.5
		var to := (spot - _pg.global_position) * Vector3(1, 0, 1)
		_steer(to.normalized() if to.length() > 0.35 else Vector3.ZERO)
		if to.length() < 0.5 or i > 220:           # parte solo quando il PG è al suo posto: prima lo aspetta fermo
			moves._ready_at[wanted] = 0.0
			_foe._cooldown = 0.0
			if both:
				_foe._sets = 0.1
				_foe._next = id
			elif _pair().size() == 2:
				_foe._calm = 0.0
		elif both:
			_foe._calm = 0.0
		else:
			_foe._held = 0.05
			_foe.turn_to_prey(1.0 / 60.0)
			if _foe._anim.current_animation in [_foe.clip_run, _foe.clip_walk]:
				_foe._anim.play(_foe.clip_idle, 0.2)
		await physics_frame
	_steer(Vector3.ZERO)
	print("MOSSA %s a %.2f s, il colpo dopo %.2f" % [id, _now(), moves.lead])
	while moves.current == wanted and (not moves.has_hit() or moves._dash_left > 0.0 or moves._sweep_left > 0.0):
		if not _stands and moves.blow_left(true) < 0.27:
			var out: Vector3 = _foe.global_basis.x
			if (_pg.global_position + out * 3.0 - _middle).length() > (_pg.global_position - out * 3.0 - _middle).length():
				out = -out
			if id == &"mow":
				out = _foe.way_out()
			_steer(out if wanted.shape in [2, 5, 10] else (out + _foe.global_basis.z * 0.8).normalized())
			await physics_frame
			_pg.dodge()
			break
		if _runs:
			_steer(_away())
		await physics_frame
	while _runs and moves.current == wanted and not moves.is_open():      # i colpi dopo il primo
		_steer(_away())
		await physics_frame
	for i in 26:
		await physics_frame
	_steer(Vector3.ZERO)
	if and_go:
		return
	for i in 60 * 5:
		if not moves.current:
			break
		await physics_frame


## Lui, e l'altro se sono in due e sta ancora in piedi.
func _pair() -> Array:
	var twin: Node3D = _foe.get(&"twin")
	return [_foe, twin] if twin and twin.health.is_alive() else [_foe]


## Di corsa attorno al mezzo della sala, dalla parte dove lui non è.
func _away() -> Vector3:
	var out := (_pg.global_position - _middle) * Vector3(1, 0, 1)
	var round := out.cross(Vector3.UP).normalized()
	if round.dot(_pg.global_position - _foe.global_position) < 0.0:
		round = -round
	return (round - out * 0.25 * maxf(out.length() - 3.0, 0.0)).normalized()


## Il primo colpo di mischia della fase in cui è.
func _plain() -> StringName:
	for move in _foe._moves._moves:
		if move.shape == 0 and not move.on_threat and _foe._moves.phase >= move.phase and _foe._moves.phase <= move.last_phase:
			return move.id
	return &""


## Come si gioca: schiva la spinta passandogli di lato e lo colpisce mentre è scoperto, finché cambia fase o cade.
func _press(until: String) -> void:
	var over := func() -> bool: return not _foe.health.is_alive() or (until == "flank" and _foe._moves.phase > 1)
	if until == "kill":
		_foe.health.health = minf(_foe.health.health, 70.0)
	for round in 6:
		if over.call():
			break
		await _dodge(_plain(), true)
		_pg.set_enemy_target(_foe.get_node(^"Health"), true)
		for i in 130:
			if over.call() or (_foe._moves.current and not _foe._moves.has_hit()):
				break
			var ahead: Vector3 = _foe.global_basis.z
			var from: Vector3 = _pg.global_position - _foe.global_position
			var side: Vector3 = _foe.global_basis.x * (1.0 if _foe.global_basis.x.dot(from) >= 0.0 else -1.0)
			var to: Vector3 = (side * 1.3 - ahead * 0.7 - from) * Vector3(1, 0, 1)
			var there: bool = _pg.attacking or to.length() < 0.5 or from.length() < 1.6      # una volta addosso resta e colpisce
			_pg.attacking = there
			_steer(Vector3.ZERO if there else to.normalized())
			await physics_frame
		_pg.attacking = false


func _steer(dir: Vector3) -> void:
	var d := dir.rotated(Vector3.UP, -root.get_camera_3d().global_rotation.y)
	for pair: Array in [["move_right", d.x], ["move_left", -d.x], ["move_down", d.z], ["move_up", -d.z]]:
		if pair[1] > 0.02:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _follow(from: Vector3) -> void:
	var camera := root.get_camera_3d()
	camera.set_process(false)
	var at := _foe.global_position
	while is_instance_valid(_foe) and not _over:
		var pair := _pair()
		at = at.lerp((pair[0].global_position as Vector3).lerp(pair[-1].global_position, 0.5).lerp(_pg.global_position, 0.35), 0.06)
		camera.global_position = at + from
		camera.look_at(at + Vector3.UP * 1.0)
		await process_frame
