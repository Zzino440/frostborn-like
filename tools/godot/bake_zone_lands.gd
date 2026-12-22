extends SceneTree
## Terreno delle quattro terre arancioni e rosse, cotto una volta (docs/world.md → «Le quattro terre nuove»). Una terra per
## volta, con la sua forma e il suo suolo: è quello che la fa riconoscere prima ancora di un albero.
##   dark_wood    conche e dossi bassi, sottobosco e terra umida, muschio scuro
##   rock_gorge   passaggi stretti tra rupi alte (celle di Voronoi alzate), ghiaia e roccia ocra
##   dead_forest  piana mossa di terra grigia e ghiaia, solchi
##   iron_peaks   creste di roccia nera, ghiaia e roccia viva; la neve la mette il freddo del luogo (PlaceData.cold)
## Le rupi (rock_gorge, iron_peaks) escono insieme al terreno in `<zona>/<zona>_cliffs.tscn`. Alberi, rocce, nemici e rovine
## NON stanno qui: li mette `ZoneProps` a ogni ingresso. Tutto è a quota 0 da FLAT_FROM + 6 m in poi, prima della nebbia.
## Texture (id di game/world/terrain/terrain_assets.tres): erba 0, terra 1, sottobosco 2, ghiaia 3, roccia 4.
## Rifiuta di partire se il terreno esiste già: --force per rifarlo.
##   Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_zone_lands.gd -- <terra> [--force]

const ZONES := "res://game/world/zones/%s/"
const GRASS := 0
const DIRT := 1
const LEAVES := 2
const GRAVEL := 3
const ROCK := 4
const PAINT_HALF := 52
const FLAT_FROM := 24.0
const SEEDS := {"dark_wood": 211, "rock_gorge": 324, "dead_forest": 431, "iron_peaks": 545}
## Rupi: passo della griglia, larghezza del passaggio, spostamento a caso dei centri, celle aperte (radure), quota a nord e
## pendenza verso sud della cima, quota massima. A nord basse: la camera guarda da sud e il personaggio non deve sparire.
const MESAS := {
	"rock_gorge": {"step": 11.6, "gap": 6.6, "jitter": 2.6, "open": 5, "low": 1.5, "slope": 0.55, "high": 5.0},
	"iron_peaks": {"step": 15.5, "gap": 9.5, "jitter": 3.4, "open": 3, "low": 1.7, "slope": 0.7, "high": 6.4},
}

var _id := ""
var _noise: Array[FastNoiseLite] = []
var _centers: Array[Vector2] = []
var _raised: Array[bool] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if SEEDS.has(a):
			_id = a
	if _id == "":
		printerr("Quale terra? Una di %s" % [SEEDS.keys()])
		quit(1)
		return
	var dir: String = ZONES % _id
	var data_dir := dir + "terrain_data"
	if not "--force" in OS.get_cmdline_user_args() and DirAccess.dir_exists_absolute(data_dir) and not DirAccess.get_files_at(data_dir).is_empty():
		printerr("Il terreno esiste già (%s): rilancia con --force per rifarlo." % data_dir)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(data_dir)
	for i in 5:   # 0 colline, 1 dossi, 2 chiazze, 3 mosso, 4 tinta
		var n := FastNoiseLite.new()
		n.seed = SEEDS[_id] + i
		n.frequency = [0.028, 0.085, 0.065, 0.24, 0.035][i]
		_noise.append(n)
	_noise[1].fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise[2].fractal_octaves = 3
	if MESAS.has(_id):
		_lay_mesas()
		_save_cliffs(dir)
	var t := Terrain3D.new()
	t.assets = load("res://game/world/terrain/terrain_assets.tres")
	root.add_child(t)
	await process_frame
	t.change_region_size(128)
	for v in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		if not t.data.has_regionp(v):
			t.data.add_region_blankp(v)
	for x in range(-PAINT_HALF, PAINT_HALF + 1):
		for z in range(-PAINT_HALF, PAINT_HALF + 1):
			_paint(t.data, x, z)
	t.data.update_maps()
	t.data.save_directory(data_dir)
	print("Terreno di %s salvato in %s" % [_id, data_dir])
	quit()


