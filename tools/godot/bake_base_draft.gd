extends SceneTree
## Bozza della base, da ritoccare a mano nell'editor (Terrain3D per terreno e texture, alberi e rocce spostabili).
## Niente radura né sentiero: terreno a chiazze di erba, terra e sottobosco amalgamate su tutta la mappa, colline basse,
## pochi elementi distribuiti bene (Poisson con distanza minima, gruppetti e spazi radi dal rumore): pini verdi,
## secchi e spezzati misti, rocce spesso accanto agli alberi. Uno di ogni pino sempre vicino al punto di partenza.
## Salva il terreno in game/world/base/terrain_data/ e alberi e rocce come nodi in base.tscn.
## Rifiuta di partire se il terreno esiste già (cancellerebbe i ritocchi): --force per rifarlo da capo.
##   Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_base_draft.gd [-- --force]
## Con `-- --pickups` rifà solo rami e sassi da raccogliere a mano (Props/Pickups), senza toccare terreno, alberi e rocce.
## Con `-- --contact` rifà solo l'ombra di contatto sotto alberi e rocce (color map del terreno), dalle loro posizioni
## attuali in base.tscn: da rilanciare dopo averli spostati a mano. Riscrive il color map (non altezze né texture).
## Con `-- --plants` rifà solo le felci (instancer di Terrain3D, mesh 1 in terrain_assets.tres) dalle posizioni attuali di
## alberi, rocce e oggetti da raccogliere: da rilanciare dopo averli spostati o dopo `--pickups`. Cancella le felci
## ritoccate a mano col pennello dell'instancer.

const SCENE := "res://game/world/base/base.tscn"
const DATA_DIR := "res://game/world/base/terrain_data"
const TREES := {
	"base": preload("res://game/world/tree_pine/tree_pine.tscn"),
	"dead": preload("res://game/world/tree_pine/tree_pine_dead.tscn"),
	"broken": preload("res://game/world/tree_pine/tree_pine_broken.tscn"),
}
const ROCK := preload("res://game/world/rock/rock.tscn")
const ROCK_IRON := preload("res://game/world/rock/rock_iron.tscn")
const ROCK_COPPER := preload("res://game/world/rock/rock_copper.tscn")
const PICKUP_BRANCH := preload("res://game/world/pickup/pickup_branch.tscn")
const PICKUP_STONE := preload("res://game/world/pickup/pickup_stone.tscn")
const GRASS := 0
const DIRT := 1
const FOREST := 2
const SEED := 11
const PAINT_HALF := 64          ## lato/2 dell'area dipinta (m), oltre la nebbia
const FLAT_FROM := 42.0         ## da qui verso l'esterno il terreno scende a quota 0 (sotto la nebbia)
const HILL_HEIGHT := 2.0
const SPAWN := Vector3(0, 0, 4)
const SPAWN_CLEAR := 3.5        ## raggio libero attorno al punto di partenza
const TREE_MIN_DIST := 5.5      ## distanza minima tra due alberi
const TREE_TRIES := 6000
const TREES_UNTIL := 46.0       ## alberi fino all'inizio della nebbia (più in là spunterebbero sopra)
const ROCKS := 40
const PICKUPS := 120            ## rami e sassi a terra, metà e metà, ovunque a caso
const FERN_ID := 1              ## id della felce in game/world/terrain/terrain_assets.tres
const FERN_CLUMPS := 140        ## gruppetti di felci da 2 a 6, più spesso all'ombra dei pini e sul sottobosco
## Uno di ogni pino nell'inquadratura iniziale (camera da sud, ~14×10 m attorno al PG).
const PINNED := [["base", Vector3(-5.5, 0, 1.5)], ["dead", Vector3(5.5, 0, 0.5)], ["broken", Vector3(3.5, 0, 8.0)]]

var _soil := FastNoiseLite.new()     ## chiazze di terra
var _moss := FastNoiseLite.new()     ## chiazze di sottobosco
var _hills := FastNoiseLite.new()
var _groves := FastNoiseLite.new()   ## dove gli alberi si raggruppano e dove si diradano
var _jitter := FastNoiseLite.new()


