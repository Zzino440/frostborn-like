class_name BarrowDecor
## Veste una stanza dei tumuli a partire dalla sua pianta (docs/dungeon.md → «Arredo»): cose basse lungo i muri e negli angoli, roba
## appesa, lumini, ossa, e l'aria (fasci di luna, pulviscolo, gocce, neve). Tutto si cuce nelle mesh della stanza, quindi non costa draw
## call; niente ha collisioni, quindi nessuno ci resta incastrato. Ha i suoi numeri a caso: bottino e nemici non cambiano.
## Cosa si mette lo dice `BarrowData.dressing` (pezzo → peso); dove, la tabella qui sotto. Un pezzo che il kit non ha si salta.

enum Where { WALL, CORNER, FLOOR, ON_WALL, HANGING }

## Pezzo → [posto, metri dal muro (a terra) o altezza (appeso), raggio del buio al piede, quanti al più per stanza, girato a caso]
## (da muro: origine sul filo del muro; d'angolo «cucito»: origine nello spigolo)
const PIECES: Dictionary[StringName, Array] = {
	&"bone_heap": [Where.CORNER, 0.75, 0.55, 2, true],
	&"antler_heap": [Where.CORNER, 0.75, 0.5, 2, true],
	&"skull_pile": [Where.CORNER, 0.55, 0.4, 2, true],
	&"candles": [Where.WALL, 0.42, 0.0, 5, true],
	&"shield_broken": [Where.WALL, 0.0, 0.3, 2, false],
	&"weapon_rack": [Where.WALL, 0.0, 0.45, 1, false],
	&"bench": [Where.WALL, 0.35, 0.5, 2, false],
	&"offering_table": [Where.WALL, 0.55, 0.7, 1, false],
	&"carved_post": [Where.CORNER, 0.4, 0.3, 3, false],
	&"coffin_closed": [Where.WALL, 0.55, 0.7, 2, false],
	&"coffin_open": [Where.WALL, 0.7, 0.7, 1, false],
	&"chain_lamp": [Where.HANGING, 0.0, 0.0, 1, true],
	&"banner": [Where.ON_WALL, 0.02, 0.0, 3, false],
	&"antlers": [Where.ON_WALL, 0.02, 0.0, 3, false],
	&"icicles": [Where.ON_WALL, 0.0, 0.0, 7, false],
	&"pelt": [Where.FLOOR, 0.9, 0.0, 1, true],
	&"cobweb": [Where.CORNER, 0.0, 0.0, 3, false],
	&"roots_floor": [Where.WALL, 0.0, 0.0, 4, false],
	&"rubble_slope": [Where.WALL, 0.0, 0.6, 2, false],
	&"rubble": [Where.CORNER, 0.75, 0.5, 2, true],
	&"ice_spikes": [Where.CORNER, 0.7, 0.55, 3, true],
	&"ice_block": [Where.CORNER, 0.75, 0.55, 1, true],
	&"ice_sheet": [Where.FLOOR, 0.0, 0.0, 3, true],
	&"anvil": [Where.WALL, 0.7, 0.45, 1, true],
	&"ingots": [Where.WALL, 0.45, 0.4, 2, false],
	&"slag_heap": [Where.CORNER, 0.8, 0.6, 3, true],
	&"crucible": [Where.WALL, 0.5, 0.35, 2, true],
	&"toadstools": [Where.CORNER, 0.45, 0.0, 3, true],
	&"standing_stone": [Where.CORNER, 0.6, 0.5, 2, false],
	&"standing_stone_fallen": [Where.FLOOR, 0.0, 0.6, 1, true],
	&"puddle": [Where.FLOOR, 0.0, 0.0, 3, true],
	&"urn_heap": [Where.CORNER, 0.75, 0.5, 2, true],
	&"statue": [Where.CORNER, 0.6, 0.5, 2, false],
}
const DIAGONAL: Array[StringName] = [&"cobweb"]     ## nascono nello spigolo a nord-ovest: si girano con l'angolo
const LIGHTS: Dictionary[StringName, float] = {     ## pezzo → forza della sua luce, una sola anche con sei candele (le fiammelle: BarrowRoom.WICKS)
	&"candles": 0.8,
	&"chain_lamp": 0.8,
	&"crucible": 0.8,
	&"offering_table": 0.55,
	&"slag_heap": 0.45,
}
const KEEP_CLEAR := "EXYJHvdAV123Ct*$bfDRG+&~-=mic"   ## su queste caselle, e accanto, niente per terra
const TRAPS := "vdAV~="                        ## qui sopra niente nemmeno nell'aria
const TO_SEE := "P123tCD4567"                  ## un raggio di luna non ci passa davanti: pilastri, cose da leggere o da usare, scene
const CEILING := 3.4
const MOST := 11000                            ## triangoli di detriti per stanza, al più: prima la terra ai muri, poi il resto
const BANKED := "#TF"                          ## muri contro cui si ammucchia la terra: mai davanti a chi dorme, ai loculi, ai segni, ai dardi
const FACED: Array[Vector2i] = [BarrowRoom.NORTH, BarrowRoom.EAST, BarrowRoom.WEST]       ## il piede di quelli a sud dalla camera non si vede mai
const SPARED: Dictionary[StringName, float] = {&"candles": 0.4, &"pelt": 1.0, &"ice_sheet": 1.0, &"puddle": 1.1}       ## pezzo → raggio che la terra non copre
## Le manciate di ogni luogo → peso (pezzi `litter_<nome>_<quale>`, tools/blender/barrow_kit/litter.py). Le cripte: che cosa c'è lì attorno
const SPILLS: Dictionary[StringName, Dictionary] = {
	&"hunter": {"chips": 1.0, "gravel": 0.8, "twigs": 1.6, "bones": 0.7},
	&"smith": {"chips": 1.0, "gravel": 0.8, "slag": 1.6, "sherds": 0.3},
	&"frost": {"chips": 1.0, "gravel": 0.8, "ice": 0.7, "bones": 0.4},
	&"nameless": {"gravel": 1.0, "chips": 0.5, "reeds": 1.5, "bones": 0.8, "sherds": 0.6},
	&"moss": {"chips": 1.0, "gravel": 0.6, "twigs": 1.0, "bones": 0.9, "sherds": 0.5},
	&"ash": {"chips": 1.0, "gravel": 1.0, "sherds": 1.0, "bones": 0.8},
	&"rime": {"chips": 1.0, "gravel": 0.9, "bones": 0.9, "ice": 0.3},
}
const CRYPTS: Array[StringName] = [&"moss", &"ash", &"rime"]       ## nell'ordine di CryptFigure.Look