func _n(i: int, x: float, z: float) -> float:
	return _noise[i].get_noise_2d(x, z)


func _height(x: float, z: float) -> float:
	var h := 0.0
	match _id:
		"dark_wood":
			h = _n(0, x, z) * 2.6 + absf(_n(1, x, z)) * 0.35
		"rock_gorge":
			h = _n(0, x, z) * 0.7
		"dead_forest":
			h = _n(0, x, z) * 1.5 - smoothstep(0.55, 0.95, _n(1, x, z)) * 0.45   # solchi
		"iron_peaks":
			h = _n(0, x, z) * 1.6 + (_n(1, x, z) * 0.5 + 0.5) * 0.5
	h *= 1.0 - smoothstep(FLAT_FROM, FLAT_FROM + 6.0, maxf(absf(x), absf(z)))
	return h + _mesa(Vector2(x, z)) if not _centers.is_empty() else h


func _paint(data: Terrain3DData, x: int, z: int) -> void:
	var p := Vector3(x, 0, z)
	var slope := Vector2(_height(x + 1, z) - _height(x - 1, z), _height(x, z + 1) - _height(x, z - 1)).length() * 0.5
	var j := _n(3, x, z) * 0.12
	var patch := _n(2, x, z) + j
	var tone := clampf(_n(4, x, z) + 0.5, 0.0, 1.0)
	var base := GRAVEL
	var over := ROCK
	var mix := 0.0
	var color := Color.WHITE
	match _id:
		"dark_wood":
			base = LEAVES
			over = DIRT if patch > 0.0 else GRASS
			mix = smoothstep(0.08, 0.4, absf(patch)) * (0.85 if patch > 0.0 else 0.7)
			color = Color(0.72, 0.76, 0.66).lerp(Color(0.5, 0.6, 0.52), tone)
		"rock_gorge":
			base = GRAVEL
			over = ROCK if slope + j > 0.22 else DIRT
			mix = smoothstep(0.22, 0.5, slope + j) if over == ROCK else smoothstep(-0.1, 0.35, patch) * 0.9
			color = Color(1.0, 0.84, 0.68).lerp(Color(0.86, 0.66, 0.52), tone)
		"dead_forest":
			base = DIRT
			over = GRAVEL if patch > -0.05 else LEAVES
			mix = smoothstep(-0.05, 0.4, patch) if over == GRAVEL else smoothstep(0.1, 0.45, -patch) * 0.5
			color = Color(0.66, 0.68, 0.72).lerp(Color(0.5, 0.52, 0.57), tone)
		"iron_peaks":
			base = GRAVEL
			over = ROCK
			mix = clampf(smoothstep(0.1, 0.34, slope + j) + smoothstep(0.05, 0.4, patch) * 0.8, 0.0, 1.0)
			color = Color(0.62, 0.65, 0.72).lerp(Color(0.44, 0.46, 0.53), tone)
	data.set_height(p, _height(x, z))
	data.set_control_base_id(p, base)
	data.set_control_overlay_id(p, over)
	data.set_control_blend(p, mix)
	data.set_color(p, Color(color.r, color.g, color.b, 0.5))