func _initialize() -> void:
	var i := 0
	for n in [_soil, _moss, _hills, _groves, _jitter]:
		n.seed = SEED + i
		i += 1
	_soil.frequency = 0.09
	_soil.fractal_octaves = 3
	_moss.frequency = 0.07
	_moss.fractal_octaves = 3
	_hills.frequency = 0.015
	_groves.frequency = 0.035
	_jitter.frequency = 0.25
	if "--contact" in OS.get_cmdline_user_args():
		var scene: Node3D = load(SCENE).instantiate()
		root.add_child(scene)
		await process_frame
		var data: Terrain3DData = scene.get_node("Terrain3D").data
		_paint_contact(scene, data)
		data.update_maps()
		data.save_directory(DATA_DIR)
		quit()
		return
	if "--plants" in OS.get_cmdline_user_args():
		var scene: Node3D = load(SCENE).instantiate()
		root.add_child(scene)
		await process_frame
		var terrain: Terrain3D = scene.get_node("Terrain3D")
		_place_ferns(scene, terrain)
		terrain.data.save_directory(DATA_DIR)
		quit()
		return
	if "--pickups" in OS.get_cmdline_user_args():
		var scene: Node3D = load(SCENE).instantiate()
		root.add_child(scene)
		await process_frame
		_place_pickups(scene, scene.get_node("Terrain3D").data)
		_write_pickups(scene.get_node("Props/Pickups"))
		quit()
		return
	var force := "--force" in OS.get_cmdline_user_args()
	if not force and DirAccess.dir_exists_absolute(DATA_DIR) and not DirAccess.get_files_at(DATA_DIR).is_empty():
		printerr("Il terreno della base esiste già (%s): rilancia con -- --force per sovrascrivere i ritocchi." % DATA_DIR)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(DATA_DIR)

	var base: Node3D = load(SCENE).instantiate()
	root.add_child(base)
	await process_frame
	var t: Terrain3D = base.get_node("Terrain3D")
	if t.get_region_size() != 128:
		t.change_region_size(128)
	for v in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		if not t.data.has_regionp(v):
			t.data.add_region_blankp(v)
	_paint(t.data)
	t.data.update_maps()
	t.data.save_directory(DATA_DIR)

	for group in ["Props/Trees", "Props/Rocks"]:
		for c in base.get_node(group).get_children():
			c.free()
	var trees := _place_trees(base, t.data)
	_place_rocks(base, t.data, trees)
	_paint_contact(base, t.data)
	t.data.update_maps()
	t.data.save_directory(DATA_DIR)
	_place_pickups(base, t.data)
	_place_ferns(base, t)
	t.data.save_directory(DATA_DIR)
	base.get_node("SpawnPoint").position = SPAWN
	_save(base)


func _save(base: Node3D) -> void:
	var packed := PackedScene.new()
	packed.pack(base)
	var err := ResourceSaver.save(packed, SCENE)
	# In headless il materiale del terreno si salva con tutti i parametri dello shader a null e perde world_background:
	# si rimette com'era scritto a mano.
	var text := FileAccess.get_file_as_string(SCENE)
	var fix := RegEx.create_from_string("_shader_parameters = \\{[^}]*\\}")
	FileAccess.open(SCENE, FileAccess.WRITE).store_string(fix.sub(text, "world_background = 1"))
	print("Base: %d alberi, %d rocce, %d da raccogliere a mano, salvataggio scena: %s" % [
		base.get_node("Props/Trees").get_child_count(), base.get_node("Props/Rocks").get_child_count(),
		base.get_node("Props/Pickups").get_child_count(), error_string(err)])
	quit(0 if err == OK else 1)