var on_ground: Array[Vector2i] = []    ## caselle con qualcosa posato per terra (prove)
var _room: BarrowRoom
var _look: BarrowData
var _rng := RandomNumberGenerator.new()
var _lane: Dictionary[Vector2i, bool] = {}
var _road: Array[Vector2i] = [Vector2i.ZERO]       ## la strada più corta dall'ingresso all'uscita
var _used: Dictionary[Vector2i, bool] = {}
var _count: Dictionary[StringName, int] = {}
var _feet: Array[Vector3] = []         ## quello che sta posato per terra: x, z e raggio (in y)
var _wet: Array[Vector3] = []          ## da dove cadono le gocce
var _spared: Array[Vector3] = []       ## quello che la terra non deve coprire (SPARED): x, z e raggio (in y)
var _seed := 0
var _spare := MOST                     ## triangoli che avanzano per i detriti
var _heaps := FastNoiseLite.new()      ## dove la terra si è ammucchiata di più, a tratti di qualche metro


static func dress(room: BarrowRoom, seed_value: int) -> void:
	var decor := BarrowDecor.new()
	decor._room = room
	decor._look = BarrowKit.look
	decor._rng.seed = hash([seed_value, "arredo"])
	decor._dress()
	if decor._look.vein == BarrowData.Vein.STEPS:
		decor._leave_prints(hash([seed_value, "orme"]))
	decor._litter(hash([seed_value, "detriti"]))


