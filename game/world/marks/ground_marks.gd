class_name GroundMarks
extends Node
## Segni che restano a terra dove si passa (docs/world.md → «Segni a terra»): orme, corpi caduti, scie, tronchi, neve scesa dai
## rami. Lo mette GameMap in ogni mappa all'aperto; chi lascia un segno chiama `GroundMarks.leave(...)`, che al chiuso non fa niente.
##   GroundMarks.leave(GroundMarks.Kind.BOOT, piede, verso)
##
## Due mappe:
## - **orme**, nitide (3 cm a punto), solo attorno al PG: riquadri di TILE metri, uno strato di texture ciascuno. Un segno nuovo è
##   un timbro già pronto copiato nei riquadri che tocca, e alla GPU si rimandano solo quelli (64 KB l'uno). Le legge la neve
##   (terrain_light.gdshader). I segni restano per tutta la visita: tornando indietro i riquadri si ristampano dall'elenco.
## - **calpestato**, larga (0,5 m a punto), tutta la mappa: le piante basse ci si sdraiano (wind_sway.gdshaderinc) e il suolo si
##   consuma (letta nei vertici del terreno: niente letture in più per pixel). In RECOVERY secondi l'erba si rialza.
## Niente Decal: ridisegnano il terreno (~4 ms sul telefono, docs/optimization.md).

enum Kind { BOOT, PAW, BIG_PAW, BODY, FURROW, TRUNK, BRANCH, HEAP }

const TILE := 4.0                ## metri per riquadro (uguale nello shader)
const SIDE := 128                ## punti per riquadro
const GRID := 9                  ## riquadri per lato: attorno al PG ce ne sono sempre 16 m (uguale nello shader)
const TEXEL := TILE / SIDE
const LOOKS := 3                 ## varianti di ogni timbro
const TIP := 9                   ## variante che chiude un solco davanti (gli altri pezzi sono aperti ai due capi)
const BOUGH := 0.66              ## mezza lunghezza (m) di un ramo stampato
const PER_TILE := 200            ## segni tenuti per riquadro: oltre, i più vecchi sono comunque coperti
const LEAST_SNOW := 0.12         ## neve mostrata da cui le orme si vedono
const FILL := 32.0               ## la neve che cade riempie un segno in tanti scatti d'orologio (uguale nello shader)…
const FILL_SECONDS := 90.0       ## …cioè in tanti secondi, nella bufera piena
const UPLOADS := 3               ## riquadri rimandati alla GPU a fotogramma

const TROD_CELL := 0.5           ## metri per punto della mappa larga
const TROD_SIDE := 192           ## 96 m di lato (TROD_SPAN nello shader)
const RECOVERY := 240.0          ## secondi in cui l'erba schiacciata del tutto si rialza
const TROD_EVERY := 0.12         ## secondi fra un aggiornamento e l'altro