## Scrive Props/Pickups nel testo di base.tscn, senza ripassare dal salvataggio della scena: istanziata, la base ha
## già eseguito i _ready di alberi e giacimenti (rotazioni e dati copiati) e salvarla li cuocerebbe in ogni istanza.
func _write_pickups(pickups: Node) -> void:
	var blocks: PackedStringArray = []
	for block in FileAccess.get_file_as_string(SCENE).strip_edges().split("\n\n"):
		if block.begins_with("[node name=\"Pickups\"") or "parent=\"Props/Pickups\"" in block.get_slice("\n", 0):
			continue
		if block.begins_with("[ext_resource"):
			var lines: PackedStringArray = []
			for line in block.split("\n"):
				if not "/pickup/pickup_" in line:
					lines.append(line)
			for kind in ["branch", "stone"]:
				lines.append("[ext_resource type=\"PackedScene\" path=\"res://game/world/pickup/pickup_%s.tscn\" id=\"pickup_%s\"]" % [kind, kind])
			block = "\n".join(lines)
		blocks.append(block)
	blocks.append("[node name=\"Pickups\" type=\"Node3D\" parent=\"Props\"]")
	for c: Node3D in pickups.get_children():
		var kind := "branch" if c.scene_file_path.ends_with("pickup_branch.tscn") else "stone"
		var b := c.transform.basis
		var o := c.transform.origin
		blocks.append("[node name=\"%s\" parent=\"Props/Pickups\" instance=ExtResource(\"pickup_%s\")]\n" % [c.name, kind]
				+ "transform = Transform3D(%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)" % [
				b.x.x, b.y.x, b.z.x, b.x.y, b.y.y, b.z.y, b.x.z, b.y.z, b.z.z, o.x, o.y, o.z])
	FileAccess.open(SCENE, FileAccess.WRITE).store_string("\n\n".join(blocks) + "\n")
	print("Base: %d da raccogliere a mano scritti in %s" % [pickups.get_child_count(), SCENE])


## Rami e sassi da raccogliere a mano: ovunque a caso (scelta dell'utente), mai dentro un tronco o una roccia
## né sul punto di partenza. Rifà Props/Pickups da capo.
func _place_pickups(base: Node3D, data: Terrain3DData) -> void:
	var spots: Array[Vector3] = []
	for group in ["Props/Trees", "Props/Rocks"]:
		for c in base.get_node(group).get_children():
			spots.append(c.position)
	var props := base.get_node("Props")
	var parent := props.get_node_or_null("Pickups")
	if parent:
		for c in parent.get_children():
			c.free()
	else:
		parent = Node3D.new()
		parent.name = "Pickups"
		props.add_child(parent)
		parent.owner = base
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	var placed := 0
	while placed < PICKUPS:
		var px := rng.randf_range(-44.0, 44.0)
		var pz := rng.randf_range(-44.0, 44.0)
		if Vector2(px - SPAWN.x, pz - SPAWN.z).length() < 1.5:
			continue
		var blocked := false
		for q in spots:
			if Vector2(q.x - px, q.z - pz).length() < 1.3:
				blocked = true
				break
		if blocked:
			continue
		var scene: PackedScene = PICKUP_BRANCH if placed % 2 == 0 else PICKUP_STONE
		_add(parent, base, scene, Vector3(px, data.get_height(Vector3(px, 0, pz)), pz), rng.randf() * TAU,
				Vector3.ONE * rng.randf_range(0.85, 1.2))
		placed += 1