func _dress() -> void:
	_find_lane()
	var spots: Array[Vector2i] = []
	for cell in _room.cells:
		if _free(cell):
			spots.append(cell)
	_shuffle(spots)
	for cell in spots:
		var sides := _walls(cell)
		if sides.is_empty():
			if _rng.randf() < 0.1:
				_place(cell, Where.FLOOR, [])
			continue
		var corner := sides.size() > 1
		var tight := sides.any(func(side: Vector2i) -> bool: return _room.cells.get(cell - side, "#") in "PBpl")      # dietro un pilastro ci si passa
		if corner and _rng.randf() < _look.rough * 0.5 and not tight:
			_boulder(cell, sides)
		elif _rng.randf() < _look.clutter * (1.5 if corner else 0.75):        # gli angoli si riempiono prima
			_place(cell, Where.CORNER if corner else Where.WALL, sides)
	for cell in _room.cells:                     # appeso ai muri: anche lungo il passaggio, che sta in alto
		if _room.is_solid(cell) or _room.cells[cell] in BarrowRoom.HIDDEN + BarrowTale.MARKS:
			continue
		for side: Vector2i in [BarrowRoom.NORTH, BarrowRoom.EAST, BarrowRoom.WEST]:
			if _room.cells.get(cell + side, "") == "#" and _rng.randf() < _look.clutter * 0.3:
				_place(cell, Where.ON_WALL, [side])
	_air()


## Casella dove si può posare qualcosa: pavimento vuoto, fuori dal passaggio, lontano da trappole, porte e cose da usare.
func _free(cell: Vector2i) -> bool:
	if _room.cells[cell] != "." or _lane.has(cell):
		return false
	for x in range(-1, 2):
		for y in range(-1, 2):
			if _room.cells.get(cell + Vector2i(x, y), "#") in KEEP_CLEAR:
				return false
	return true


func _walls(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for side: Vector2i in [BarrowRoom.NORTH, BarrowRoom.EAST, BarrowRoom.WEST, BarrowRoom.SOUTH]:
		if _room.is_solid(cell + side) and not _room.cells.get(cell + side, "#") in "NnSKVq":
			out.append(side)
	if out.size() == 2 and out[0] == -out[1]:      # un corridoio non è un angolo
		out.resize(1)
	if out.size() > 1 and _room.cell_at(_inside(_nook(cell, out[0], out[1]), 0.6)) != cell:       # né lo è dove il contorno si piega in fuori
		out.resize(1)
	return out


## Il passaggio dall'ingresso all'uscita (e alle ali), largo due caselle: la strada più corta e la casella accanto.
func _find_lane() -> void:
	var goals: Array = [_room.exit_cell] + _room.spot("Y") + _room.spot("J")
	var from: Dictionary[Vector2i, Vector2i] = {Vector2i.ZERO: Vector2i.ZERO}
	var line: Array[Vector2i] = [Vector2i.ZERO]
	while not line.is_empty() and not goals.all(func(goal: Vector2i) -> bool: return from.has(goal)):
		var cell: Vector2i = line.pop_front()
		for side: Vector2i in [BarrowRoom.NORTH, BarrowRoom.EAST, BarrowRoom.WEST, BarrowRoom.SOUTH]:
			var next := cell + side
			if not from.has(next) and not _room.is_solid(next) and not _room.cells[next] in "PplBfDCt123HR~mic" + BarrowTale.MARKS:
				from[next] = cell
				line.append(next)
	for goal: Vector2i in goals:
		var at := goal
		while from.has(at) and at != Vector2i.ZERO:
			if goal == _room.exit_cell:
				_road.insert(1, at)
			_lane[at] = true
			var step := from[at] - at
			var beside := Vector2i(absi(step.y), absi(step.x))
			_lane[at + beside if not _room.is_solid(at + beside) and not _room.cells[at + beside] in BarrowTale.MARKS else at - beside] = true
			at = from[at]
	_lane[Vector2i.ZERO] = true


## Orme come quelle del PG, di chi è sceso prima: vanno tutte dal re, nessuna torna, e di stanza in stanza sono di meno. Mai sulle
## trappole: direbbero che lì si può passare.
func _leave_prints(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in roundi(_look.veins * lerpf(1.6, 0.4, _room.deep)):
		var way := Curve3D.new()
		var aside := Vector3(1.0, 0.0, 1.0) * rng.randf_range(-0.6, 0.6)
		for cell in _road:
			way.add_point(_room.at(cell) + aside + Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25)))
		var foot := 1.0
		var gone := rng.randf_range(0.3, 0.8)
		while gone < way.get_baked_length() - 0.3:
			var ahead := way.sample_baked(gone + 0.3) - way.sample_baked(gone - 0.3)
			var yaw := atan2(ahead.x, -ahead.z)
			var spot := way.sample_baked(gone) + Vector3(cos(yaw), 0.0, sin(yaw)) * 0.1 * foot
			var cell := _room.cell_at(spot)
			if rng.randf() > 0.1 and not cell in _room.pools and not _room.cells.get(cell, "#") in TRAPS:
				_room.add_print(spot, yaw + 0.13 * foot)
			foot = -foot
			gone += rng.randf_range(0.58, 0.68)


