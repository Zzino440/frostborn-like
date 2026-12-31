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

var on_ground: Array[Vector2i] = []    ## caselle con qualcosa posato per terra (prove)
var _room: BarrowRoom
var _look: BarrowData
var _rng := RandomNumberGenerator.new()
var _lane: Dictionary[Vector2i, bool] = {}
var _road: Array[Vector2i] = [Vector2i.ZERO]       ## la strada più corta dall'ingresso all'uscita
var _used: Dictionary[Vector2i, bool] = {}
var _count: Dictionary[StringName, int] = {}


static func dress(room: BarrowRoom, seed_value: int) -> void:
	var decor := BarrowDecor.new()
	decor._room = room
	decor._look = BarrowKit.look
	decor._rng.seed = hash([seed_value, "arredo"])
	decor._dress()
	if decor._look.vein == BarrowData.Vein.STEPS:
		decor._leave_prints(hash([seed_value, "orme"]))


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
		_room.air.put(BarrowAir.Kind.DRIP, _over(inside), Vector2(0.018, 0.16), _look.shaft_color, 0.55, 0.0, _rng.randf())
	for i in roundi(_room.grown(_look.snow)):
		_room.air.put(BarrowAir.Kind.SNOW, _over(inside), Vector2.ONE * _rng.randf_range(0.022, 0.045), _look.shaft_color.lerp(Color.WHITE, 0.4), 0.8, 0.0, _rng.randf())


func _over(open: Array[Vector2i]) -> Vector3:
	return _room.at(open[_rng.randi_range(0, open.size() - 1)]) + Vector3(_rng.randf_range(-0.9, 0.9), 2.8, _rng.randf_range(-0.9, 0.9))


## Una crepa nel soffitto: il fascio, la chiazza a terra (cotta), il pulviscolo che ci balla dentro.
static func moonlight(room: BarrowRoom, where: Vector3, rng: RandomNumberGenerator) -> void:
	var size := rng.randf_range(0.8, 1.25)
	var tint := BarrowKit.look.shaft_color
	room.shafts.append(Vector4(where.x, where.z, size, 0.9))
	room.air.put(BarrowAir.Kind.SHAFT, where, Vector2(size * 2.6, CEILING * 1.35), tint, 0.2)
	for i in 12:
		var spot := where + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.6, 2.2), rng.randf_range(-0.3, 0.3))
		room.air.put(BarrowAir.Kind.DUST, spot, Vector2.ONE * rng.randf_range(0.018, 0.04), tint, 0.8, size * 0.45, rng.randf())


func _shuffle(list: Array[Vector2i]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var kept := list[i]
		list[i] = list[j]
		list[j] = kept
