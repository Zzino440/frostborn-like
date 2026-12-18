extends SceneTree
## Prova headless degli oggetti bassi delle zone (docs/world.md → «Mappe più vive»): bosco di pini e Pietraia caricati più
## volte. Per ogni voce di `decor` quanti ne escono (nel da–a, salvo posti mancati), dentro la zona, lontani dall'arrivo,
## da tronchi, rocce e tra loro, appoggiati a terra; raccoglibili e lupi fuori dal loro cerchio; attorno a ogni rovina
## `ruin_decor_count` assi/ossa fuori dal suo cerchio; tronco e assi con la collisione.
## timeout 240 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_decor.gd
## Esce con 0 se tutto passa (riga finale `DECOR ok`), 1 altrimenti.

const ZONES := ["res://game/world/zones/pine_forest/pine_forest.tscn", "res://game/world/zones/stone_field/stone_field.tscn"]
const RUNS := 20

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in ZONES:
		var totals := {}
		var short := 0
		var ruin_decor := 0
		for i in RUNS:
			var map: Node3D = load(path).instantiate()
			root.add_child(map)
			await process_frame
			var spawn: Vector3 = map.get_node("SpawnPoint").position
			var props: Node3D = map.get_node("Props")
			var data: Terrain3DData = map.get_node("Terrain3D").data
			var decor: Array = props.get_node("Decor").get_children()
			var by_kind := {}
			for n: Node3D in decor:
				by_kind[n.scene_file_path] = by_kind.get(n.scene_file_path, 0) + 1
			for k in props.decor.size():
				var got: int = by_kind.get(props.decor[k].resource_path, 0)
				var want: Vector2i = props.decor_counts[k]
				totals[props.decor[k].resource_path.get_file()] = totals.get(props.decor[k].resource_path.get_file(), 0) + got
				_check(got <= want.y, "%s giro %d: %s × %d (max %d)" % [path.get_file(), i, props.decor[k].resource_path.get_file(), got, want.y])
				if got < want.x:
					short += 1
			for n: Node3D in decor:
				var r: float = n.get_meta(&"radius")
				var p := n.position
				_check(absf(p.x) <= props.half + 0.01 and absf(p.z) <= props.half + 0.01, "giro %d: %s fuori zona" % [i, n.name])
				_check(_flat(p - spawn) >= props.spawn_clear + r - 0.01, "giro %d: %s sull'arrivo" % [i, n.name])
				_check(p.y - Ground.height(data, p) < -0.03 and p.y - Ground.height(data, p) > -0.5, "giro %d: %s staccato da terra" % [i, n.name])   # affondato di più sui terreni curvi (test_ground.gd)
				for t: Node3D in props.get_node("Trees").get_children():
					_check(_flat(t.position - p) >= 0.5 + r - 0.01, "giro %d: %s nel tronco di %s" % [i, n.name, t.name])
				for t: Node3D in props.get_node("Rocks").get_children():
					_check(_flat(t.position - p) >= 1.0 + r - 0.01, "giro %d: %s nella roccia %s" % [i, n.name, t.name])
				for o: Node3D in decor:
					if o != n:
						_check(_flat(o.position - p) >= r + float(o.get_meta(&"radius")) - 0.01, "giro %d: %s sopra %s" % [i, n.name, o.name])
				for g in ["Pickups", "Enemies"]:
					if props.has_node(g):
						for o: Node3D in props.get_node(g).get_children():
							_check(_flat(o.position - p) >= r - 0.01, "giro %d: %s %s dentro %s" % [i, g, o.name, n.name])
			for ruin: Node3D in props.get_node("Ruins").get_children():
				var rr: float = ruin.get_meta(&"radius")
				var near := ruin.get_children().filter(func(c): return c.scene_file_path in props.ruin_decor.map(func(s): return s.resource_path))
				ruin_decor += near.size()
				_check(near.size() <= props.ruin_decor_count.y, "giro %d: %d oggetti attorno a %s (max %d)" % [i, near.size(), ruin.name, props.ruin_decor_count.y])
				for c: Node3D in near:
					_check(_flat(c.global_position - ruin.position) >= rr - 0.01, "giro %d: %s dentro %s" % [i, c.name, ruin.name])
			map.free()
		print("%s: oggetti bassi in %d giri %s, attorno alle rovine %d, voci sotto il minimo %d" % [path.get_file(), RUNS, totals, ruin_decor, short])
		_check(short <= RUNS / 4, "%s: troppe voci sotto il minimo (%d)" % [path.get_file(), short])
		_check(ruin_decor > 0, "%s: nessun oggetto attorno alle rovine" % path.get_file())
	for path in ["res://game/world/tree_pine/tree_pine_log.tscn", "res://game/world/ruins/ruin_planks.tscn"]:
		var n: Node = load(path).instantiate()
		_check(n is StaticBody3D and n.get_children().any(func(c): return c is CollisionShape3D), "%s senza collisione" % path.get_file())
		n.free()
	print("DECOR ok" if _fails == 0 else "DECOR %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		if _fails <= 30:
			printerr("FALLITO: " + what)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