## Pesca fra i pezzi che stanno lì e lo cuce.
func _place(cell: Vector2i, where: Where, sides: Array) -> void:
	var total := 0.0
	var fit: Array[StringName] = []
	for piece in _look.dressing:
		var rule: Array = PIECES.get(piece, [])
		if rule.is_empty() or not BarrowKit.has_piece(piece) or _count.get(piece, 0) >= (roundi(_room.grown(rule[3])) if piece in _look.grows else rule[3]):
			continue
		if rule[0] == where or (where == Where.CORNER and rule[0] == Where.WALL) or (where == Where.FLOOR and rule[0] == Where.HANGING):
			fit.append(piece)
			total += _weight(piece)
	if fit.is_empty():
		return
	var draw := _rng.randf() * total
	var chosen := fit[-1]
	for piece in fit:
		draw -= _weight(piece)
		if draw <= 0.0:
			chosen = piece
			break
	var rule := PIECES[chosen]
	_count[chosen] = _count.get(chosen, 0) + 1
	_used[cell] = true
	if not rule[0] in [Where.ON_WALL, Where.HANGING]:
		on_ground.append(cell)
	var spot := _room.at(cell)
	var turn := 0.0
	if not sides.is_empty():
		var wall := _room.wall_at(cell, sides[0])
		turn = rad_to_deg(wall.basis.get_euler().y)
		var away: float = rule[1]
		match rule[0]:
			Where.ON_WALL:
				_room.add_wall(chosen, wall.translated_local(Vector3(0.0, 0.0, away)), cell, sides[0])
				return
			Where.CORNER:
				var nook := _nook(cell, sides[0], sides[1])
				if chosen in DIAGONAL:         # tesa fra i due muri, aperti quanto sono aperti
					_room.add_wall(chosen, nook, cell, sides[0])
					return
				spot = _inside(nook, away)
			_:
				spot = wall * Vector3(_rng.randf_range(-0.45, 0.45), 0.0, away)
	if rule[4]:
		turn = _rng.randf_range(0.0, 360.0)
	elif rule[0] == Where.WALL:
		turn += _rng.randf_range(-7.0, 7.0)
	var size := _rng.randf_range(0.9, 1.08)
	_room.add_piece(chosen, spot, turn, false, size)
	if rule[2] > 0.0:
		_room.shades.append(Vector4(spot.x, spot.z, rule[2], 0.0))
		_feet.append(Vector3(spot.x, rule[2], spot.z))
	if SPARED.has(chosen):
		_spared.append(Vector3(spot.x, SPARED[chosen], spot.z))
	if LIGHTS.has(chosen):
		_room.add_glim(spot, LIGHTS[chosen], 0.0)
		_room.add_wicks(chosen, Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size), spot))


func _weight(piece: StringName) -> float:
	return _room.grown(_look.dressing[piece]) if piece in _look.grows else _look.dressing[piece]


## Un masso venuto giù in un angolo: è l'unica cosa che ferma chi cammina, tonda e contro i muri.
func _boulder(cell: Vector2i, sides: Array[Vector2i]) -> void:
	var size := _rng.randf_range(0.85, 1.25)
	var spot := _inside(_nook(cell, sides[0], sides[1]), 0.5 * size)
	_room.add_piece("boulder_%d" % _rng.randi_range(0, 2), spot, _rng.randf_range(0.0, 360.0), false, size)
	_room.add_post(spot, 0.42 * size, 1.0)
	_feet.append(Vector3(spot.x, 0.55 * size, spot.z))
	on_ground.append(cell)


## Il punto a `away` metri da tutti e due i muri di uno spigolo.
func _inside(nook: Transform3D, away: float) -> Vector3:
	return nook * (Vector3(away, 0.0, away) / nook.basis.determinant())