## `half` mezza larghezza e mezza lunghezza (m) della parte dritta, `r` raggio attorno; `deep` quanto affonda (1 = fino al suolo),
## `rim` bordo sollevato e `wide` quanto è largo; `open` = solo i fianchi (solchi, un pezzo dopo l'altro); `vary` quanto cambia di
## misura da una variante all'altra; `turns` in quante direzioni è pronto; `tread` raggio in cui schiaccia l'erba e `weight` quanto.
const SHAPES := {
	Kind.BOOT: {half = Vector2(0.0, 0.1), r = 0.085, deep = 1.0, rim = 0.34, wide = 0.075, wall = 0.05, turns = 32, tread = 0.5, weight = 0.3},
	Kind.PAW: {half = Vector2(0.0, 0.02), r = 0.062, deep = 0.9, rim = 0.28, wide = 0.055, wall = 0.045, turns = 16, tread = 0.4, weight = 0.12},
	Kind.BIG_PAW: {half = Vector2(0.0, 0.06), r = 0.13, deep = 1.0, rim = 0.4, wide = 0.09, wall = 0.06, turns = 16, tread = 0.6, weight = 0.35},
	Kind.BODY: {half = Vector2(0.1, 0.55), r = 0.3, deep = 0.55, rim = 0.3, wide = 0.16, wall = 0.16, turns = 8, tread = 1.0, weight = 0.9},
	Kind.FURROW: {half = Vector2(0.0, 0.2), r = 0.27, deep = 0.5, rim = 0.4, wide = 0.15, wall = 0.12, open = true, turns = 16, tread = 0.6, weight = 0.5},
	Kind.TRUNK: {half = Vector2(0.0, 0.3), r = 0.17, deep = 1.0, rim = 0.45, wide = 0.14, wall = 0.08, open = true, turns = 16, tread = 0.6, weight = 0.8},
	Kind.BRANCH: {bough = true, turns = 16, tread = 0.4, weight = 0.4},   # ha la sua forma: `_press_bough`
	Kind.HEAP: {half = Vector2(0.02, 0.02), r = 0.15, deep = -0.8, rim = 0.0, wide = 0.12, wall = 0.2, vary = 0.4, turns = 1, tread = 0.0, weight = 0.0},
}

static var here: GroundMarks               ## quella della mappa di adesso (null = al chiuso, o niente mappa)
static var muted := false                  ## niente segni: il riscaldamento del caricamento colpisce alberi finti
static var _stamps: Dictionary[int, Stamp] = {}
static var _white: ImageTexture            ## calpestato di quando non c'è una mappa: niente
static var _task := -1                     ## chi prepara i timbri mentre si carica
static var _enough := false
static var _library := false               ## timbri già preparati tutti

var terrain: Terrain3D
var _wind: Node
var _player: Node3D
var _marks: Dictionary[Vector2i, Array] = {}   ## riquadro → segni [timbro, angolo in punti, orologio]
var _images: Array[Image] = []                 ## uno per strato
var _cells: Array[Vector2i] = []               ## riquadro che c'è adesso in ogni strato
var _blank: Array[bool] = []                   ## strato senza niente
var _texture: Texture2DArray
var _dirty: Dictionary[int, bool] = {}         ## strati cambiati, da rimandare
var _stale: Dictionary[int, bool] = {}         ## strati passati a un altro riquadro, da ristampare
var _center := Vector2i(1 << 20, 0)
var _clock := 0.0                              ## neve caduta dall'inizio, in scatti (0–255 nell'alfa della mappa)
var _clock_sent := -1.0
var _count := 0
var _trod := PackedByteArray()
var _trod_texture: ImageTexture
var _trod_dirty := false
var _trod_wait := 0.0
var _touched := PackedInt32Array()
var _next := 0
var _rested := 0.0
var _rise := 0


class Stamp:
	var image: Image
	var mask: Image
	var size := 0
	var clock := -1


## Un segno in `at` (mondo), girato di `yaw` (0 = verso +Z). Al chiuso niente.
static func leave(kind: Kind, at: Vector3, yaw := 0.0) -> void:
	if here:
		here._leave(kind, at, yaw)


## Le zampe o i piedi che toccano terra adesso: fra `bones` i più bassi, a meno di `slack` metri dal più basso.
static func tread(skeleton: Skeleton3D, bones: PackedInt32Array, kind: Kind, yaw: float, slack := 0.05) -> void:
	if here == null or bones.is_empty():
		return
	var at: Array[Vector3] = []
	var low := INF
	for b in bones:
		at.append(skeleton.global_transform * skeleton.get_bone_global_pose(b).origin)
		low = minf(low, at.back().y)
	for p in at:
		if p.y < low + slack:
			here._leave(kind, p, yaw)
			Flurry.kick(p, yaw)


