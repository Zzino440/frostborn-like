extends SceneTree
## Prova headless dell'atmosfera delle zone (docs/world.md → «Mappe più vive»): bosco di pini e Pietraia caricati più volte.
## Corvi nel da–a di `crows`, nessuno sotto il terreno, i posati su un muro di rovina o accanto alle ossa e lontani
## dall'arrivo; fuocherelli in circa `campfire_chance` delle rovine, fuori dal cerchio della rovina, appoggiati a terra;
## nessuna luce vera nel fuocherello. Poi un corvo posato col PG vicino deve decollare e tornare a girare in cerchio.
## timeout 240 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_atmos.gd
## Esce con 0 se tutto passa (riga finale `ATMOS ok`), 1 altrimenti.

const ZONES := ["res://game/world/zones/pine_forest/pine_forest.tscn", "res://game/world/zones/stone_field/stone_field.tscn"]
const RUNS := 20

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in ZONES:
		var crows := 0
		var perched := 0
		var ruins := 0
		var fires := 0
		for i in RUNS:
			var map: Node3D = load(path).instantiate()
			root.add_child(map)
			await process_frame
			var spawn: Vector3 = map.get_node("SpawnPoint").position
			var props: Node3D = map.get_node("Props")
			var data: Terrain3DData = map.get_node("Terrain3D").data
			var birds: Array = props.get_node("Crows").get_children() if props.has_node("Crows") else []
			_check(birds.size() >= props.crows.x and birds.size() <= props.crows.y, "%s giro %d: %d corvi (da %d a %d)" % [path.get_file(), i, birds.size(), props.crows.x, props.crows.y])
			crows += birds.size()
			for b: Crow in birds:
				var p := b.global_position
				_check(p.y >= Ground.height(data, p) - 0.05, "giro %d: %s sotto il terreno" % [i, b.name])
				if b.state == Crow.State.PERCHED:
					perched += 1
					_check(Vector2(p.x - spawn.x, p.z - spawn.z).length() > props.crow_clear - 0.01, "giro %d: %s posato sull'arrivo" % [i, b.name])
					_check(_on_perch(p, props, data), "giro %d: %s posato nel vuoto a %s" % [i, b.name, p])
				else:
					_check(p.y - Ground.height(data, p) > 2.5, "giro %d: %s in volo troppo basso" % [i, b.name])
			for ruin: Node3D in props.get_node("Ruins").get_children():
				ruins += 1
				for c: Node3D in ruin.get_children():
					if c.scene_file_path.ends_with("ruin_campfire.tscn"):
						fires += 1
						_check(Vector2(c.global_position.x - ruin.position.x, c.global_position.z - ruin.position.z).length() >= float(ruin.get_meta(&"radius")) - 0.01, "giro %d: fuoco dentro %s" % [i, ruin.name])
						_check(c.global_position.y - Ground.height(data, c.global_position) <= -0.03 and c.global_position.y - Ground.height(data, c.global_position) >= -0.05 - Ground.MAX_SINK, "giro %d: fuoco staccato da terra" % i)   # affondato sui terreni curvi (test_ground.gd)
						_check(c.find_children("*", "Light3D").is_empty(), "fuocherello con una luce")
			map.free()
		print("%s: corvi %d in %d giri (posati %d), fuochi %d su %d rovine" % [path.get_file(), crows, RUNS, perched, fires, ruins])
		if ruins >= 20:
			# a sorte: margine di 3,5 scarti (con poche rovine «dal 10 al 45%» sbagliava una volta ogni tanto)
			_check(absf(fires - ruins * 0.25) <= 3.5 * sqrt(ruins * 0.25 * 0.75), "%s: fuochi %d su %d rovine, lontano dal 25%%" % [path.get_file(), fires, ruins])
	await _test_takeoff()
	print("ATMOS ok" if _fails == 0 else "ATMOS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Un corvo posato a terra, il PG finto a 2 m: deve decollare gracchiando, salire e passare al giro in cerchio.
func _test_takeoff() -> void:
	var player := Node3D.new()
	player.add_to_group(&"player")
	root.add_child(player)
	var bird: Crow = load("res://game/world/crow/crow.tscn").instantiate()
	root.add_child(bird)
	bird.perch_at(Vector3(0, 0, -2), 0.0)
	_check(bird.get_node("Perch").visible and not bird.get_node("Fly").visible, "posato: modello sbagliato")
	for f in 60 * 4:
		await process_frame
	_check(bird.state == Crow.State.CIRCLE, "decollo: dopo 4 s stato %d invece del cerchio" % bird.state)
	_check(bird.global_position.y > 3.0, "decollo: quota %.2f" % bird.global_position.y)
	_check(bird.get_node("Fly").visible and not bird.get_node("Perch").visible, "in volo: modello sbagliato")
	print("decollo: stato %d, quota %.2f, distanza dal PG %.1f" % [bird.state, bird.global_position.y, Vector2(bird.global_position.x, bird.global_position.z).length()])
	bird.free()
	player.free()


func _on_perch(p: Vector3, props: Node3D, data: Terrain3DData) -> bool:
	if absf(p.y - Ground.height(data, p)) < 0.05:     # a terra: accanto alle ossa
		for b in props.find_children("*", "Node3D", true, false):
			if b.scene_file_path.ends_with("ruin_bones.tscn") and Vector2(b.global_position.x - p.x, b.global_position.z - p.z).length() < 1.0:
				return true
		return false
	for ruin: Node3D in props.get_node("Ruins").get_children():   # su un muro: in cima a una box di collisione
		for w in ruin.get_children():
			if w is CollisionShape3D and w.shape is BoxShape3D:
				var local: Vector3 = w.global_transform.affine_inverse() * p
				var h: Vector3 = w.shape.size * 0.5
				if absf(local.y - h.y) < 0.02 and absf(local.x) <= h.x + 0.01 and absf(local.z) <= h.z + 0.01:
					return true
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		if _fails <= 30:
			printerr("FALLITO: " + what)