## Lo spigolo fra due muri: X lungo uno, Z lungo l'altro (com'è fatta la ragnatela, nata nell'angolo a nord-ovest).
func _nook(cell: Vector2i, side: Vector2i, other: Vector2i) -> Transform3D:
	var corner := cell + Vector2i(maxi(side.x + other.x, 0), maxi(side.y + other.y, 0))
	var from := _room.knot(corner)
	var a := (_room.knot(corner - other) - from).normalized()        # lungo il primo muro ci si allontana dal secondo
	var b := (_room.knot(corner - side) - from).normalized()
	if a.cross(b) < 0.0:
		var kept := a
		a = b
		b = kept
	return Transform3D(Basis(Vector3(a.x, 0.0, a.y), Vector3.UP, Vector3(b.x, 0.0, b.y)), Vector3(from.x, 0.0, from.y))


# --- aria -------------------------------------------------------------------------------------------------------------------------------

func _air() -> void:
	var open: Array[Vector2i] = []
	for cell in _room.cells:
		if not _room.is_solid(cell) and not _room.cells[cell] in BarrowRoom.HIDDEN + BarrowRoom.SIDE + "PEXYJ":        # sotto un tetto ancora chiuso si vedrebbe nel nero
			var near_trap := false
			for side: Vector2i in [Vector2i.ZERO, BarrowRoom.NORTH, BarrowRoom.EAST, BarrowRoom.WEST, BarrowRoom.SOUTH]:
				near_trap = near_trap or _room.cells.get(cell + side, "#") in TRAPS
			if not near_trap:
				open.append(cell)
	if open.is_empty():
		return
	_shuffle(open)
	var beams := int(_look.shafts) + (1 if _rng.randf() < fmod(_look.shafts, 1.0) else 0)
	var lit: Array[Vector2i] = []
	for cell in open:
		if lit.size() >= beams:
			break
		var place := _room.at(cell)
		if [Vector2i.ZERO, BarrowRoom.NORTH, BarrowRoom.NORTH * 2].any(func(up: Vector2i) -> bool: return _room.cells.get(cell + up, "#") in TO_SEE) \
				or _room.shafts.any(func(other: Vector4) -> bool: return Vector2(other.x - place.x, other.y - place.z).length() < 5.0):
			continue                       # il fascio sale verso nord: passerebbe davanti a pilastri, scene e cose da leggere, o accanto a quello di una scena
		if _room.torches.any(func(at: Vector3) -> bool: return BarrowTrap.flat(at, place) < 3.2) \
				or lit.any(func(other: Vector2i) -> bool: return (other - cell).length() < 3.0) or (cell - _room.exit_cell).length() < 2.5 or _room.is_solid(cell + BarrowRoom.EAST):
			continue                       # la luna si vede lontano dai fuochi, non sta davanti alla porta, e pende: accanto al muro a est ne uscirebbe
		lit.append(cell)
		moonlight(_room, place, _rng)
	var inside: Array[Vector2i] = []       # in alto accanto ai muri di lato, o a sud, starebbero nel nero
	inside.assign(open.filter(func(cell: Vector2i) -> bool:
		return not (_room.is_solid(cell + BarrowRoom.EAST) or _room.is_solid(cell + BarrowRoom.WEST) or _room.is_solid(cell + BarrowRoom.SOUTH))))
	if inside.is_empty():
		inside = open
	for i in roundi(_room.grown(_look.drips)):
		_wet.append(_over(inside))
		_room.air.put(BarrowAir.Kind.DRIP, _wet[-1], Vector2(0.018, 0.16), _look.shaft_color, 0.55, 0.0, _rng.randf())
	for i in roundi(_room.grown(_look.snow)):
		_room.air.put(BarrowAir.Kind.SNOW, _over(inside), Vector2.ONE * _rng.randf_range(0.022, 0.045), _look.shaft_color.lerp(Color.WHITE, 0.4), 0.8, 0.0, _rng.randf())


func _over(open: Array[Vector2i]) -> Vector3:
	return _room.at(open[_rng.randi_range(0, open.size() - 1)]) + Vector3(_rng.randf_range(-0.9, 0.9), 2.8, _rng.randf_range(-0.9, 0.9))