## Solco da `from` ad `to` (rotolata, corpo che scivola, tronco abbattuto). Chi lo allunga un pezzo alla volta chiude solo il primo
## capo (`starts`) e l'ultimo (`ends`).
static func drag(kind: Kind, from: Vector3, to: Vector3, starts := true, ends := true) -> void:
	if here == null:
		return
	var way := to - from
	way.y = 0.0
	var yaw := atan2(way.x, way.z)
	var step: float = SHAPES[kind].half.y * 1.6
	for i in ceili(way.length() / step) + 1:
		here._leave(kind, from + way.normalized() * minf(step * i, way.length()), yaw)
	if starts:
		here._leave(kind, from, yaw + PI, true)
	if ends:
		here._leave(kind, to, yaw, true)


func _init(on: Terrain3D) -> void:
	terrain = on
	name = "GroundMarks"
	for i in GRID * GRID:
		var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		_wipe(image)
		_images.append(image)
		_cells.append(Vector2i(1 << 20, 0))
		_blank.append(true)
	_texture = Texture2DArray.new()
	_texture.create_from_images(_images)
	terrain.material.set_shader_param(&"marks_map", _texture)
	_trod.resize(TROD_SIDE * TROD_SIDE)
	_trod.fill(255)
	_trod_texture = ImageTexture.create_from_image(_trod_image())


func _enter_tree() -> void:
	here = self
	_wind = get_parent().get_node_or_null(^"Ambience/Wind")
	RenderingServer.global_shader_parameter_set(&"trod_map", _trod_texture)
	if _task < 0 and not _library and DisplayServer.get_name() != "headless":
		_enough = false
		_task = WorkerThreadPool.add_task(_prepare, false, "Timbri delle orme")


func _exit_tree() -> void:
	if here == self:
		here = null
	if _white == null:
		var image := Image.create_empty(1, 1, false, Image.FORMAT_R8)
		image.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set(&"trod_map", _white)
	_enough = true
	_adopt({})


func _process(delta: float) -> void:
	_snow_falls(delta)
	_follow()
	_send()
	_spring_back(delta)