## Felci a gruppetti (instancer di Terrain3D, non nodi): più spesso entro 4 m da un pino e dove c'è sottobosco,
## mai addosso a tronchi, rocce, oggetti da raccogliere (non li nascondono) né sul punto di partenza. Rifà tutte le felci.
func _place_ferns(base: Node3D, t: Terrain3D) -> void:
	t.instancer.clear_by_mesh(FERN_ID)
	var blocks := []   # [posizione, raggio libero]
	for c: Node3D in base.get_node("Props/Trees").get_children():
		blocks.append([c.position, 1.0])
	for c: Node3D in base.get_node("Props/Rocks").get_children():
		blocks.append([c.position, 0.6 + 0.6 * c.scale.x])
	for c: Node3D in base.get_node("Props/Pickups").get_children():
		blocks.append([c.position, 0.7])
	blocks.append([SPAWN, 2.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 3
	var xs: Array[Transform3D] = []
	var clumps := 0
	while clumps < FERN_CLUMPS:
		var cx := rng.randf_range(-40.0, 40.0)
		var cz := rng.randf_range(-40.0, 40.0)
		var near_tree := false
		for c: Node3D in base.get_node("Props/Trees").get_children():
			if Vector2(c.position.x - cx, c.position.z - cz).length() < 4.0:
				near_tree = true
				break
		var moss := _moss.get_noise_2d(cx, cz) > 0.0
		if rng.randf() > (0.85 if near_tree else 0.2) + (0.15 if moss else 0.0):
			continue
		clumps += 1
		var mine: Array[Vector3] = []
		for k in rng.randi_range(2, 6):
			var a := rng.randf() * TAU
			var p := Vector3(cx, 0, cz) + Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else rng.randf_range(0.7, 1.6))
			var free := true
			for b in blocks:
				if Vector2(b[0].x - p.x, b[0].z - p.z).length() < b[1]:
					free = false
					break
			for q in mine:
				if q.distance_to(p) < 0.7:
					free = false
			if not free:
				continue
			mine.append(p)
			p.y = t.data.get_height(p)
			xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.2)), p))
	t.instancer.add_transforms(FERN_ID, xs, PackedColorArray(), true)
	print("Base: %d felci in %d gruppetti" % [xs.size(), clumps])


func _dist(x: float, z: float) -> float:
	return maxf(absf(x), absf(z))


func _height(x: float, z: float) -> float:
	var h := _hills.get_noise_2d(x, z) * HILL_HEIGHT * smoothstep(3.0, 10.0, Vector2(x - SPAWN.x, z - SPAWN.z).length())
	return h * (1.0 - smoothstep(FLAT_FROM, FLAT_FROM + 6.0, _dist(x, z)))


func _paint(data: Terrain3DData) -> void:
	for x in range(-PAINT_HALF, PAINT_HALF + 1):
		for z in range(-PAINT_HALF, PAINT_HALF + 1):
			var p := Vector3(x, 0, z)
			data.set_height(p, _height(x, z))
			var j := _jitter.get_noise_2d(x, z) * 0.08
			var d := smoothstep(0.02, 0.32, _soil.get_noise_2d(x, z) + j)
			var f := smoothstep(0.0, 0.3, _moss.get_noise_2d(x, z) - j)
			# Due texture per punto: erba sotto, sopra la più forte tra terra e sottobosco. Dove le due si
			# scambiano la miscela torna a zero (riga d'erba), così il cambio di texture non fa gradini.
			var w := maxf(d, f) * smoothstep(0.0, 0.25, absf(d - f))
			data.set_control_base_id(p, GRASS)
			data.set_control_overlay_id(p, DIRT if d > f else FOREST)
			data.set_control_blend(p, w)
			data.set_color(p, _tint(x, z))


## Colore del terreno (moltiplica le texture): più spento nei boschetti. Alfa 0,5 = ruvidità invariata.
func _tint(x: int, z: int, shade := 1.0) -> Color:
	var tint := Color.WHITE.lerp(Color(0.85, 0.88, 0.8), clampf(_groves.get_noise_2d(x, z) + 0.3, 0.0, 1.0)) * shade
	return Color(tint.r, tint.g, tint.b, 0.5)


## Ombra di contatto: il renderer Mobile non ha SSAO, quindi alberi e rocce sembrano appoggiati sul terreno.
## Scurisce il color map attorno alla base di ognuno (costo zero in gioco). Riscrive tutto il color map.
func _paint_contact(base: Node3D, data: Terrain3DData) -> void:
	var shade := {}   # Vector2i → fattore 0..1
	var spots := []
	for c: Node3D in base.get_node("Props/Trees").get_children():
		var path := c.scene_file_path
		spots.append([c.global_position, 1.6 if path.contains("broken") else (1.8 if path.contains("dead") else 2.2), 0.4])
	for c: Node3D in base.get_node("Props/Rocks").get_children():
		spots.append([c.global_position, 0.6 + 0.9 * c.scale.x, 0.45])
	for s in spots:
		var p: Vector3 = s[0]
		var r: float = s[1]
		for x in range(floori(p.x - r), ceili(p.x + r) + 1):
			for z in range(floori(p.z - r), ceili(p.z + r) + 1):
				var k := 1.0 - smoothstep(0.0, r, Vector2(x - p.x, z - p.z).length())
				var cell := Vector2i(x, z)
				shade[cell] = shade.get(cell, 1.0) * (1.0 - s[2] * k * k)
	for x in range(-PAINT_HALF, PAINT_HALF + 1):
		for z in range(-PAINT_HALF, PAINT_HALF + 1):
			data.set_color(Vector3(x, 0, z), _tint(x, z, shade.get(Vector2i(x, z), 1.0)))