## Una crepa nel soffitto: due lame larghe una nell'altra, ognuna col suo piede, la sua altezza e le sue righe (una sola erano righe dritte tutte
## uguali), le chiazze a terra (cotte), il pulviscolo che ci balla dentro. Da `rng` si pesca quanto prima: chi lo passa ci sceglie anche altro.
static func moonlight(room: BarrowRoom, where: Vector3, rng: RandomNumberGenerator) -> void:
	var size := rng.randf_range(0.8, 1.25)
	var tint := BarrowKit.look.shaft_color
	var own := RandomNumberGenerator.new()
	own.seed = hash([where.snappedf(0.1), room.cells.size()])
	var beside := where + Vector3(own.randf_range(0.35, 0.75) * (1.0 if own.randf() < 0.5 else -1.0), 0.0, own.randf_range(-0.6, 0.3))
	room.shafts.append(Vector4(where.x, where.z, size, 0.9))
	room.shafts.append(Vector4(beside.x, beside.z, size * 0.6, 0.45))
	room.air.put(BarrowAir.Kind.SHAFT, where, Vector2(size * own.randf_range(2.2, 2.9), CEILING * own.randf_range(1.25, 1.5)), tint, own.randf_range(0.075, 0.11), 0.0, own.randf())
	room.air.put(BarrowAir.Kind.SHAFT, beside, Vector2(size * own.randf_range(1.3, 1.9), CEILING * own.randf_range(0.95, 1.2)), tint, own.randf_range(0.07, 0.11), 0.0, own.randf())
	for i in 12:
		var spot := where + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.6, 2.2), rng.randf_range(-0.3, 0.3))
		room.air.put(BarrowAir.Kind.DUST, spot, Vector2.ONE * rng.randf_range(0.018, 0.04), tint, 0.8, size * 0.45, rng.randf())

# --- detriti ----------------------------------------------------------------------------------------------------------------------------

## Quello che si ammucchia da solo: terra contro i muri, negli angoli e attorno a quello che sta in piedi, polvere dove non passa nessuno,
## bagnato sotto le gocce, manciate di cose piccole dove finirebbero davvero. Il passaggio resta pulito. Ogni posto ha il suo seme: un
## mucchio in più non sposta quelli dopo, e la stanza di `dress` resta quella di prima.
func _litter(seed_value: int) -> void:
	_seed = seed_value
	_heaps.seed = seed_value
	_heaps.frequency = 0.28
	var open: Array[Vector2i] = []
	for cell in _room.cells:
		if not _room.is_solid(cell) and not _room.cells[cell] in KEEP_CLEAR:
			open.append(cell)
	for cell in open:
		_heap_up(cell)
	_skirts()
	_soak()
	_fall_in()
	for foot in _feet:
		for k in 2:
			var rng := _own("piede", [foot, k])
			_spill(Vector3(foot.x, 0.0, foot.z) + _around(rng, foot.y + rng.randf_range(0.0, 0.4)), rng)
	for cell in open:
		_sweep(cell)
	_blow_in()
	for cell in open:
		_settle(cell)


## Il caso di un posto solo.
func _own(what: String, where: Variant) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, what, where])
	return rng


func _around(rng: RandomNumberGenerator, away: float) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * away


## Posato in `where`, girato a caso e largo `size` volte il suo.
func _lay(where: Vector3, rng: RandomNumberGenerator, size := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(size, 1.0, size)), where)


## Cuce uno dei pezzi `litter_<kind>_<n>`, finché avanzano triangoli e se non copre quello che si deve vedere. `flat` = cose sparse a terra: non
## si prendono il buio del muro accanto.
func _drop(kind: String, place: Transform3D, rng: RandomNumberGenerator, flat := false) -> void:
	var many := 1
	while BarrowKit.has_piece("litter_%s_%d" % [kind, many]):
		many += 1
	var piece := "litter_%s_%d" % [kind, rng.randi_range(0, many - 1)]
	if not BarrowKit.has_piece(piece):
		return
	var mesh := BarrowKit.mesh(piece)
	var reach := mesh.get_aabb().size.x * 0.5 * place.basis.x.length()
	if _spared.any(func(one: Vector3) -> bool: return Vector2(one.x - place.origin.x, one.z - place.origin.z).length() < one.y + reach):
		return
	_spare -= mesh.surface_get_array_index_len(0) / 3
	if _spare < 0:
		return
	if flat:
		_room.add_piece(piece, place.origin, rad_to_deg(place.basis.get_euler().y), false, place.basis.x.length(), true)
	else:
		_room.add_wall(piece, place, _room.cell_at(place.origin), BarrowRoom.SOUTH)