## Centri delle celle su una griglia mossa; alcune restano aperte: sono le radure dove stanno rovine, giacimenti e accampamenti.
func _lay_mesas() -> void:
	var m: Dictionary = MESAS[_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = SEEDS[_id]
	var n := roundi(2.0 * FLAT_FROM / float(m.step))
	for i in range(-1, n + 1):   # anche il giro di fuori, mai alzato: chiude le celle del bordo
		for k in range(-1, n + 1):
			var c := (Vector2(i, k) - Vector2.ONE * (n - 1) * 0.5) * float(m.step)
			_centers.append(c + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * float(m.jitter))
			_raised.append(i >= 0 and k >= 0 and i < n and k < n)
	var inner: Array[int] = []
	for i in _centers.size():
		if _raised[i]:
			inner.append(i)
	var opened: Array[Vector2] = []
	for k in 400:
		if opened.size() >= int(m.open):
			break
		var i := inner[rng.randi() % inner.size()]
		if not _raised[i] or opened.any(func(c: Vector2) -> bool: return c.distance_to(_centers[i]) < float(m.step) * 1.3):
			continue
		_raised[i] = false
		opened.append(_centers[i])


## Quanto `p` sta dentro la rupe della sua cella (m dal bordo; negativo = passaggio) e la cella.
func _inside(p: Vector2) -> Vector2:
	var near := 0
	for i in _centers.size():
		if p.distance_squared_to(_centers[i]) < p.distance_squared_to(_centers[near]):
			near = i
	var edge := INF
	for i in _centers.size():
		if i != near:
			var between := (_centers[near] + _centers[i]) * 0.5
			edge = minf(edge, (between - p).dot((_centers[i] - _centers[near]).normalized()))
	edge = minf(edge, FLAT_FROM + 0.5 - maxf(absf(p.x), absf(p.y)) + float(MESAS[_id].gap) * 0.5)
	return Vector2(edge - float(MESAS[_id].gap) * 0.5 + _n(3, p.x, p.y) * 0.7, near)


func _top(p: Vector2, cell: int) -> float:
	var m: Dictionary = MESAS[_id]
	var reach := (float(m.step) - float(m.gap)) * 0.5
	return clampf(float(m.low) + (p.y - _centers[cell].y + reach) * float(m.slope), float(m.low), float(m.high)) + _n(2, p.x, p.y) * 0.5


func _mesa(p: Vector2) -> float:
	var at := _inside(p)
	if at.x <= 0.0 or not _raised[int(at.y)]:
		return 0.0
	return _top(p, int(at.y)) * smoothstep(0.0, 1.1, at.x)


## Rocce lungo il bordo delle rupi: una fila alla base, e dove la parete è alta una seconda più indietro e più in alto, che
## fa il gradone. Le pareti a sud (quelle che la camera vede) sono le più alte.
func _save_cliffs(dir: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEEDS[_id] + 1
	var rocks: Array[Transform3D] = []
	for c in _centers.size():
		if not _raised[c]:
			continue
		var last := Vector2.INF
		for step in 720:
			var dir2 := Vector2.from_angle(TAU * step / 720.0)
			var r := 0.0
			while r < 14.0 and _inside(_centers[c] + dir2 * (r + 0.1)).x > 0.0 and int(_inside(_centers[c] + dir2 * (r + 0.1)).y) == c:
				r += 0.1
			if r < 1.2:
				continue
			var p := _centers[c] + dir2 * r
			if p.distance_to(last) < 1.55:
				continue
			last = p
			var h := _top(p - dir2 * 0.8, c)
			var south := clampf(dir2.y, 0.0, 1.0)
			var tall := minf(h, lerpf(h + 0.35, 2.4, smoothstep(2.6, 3.4, h)))
			_add_rock(rocks, p, tall + rng.randf_range(0.0, 0.5), rng.randf_range(1.35, 1.75), rng)
			if h > 2.9:   # gradone
				_add_rock(rocks, p - dir2 * rng.randf_range(0.75, 1.05), h + rng.randf_range(0.1, 0.8) * (0.4 + south), rng.randf_range(1.5, 2.0), rng)
	var scene := Cliffs.new()
	scene.name = "Cliffs"
	scene.rocks = rocks
	scene.material = load("res://assets/environment/rocks/limestone/rock_limestone_%s_material.tres" % ("gorge" if _id == "rock_gorge" else "peaks"))
	scene.set_meta(&"surface", &"rock")
	var pack := PackedScene.new()
	pack.pack(scene)
	scene.free()
	var path := dir + _id + "_cliffs.tscn"
	print("Rupi: %d rocce, %s (%s)" % [rocks.size(), path, error_string(ResourceSaver.save(pack, path))])


func _add_rock(rocks: Array[Transform3D], p: Vector2, tall: float, wide: float, rng: RandomNumberGenerator) -> void:
	var sink := 0.35
	var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(wide, (tall + sink) / Boulder.HEIGHT, wide * rng.randf_range(0.85, 1.15)))
	basis = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), deg_to_rad(rng.randf_range(0.0, 5.0))) * basis
	rocks.append(Transform3D(basis, Vector3(p.x, -sink, p.y)))