func _leave(kind: Kind, at: Vector3, yaw: float, tip := false) -> void:
	var shape: Dictionary = SHAPES[kind]
	if shape.weight > 0.0 and not muted:
		_press(at, shape.tread, shape.weight)
	if muted or get_node(^"/root/Seasons").snow_shown < LEAST_SNOW:
		return
	_count += 1
	var key := kind * 1000 + posmod(roundi(yaw / TAU * shape.turns), shape.turns) * 10 + (TIP if tip else _count % LOOKS)
	var stamp := _stamp(key)
	var corner := Vector2i((Vector2(at.x, at.z) / TEXEL).floor()) - Vector2i.ONE * (stamp.size / 2)
	var mark := [key, corner, _clock]
	var first := Vector2i((Vector2(corner) / SIDE).floor())
	var last := Vector2i((Vector2(corner + Vector2i.ONE * (stamp.size - 1)) / SIDE).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell := Vector2i(x, y)
			var list: Array = _marks.get_or_add(cell, [])
			if list.size() >= PER_TILE:
				list.pop_front()
			list.append(mark)
			var layer := _layer(cell)
			if _cells[layer] == cell and not _stale.has(layer):
				_put(layer, mark)
				_dirty[layer] = true


func _put(layer: int, mark: Array) -> void:
	var stamp := _stamp(mark[0])
	var clock := int(mark[2])
	if stamp.clock != clock:   # l'orologio sta nell'alfa di ogni punto del timbro
		stamp.clock = clock
		var bytes := stamp.image.get_data()
		for i in range(3, bytes.size(), 4):
			bytes[i] = clock
		stamp.image.set_data(stamp.size, stamp.size, false, Image.FORMAT_RGBA8, bytes)
	_images[layer].blit_rect_mask(stamp.image, stamp.mask, Rect2i(0, 0, stamp.size, stamp.size), mark[1] - _cells[layer] * SIDE)
	_blank[layer] = false


## La finestra di riquadri attorno al PG: quelli che ne escono passano a chi entra dall'altra parte.
func _follow() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
		if _player == null:
			return
	var center := Vector2i((Vector2(_player.global_position.x, _player.global_position.z) / TILE).floor())
	if center == _center:
		return
	_center = center
	for y in GRID:
		for x in GRID:
			var cell := center + Vector2i(x, y) - Vector2i.ONE * (GRID / 2)
			var layer := _layer(cell)
			if _cells[layer] != cell:
				_cells[layer] = cell
				if not _blank[layer] or _marks.has(cell):
					_stale[layer] = true


func _send() -> void:
	var left := UPLOADS if _stale.size() < GRID * 3 else GRID * GRID   # appena arrivati o spostati lontano: tutto subito
	for layer: int in _stale.keys():
		if left <= 0:
			return
		left -= 1
		_redraw(layer)
		_stale.erase(layer)
		_dirty.erase(layer)
		_texture.update_layer(_images[layer], layer)
	for layer: int in _dirty.keys():
		if left <= 0:
			return
		left -= 1
		_dirty.erase(layer)
		_texture.update_layer(_images[layer], layer)


func _redraw(layer: int) -> void:
	_wipe(_images[layer])
	_blank[layer] = true
	for mark: Array in _marks.get(_cells[layer], []):
		if _clock - mark[2] < FILL:
			_put(layer, mark)


## La neve che cade manda avanti l'orologio dei segni. Prima che l'alfa finisca si riparte da capo, coi soli segni ancora visibili.
func _snow_falls(delta: float) -> void:
	if _wind and _wind.snowfall > 0.0:
		_clock += _wind.snowfall * delta * FILL / FILL_SECONDS
	if _clock > 240.0:
		var cut := _clock - FILL
		for cell: Vector2i in _marks.keys():
			var fresh := _marks[cell].filter(func(mark: Array) -> bool: return mark[2] > cut)
			_marks[cell] = fresh.map(func(mark: Array) -> Array: return [mark[0], mark[1], mark[2] - cut])
		_clock -= cut
		for layer in _images.size():
			if not _blank[layer]:
				_redraw(layer)
				_texture.update_layer(_images[layer], layer)
	if absf(_clock - _clock_sent) >= 0.2:
		_clock_sent = _clock
		terrain.material.set_shader_param(&"marks_clock", _clock)


# --- calpestato -----------------------------------------------------------

func _press(at: Vector3, radius: float, weight: float) -> void:
	var c := Vector2(at.x, at.z) / TROD_CELL + Vector2.ONE * (TROD_SIDE * 0.5 - 0.5)
	var r := radius / TROD_CELL
	for y in range(maxi(ceili(c.y - r), 0), mini(floori(c.y + r), TROD_SIDE - 1) + 1):
		for x in range(maxi(ceili(c.x - r), 0), mini(floori(c.x + r), TROD_SIDE - 1) + 1):
			var near := 1.0 - Vector2(x, y).distance_to(c) / (r + 0.5)
			if near <= 0.0:
				continue
			var i := y * TROD_SIDE + x
			if _trod[i] == 255:
				_touched.append(i)
			_trod[i] = maxi(_trod[i] - int(255.0 * weight * minf(near * 1.6, 1.0)), 0)
			_trod_dirty = true


## Quanto è calpestato un punto, 0–1.
func trodden(at: Vector3) -> float:
	var x := roundi(at.x / TROD_CELL + TROD_SIDE * 0.5 - 0.5)
	var y := roundi(at.z / TROD_CELL + TROD_SIDE * 0.5 - 0.5)
	return 1.0 - _trod[y * TROD_SIDE + x] / 255.0 if x >= 0 and y >= 0 and x < TROD_SIDE and y < TROD_SIDE else 0.0


## L'erba si rialza piano: ogni giro dell'elenco toglie `_rise`, pochi punti a fotogramma.
func _spring_back(delta: float) -> void:
	_rested = 0.0 if _touched.is_empty() else _rested + delta
	for n in mini(80, _touched.size()):
		if _next >= _touched.size():
			_next = 0
			_rise = int(_rested * 255.0 / RECOVERY)
			_rested -= _rise * RECOVERY / 255.0
		if _rise == 0:
			_next = _touched.size()
			break
		var i := _touched[_next]
		_trod[i] = mini(_trod[i] + _rise, 255)
		_trod_dirty = true
		if _trod[i] == 255:
			_touched[_next] = _touched[-1]
			_touched.resize(_touched.size() - 1)
		else:
			_next += 1
	_trod_wait -= delta
	if _trod_dirty and _trod_wait <= 0.0:
		_trod_wait = TROD_EVERY
		_trod_dirty = false
		_trod_texture.update(_trod_image())


func _trod_image() -> Image:
	return Image.create_from_data(TROD_SIDE, TROD_SIDE, false, Image.FORMAT_R8, _trod)


# --- timbri ---------------------------------------------------------------

static func _layer(cell: Vector2i) -> int:
	return posmod(cell.x, GRID) + posmod(cell.y, GRID) * GRID


static func _wipe(image: Image) -> void:
	image.fill(Color8(128, 128, 128, 0))


static func _stamp(key: int) -> Stamp:
	if not _stamps.has(key):
		_stamps[key] = _make(SHAPES[key / 1000], key % 1000 / 10, key % 10)
	return _stamps[key]


## Prepara tutti i timbri in un thread (~1 s sul PC): uno grande fatto al momento sarebbe uno scatto. Se ne serve uno prima, si fa lì.
static func _prepare() -> void:
	var made: Dictionary[int, Stamp] = {}
	for kind: int in SHAPES:
		for turn: int in SHAPES[kind].turns:
			for look: int in [0, 1, 2, TIP] if SHAPES[kind].has("open") else [0, 1, 2]:
				if _enough:
					return
				made[kind * 1000 + turn * 10 + look] = _make(SHAPES[kind], turn, look)
	_adopt.call_deferred(made)


static func _adopt(made: Dictionary) -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_stamps.merge(made)
	_library = _library or not made.is_empty()


## Altezze del segno attorno al suo centro (−1 = schiacciato fino al suolo, + = sollevato), poi pendenze e mappa di dove copia.
static func _make(shape: Dictionary, turn: int, look: int) -> Stamp:
	var yaw: float = TAU * turn / shape.turns
	if shape.has("vary"):
		var grown: float = 1.0 + shape.vary * (look - 1)
		shape = shape.merged({half = shape.half * grown, r = shape.r * grown}, true)
	var reach: float = BOUGH + 0.2 if shape.has("bough") else Vector2(shape.half).length() + shape.r + shape.wide
	var n := ceili(reach / TEXEL) * 2 + 1
	var ahead := Vector2(sin(yaw), cos(yaw))
	var aside := Vector2(ahead.y, -ahead.x)
	var side := n + 2                      # un punto in più per lato, per le pendenze
	var high := PackedFloat32Array()
	high.resize(side * side)
	var inside := PackedByteArray()
	inside.resize(side * side)
	for y in side:
		for x in side:
			var p := Vector2(x - side / 2, y - side / 2) * TEXEL
			var q := Vector2(p.dot(aside), p.dot(ahead))
			if shape.has("bough"):
				var pressed := _press_bough(q, look)
				high[y * side + x] = pressed.x
				inside[y * side + x] = int(pressed.y)
				continue
			var rough: float = sin(q.x * 3.5 / shape.r + look * 2.1) * sin(q.y * 2.8 / shape.r + look * 4.7) * minf(shape.r * 0.22, 0.03)
			var d: float = absf(q.x) - shape.half.x
			if not shape.has("open"):
				d = Vector2(maxf(d, 0.0), maxf(absf(q.y) - shape.half.y, 0.0)).length()
			elif look == TIP and q.y > 0.0:
				d = q.length()
			elif absf(q.y) > shape.half.y:
				continue
			else:
				rough *= 1.0 - pow(q.y / shape.half.y, 2.0)   # i pezzi si danno il cambio senza denti
			d += rough - shape.r
			var floor_part := 1.0 - smoothstep(-shape.wall, 0.01, d)
			var rim: float = (d - shape.wide * 0.35) / (shape.wide * 0.45)
			high[y * side + x] = -shape.deep * floor_part + shape.rim * exp(-rim * rim) * (1.0 - floor_part)
			inside[y * side + x] = 1 if d < shape.wide else 0
	var bytes := PackedByteArray()
	var cover := PackedByteArray()
	bytes.resize(n * n * 4)
	cover.resize(n * n * 4)
	for y in n:
		for x in n:
			var i := (y + 1) * side + x + 1
			var o := (y * n + x) * 4
			bytes[o] = 128 + roundi(127.0 * clampf(high[i], -1.0, 1.0))
			bytes[o + 1] = 128 + roundi(127.0 * clampf(high[i + 1] - high[i - 1], -1.0, 1.0) * inside[i + 1] * inside[i - 1])
			bytes[o + 2] = 128 + roundi(127.0 * clampf(high[i + side] - high[i - side], -1.0, 1.0) * inside[i + side] * inside[i - side])
			cover[o + 3] = 255 * inside[i]
	var stamp := Stamp.new()
	stamp.size = n
	stamp.image = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, bytes)
	stamp.mask = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, cover)
	return stamp