## Contro questo lato di muro si può ammucchiare la terra?
func _banked(cell: Vector2i, side: Vector2i) -> bool:
	return not _room.is_solid(cell) and not _room.cells[cell] in KEEP_CLEAR and _room.cells.get(cell + side, "?") in BANKED \
			and _spared.all(func(one: Vector3) -> bool: return _room.cell_at(one) != cell)


## Quanta terra c'è a un capo di quel muro (`along` = da che parte): 1 tanta, 0 poca. Il muro accanto dice lo stesso, e i cumuli combaciano.
func _piled(cell: Vector2i, side: Vector2i, along: Vector2i) -> int:
	if _room.is_solid(cell + along):
		return int(_banked(cell, along))
	if not _banked(cell + along, side):
		return 0
	return int(_deep_at(Vector2(cell) + Vector2(side + along) * 0.5) > 0.5)


## Quanto si è ammucchiata la terra lì attorno (0–1): di più nei luoghi più ingombri.
func _deep_at(cell: Vector2) -> float:
	return clampf(0.5 + _heaps.get_noise_2d(cell.x, cell.y) * 1.1 + (_look.clutter - 0.55) * 0.5, 0.0, 1.0)


## La terra ai piedi dei muri di una casella, e nei suoi angoli.
func _heap_up(cell: Vector2i) -> void:
	for side in FACED:
		if not _banked(cell, side):
			continue
		var across := Vector2i(-side.y, side.x)          # a destra di chi guarda il muro (BarrowRoom.ends_of)
		var left := _piled(cell, side, -across)
		var right := _piled(cell, side, across)
		if left + right > 0 or _deep_at(Vector2(cell) + Vector2(side) * 0.5) > 0.42:
			_drop("bank_%d%d" % [left, right], Transform3D(_room._span(cell, side).basis, _room.wall_at(cell, side).origin), _own("muro", [cell, side]))
		var rng := _own("angolo", [cell, side])
		if across in FACED and _banked(cell, across) and rng.randf() < 0.85:
			var nook := _nook(cell, side, across)
			if _room.cell_at(_inside(nook, 0.6)) == cell:
				_drop("nook", nook, rng)


## Una gonna di terra attorno a quello che sta in piedi staccato dai muri.
func _skirts() -> void:
	for mark: String in ["P", "p", "l", "o", "B", "b", "f"]:
		for cell: Vector2i in _room.spot(mark):
			if _room.is_hidden(cell):
				continue
			var rng := _own("piede", cell)
			var size := rng.randf_range(0.95, 1.12) * (0.62 if mark in "Bbf" else 1.0)
			_drop("ring", _lay(_room.at(cell), rng, size), rng)
			if not mark in "Bbf":
				_feet.append(Vector3(_room.at(cell).x, 0.85, _room.at(cell).z))
	for cell: Vector2i in _room.spot("D"):
		for k in 4:                    # testa, piedi e fianchi di un sarcofago
			var rng := _own("fianco", [cell, k])
			var turn := Basis(Vector3.UP, k * PI * 0.5)
			var long := k % 2 == 1
			if rng.randf() < 0.8:
				_drop("lean", Transform3D(turn.scaled_local(Vector3(1.45 if long else 0.8, 1.0, 1.0)), _room.at(cell) + turn.z * (0.58 if long else 1.2) + turn.x * rng.randf_range(-0.25, 0.25)), rng)


## Dove gocciola la terra resta bagnata; fuori dal passaggio, dove ne cade tanta, ci si ferma l'acqua.
func _soak() -> void:
	for drop in _wet:
		var rng := _own("goccia", drop)
		var spot := Vector3(drop.x, 0.0, drop.z)
		var cell := _room.cell_at(spot)
		if _room.is_solid(cell) or _near(cell, KEEP_CLEAR):
			continue
		var pool := _look.damp > 0.4 and not _lane.has(cell) and rng.randf() < _look.damp
		_room.add_puddle(spot, rng.randf_range(0.42, 0.62) if pool else rng.randf_range(0.35, 0.7), 1.0 if pool else 0.34)
		_spare -= 120