func _pick_variant(rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	return "base" if r < 0.6 else ("dead" if r < 0.8 else "broken")


## Poisson a lancio casuale: punti uniformi su tutta la mappa con distanza minima, accettati più spesso dove il
## rumore dei boschetti è alto (gruppetti) e meno dove è basso (spazi aperti). Restituisce le posizioni.
func _place_trees(base: Node3D, data: Terrain3DData) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var parent := base.get_node("Props/Trees")
	var placed: Array[Vector3] = []
	for pin in PINNED:
		var pos: Vector3 = pin[1]
		pos.y = data.get_height(pos)
		_add(parent, base, TREES[pin[0]], pos, rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.9, 1.1))
		placed.append(pos)
	for k in TREE_TRIES:
		var px := rng.randf_range(-TREES_UNTIL, TREES_UNTIL)
		var pz := rng.randf_range(-TREES_UNTIL, TREES_UNTIL)
		var pos := Vector3(px, 0, pz)
		if Vector2(px - SPAWN.x, pz - SPAWN.z).length() < SPAWN_CLEAR + 2.0:
			continue
		if rng.randf() > 0.25 + 0.75 * smoothstep(-0.4, 0.4, _groves.get_noise_2d(px, pz)):
			continue
		var ok := true
		for q in placed:
			if Vector2(q.x - px, q.z - pz).length() < TREE_MIN_DIST:
				ok = false
				break
		if not ok:
			continue
		pos.y = data.get_height(pos)
		_add(parent, base, TREES[_pick_variant(rng)], pos, rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.9, 1.1))  # misure omogenee
		placed.append(pos)
	return placed


## Metà delle rocce ai piedi di un albero, le altre sparse; mai sopra un tronco né sul punto di partenza.
## Una su dieci è un giacimento di ferro e una su dieci di rame (Rock4, 14… ferro; Rock8, 18… rame).
func _place_rocks(base: Node3D, data: Terrain3DData, trees: Array[Vector3]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var parent := base.get_node("Props/Rocks")
	var placed := 0
	while placed < ROCKS:
		var px: float
		var pz: float
		if rng.randf() < 0.5:
			var t := trees[rng.randi() % trees.size()]
			var a := rng.randf() * TAU
			var r := rng.randf_range(1.0, 2.2)
			px = t.x + cos(a) * r
			pz = t.z + sin(a) * r
		else:
			px = rng.randf_range(-44.0, 44.0)
			pz = rng.randf_range(-44.0, 44.0)
		if Vector2(px - SPAWN.x, pz - SPAWN.z).length() < SPAWN_CLEAR:
			continue
		var near_trunk := false
		for q in trees:
			if Vector2(q.x - px, q.z - pz).length() < 0.9:
				near_trunk = true
				break
		if near_trunk:
			continue
		var s := rng.randf_range(0.9, 1.1)   # misura omogenea: la picconata è cotta sull'altezza del masso
		var scene: PackedScene = ROCK_IRON if placed % 10 == 3 else ROCK_COPPER if placed % 10 == 7 else ROCK
		_add(parent, base, scene, Vector3(px, data.get_height(Vector3(px, 0, pz)), pz), rng.randf() * TAU, Vector3.ONE * s)
		placed += 1


func _add(parent: Node, owner_node: Node, scene: PackedScene, pos: Vector3, yaw: float, scale: Vector3) -> void:
	var n: Node3D = scene.instantiate()
	parent.add_child(n)
	n.owner = owner_node
	n.name = "%s%d" % [n.name, parent.get_child_count()]
	n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(scale), pos)