## Un ramo posato: asse incurvato e getti inclinati in avanti, più corti verso la punta. Altezza del punto `q` (di lato, lungo il
## ramo) e 1 se il segno arriva fin lì.
static func _press_bough(q: Vector2, look: int) -> Vector2:
	const STEP := 0.135                    # fra un getto e l'altro
	q.x += 0.08 * sin(q.y * 2.4 + look * 2.0)
	var out := absf(q.x)
	var d := maxf(out - lerpf(0.034, 0.012, clampf(q.y / BOUGH * 0.5 + 0.5, 0.0, 1.0)), absf(q.y) - BOUGH)
	var half_step := 0.5 if q.x > 0.0 else 0.0
	var base := q.y - out * (0.62 + 0.55 * out)          # da dove parte il getto che passa di qui: si piega in avanti
	var k := roundf((base + BOUGH) / STEP - half_step)
	var from := (k + half_step) * STEP / (2.0 * BOUGH)   # 0 all'attacco del ramo, 1 in punta
	var press := 1.0
	var spread := 0.0
	if from > 0.1 and from < 1.0:
		var dice := absf(fmod(sin(k * 12.99 + half_step * 78.2 + look * 37.7) * 43758.5, 1.0))
		var long := 0.44 * pow(1.0 - from, 0.7) * smoothstep(0.02, 0.3, from) * (0.45 + 0.75 * dice)
		var twig := maxf(absf(base + BOUGH - (k + half_step) * STEP - (dice - 0.5) * 0.045) * 0.78 - lerpf(0.026, 0.010, clampf(out / long, 0.0, 1.0)), out - long)
		if twig < d:
			press = lerpf(0.35, 1.0, fmod(dice * 7.3, 1.0))   # non tutti toccano terra allo stesso modo
		d = minf(d, twig)
		spread = 1.0 - smoothstep(long * 0.5, long * 1.05, out)
	var floor_part := 1.0 - smoothstep(-0.028, 0.024, d)
	var rim := (d - 0.034) / 0.024
	var high := -lerpf(0.66, 0.38, clampf(out / 0.35, 0.0, 1.0)) * press * floor_part - 0.10 * spread * (1.0 - floor_part) + 0.08 * press * exp(-rim * rim) * (1.0 - floor_part)
	return Vector2(high, 1.0 if d < 0.07 or spread > 0.0 else 0.0)