## Da una crepa del soffitto viene giù anche altro: pietre, e un cuscino di quello che lì cade o cresce con la luce. In mezzo al passaggio solo
## roba da poco, di lato.
func _fall_in() -> void:
	for beam in _room.shafts:
		var where := Vector3(beam.x, 0.0, beam.y)
		var cell := _room.cell_at(where)
		if beam.z < 0.75 or beam.w <= 0.0 or _room.is_solid(cell) or _near(cell, KEEP_CLEAR):
			continue                       # la lama stretta, i lumini, la scala
		var rng := _own("crepa", where)
		if not _lane.has(cell):
			_drop("drift", _lay(where + _around(rng, 0.25), rng, beam.z), rng)
			_drop("chips", _lay(where + _around(rng, 0.45), rng), rng, true)
		for k in 2:
			_drop("gravel", _lay(where + _around(rng, beam.z + rng.randf_range(-0.2, 0.4)), rng), rng, true)


## Polvere sulle lastre e cuscini di quello che lì cade o cresce: lungo i muri e attorno a quello che sta in piedi, dove i piedi non puliscono.
func _settle(cell: Vector2i) -> void:
	if _lane.has(cell) or _near(cell, KEEP_CLEAR):
		return
	var rng := _own("polvere", cell)
	var still := 0.3 + 0.5 * _deep_at(Vector2(cell)) if _near(cell, BarrowRoom.SOLID + "Pplo") else 0.0
	for kind: String in ["drift", "dust", "dust"]:
		if rng.randf() < still:
			_drop(kind, _lay(_room.at(cell) + Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.8, 0.8)), rng, rng.randf_range(0.8, 1.25)), rng)


## Le manciate lungo i muri, a mucchietti: dove si ferma la terra si ferma il resto, e fra un mucchio e l'altro non c'è quasi niente.
func _sweep(cell: Vector2i) -> void:
	for side in FACED:
		if not _banked(cell, side):
			continue
		var rng := _own("manciata", [cell, side])
		var middle := rng.randf_range(-0.6, 0.6)
		for k in roundi(_deep_at(Vector2(cell) + Vector2(side) * 0.5) * 5.5 - 1.0):
			_spill(_room.wall_at(cell, side) * Vector3(middle + rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(0.35, 0.5) if _lane.has(cell) else rng.randf_range(0.45, 1.15)), rng)


func _spill(spot: Vector3, rng: RandomNumberGenerator) -> void:
	var cell := _room.cell_at(spot)
	if _room.is_solid(cell) or _near(cell, KEEP_CLEAR):
		return
	var kinds := SPILLS[_look.tale if _look.tale else CRYPTS[_look.get(&"look") if &"look" in _look else 0]]       # senza né l'uno né l'altro: le stanze delle prove
	var draw := rng.randf() * float(kinds.values().reduce(func(sum: float, one: float) -> float: return sum + one, 0.0))
	for kind: String in kinds:
		draw -= kinds[kind]
		if draw <= 0.0:
			_drop(kind, _lay(spot, rng, rng.randf_range(0.85, 1.2)), rng, true)
			return


## Quello che il vento porta giù per la scala: foglie secche, o neve dove fuori c'è solo quella.
func _blow_in() -> void:
	if not _room.way_in:
		return
	for i in 14:
		var rng := _own("vento", i)
		var spot := Vector3(rng.randf_range(-2.6, 2.6), 0.0, 0.6 - absf(rng.randfn(0.0, 3.2)))
		var cell := _room.cell_at(spot)
		if not _room.is_solid(cell) and not _near(cell, TRAPS):
			_drop("drift" if _look.glitter > 0.0 else "leaves", _lay(spot, rng, rng.randf_range(0.8, 1.2)), rng, _look.glitter == 0.0)


## C'è uno di questi segni qui, o in una delle otto caselle attorno?
func _near(cell: Vector2i, marks: String) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			if _room.cells.get(cell + Vector2i(x, y), "#") in marks:
				return true
	return false


func _shuffle(list: Array[Vector2i]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var kept := list[i]
		list[i] = list[j]
		list[j] = kept
