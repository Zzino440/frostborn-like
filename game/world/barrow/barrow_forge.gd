class_name BarrowForge
extends BarrowTrap
## La fonderia del Fabbro (docs/dungeon.md → «La fonderia»): in fondo la fornace a testa di bestia, davanti il canale che ne esce, e per
## passarlo un ponte di grate (corto, con le vampate) o due di pietra (il giro lungo). Si entra che è spenta: tre colpi di martello, poi
## il metallo arriva e accende la stanza. Da lì respira coi mantici: a ogni colpo un'onda più calda corre nel canale e, quando passa
## sotto le grate, ne esce la vampata. Si vede arrivare.

const DEEP := -0.95                    ## dove sta il metallo, sotto il pavimento
const STEP := 0.5                      ## maglia della sua superficie (m)
const ARCH := -0.7                     ## sotto ponti e muri la roccia finisce qui: più in basso del piede dei muri, che spuntava grigio
const SHORE := 0.9                     ## metri dalla riva entro cui fa crosta
const SPEED := 5.5                     ## m/s della colata e delle onde
const FLOW := 0.4                      ## m/s della corrente
const SPILL := 2.9                     ## metri dalla gola della fornace a dove la colata tocca il canale
const BEAT := BarrowFire.QUIET + BarrowFire.WARN + BarrowFire.BURN      ## un colpo di mantice: il giro delle vampate
const STRIKES: Array[float] = [0.0, 0.62, 1.24]
const POUR := 2.0                      ## secondi dal primo colpo a quando esce il metallo
const BLADE: Array[Vector2] = [Vector2(-0.98, 0.42), Vector2(-0.74, 0.42), Vector2(-0.74, 0.55), Vector2(-0.62, 0.55), Vector2(-0.62, 0.45), Vector2(0.3, 0.47),
	Vector2(0.62, 0.36), Vector2(0.3, 0.25), Vector2(-0.62, 0.27), Vector2(-0.62, 0.17), Vector2(-0.74, 0.17), Vector2(-0.74, 0.3), Vector2(-0.98, 0.3)]    ## lo stampo della spada (foundry.py)

var mouth := Vector3.ZERO              ## centro della bocca, sul filo del muro (spazio della stanza)

var _rng := RandomNumberGenerator.new()
var _along: Dictionary[Vector2i, float] = {}      ## punto della maglia → metri dalla gola
var _end := 0.0                        ## il più lontano
var _lights: Array = []                ## [metri dalla gola, fuoco della stanza, forza]
var _run: Array[Vector3] = []          ## la strada della luce che corre con l'onda, fin sotto le grate
var _fire: BarrowFire
var _reach := 0.0                      ## metri dalla gola alle grate
var _lungs: Array[Node3D] = []
var _sparks: Array[int] = []           ## bagliore e scintille della colata, in `air`
var _time := -1.0                      ## da quando il PG è entrato; meno di zero = spenta
var _struck := 0
var _calm := 0.0                       ## quando il canale è pieno e cominciano i colpi di mantice
var _breath := 0
var _hum := AudioStreamPlayer3D.new()


## Da chiamare mentre la stanza si monta: cuce fornace, rive, metallo e attrezzi nelle sue mesh.
func build(seed_value: int) -> void:
	_rng.seed = hash([seed_value, "fonderia"])
	var pair := room.spot("O")
	mouth = (room.at(pair[0]) + room.at(pair[1])) * 0.5 + Vector3(0.0, 0.0, 1.0)
	room.add_piece("forge_mouth", mouth)
	room.add_piece("forge_straps", mouth, 0.0, true)
	for cell in room.cells:
		if _wet(cell):
			_bank(cell)
	_posts()
	_fill()
	_pour()
	room.melt.set_instance_shader_parameter(&"flood", 0.0)        # spento e vuoto
	_tools()
	_warm()
	_fire = BarrowFire.new()
	_fire.room = room
	for cell: Vector2i in room.spot("="):
		_fire.vents.append(room.to_global(room.at(cell)))
	_fire.halo = 0.35
	_fire.process_mode = Node.PROCESS_MODE_DISABLED        # finché non c'è metallo sotto
	room.add_child(_fire)
	_hum.stream = BarrowKit.EMBERS
	_hum.bus = &"SFX"
	_hum.unit_size = 7.0
	add_child(_hum)


func _wet(cell: Vector2i) -> bool:
	return room.cells.get(cell, "#") in BarrowRoom.CHANNEL


## Pavimento su cui si sta in piedi: la terra ferma e i ponti.
func _dry(cell: Vector2i) -> bool:
	return not room.is_solid(cell) and room.cells[cell] != "~"


# --- rive --------------------------------------------------------------------------------------------------------------------------------

## Orlo di pietra dove il canale tocca la riva o un ponte di pietra, e sotto le pareti che si vedono dalla camera. Sotto i ponti e i muri
## la parete si ferma prima: il metallo ci passa.
func _bank(cell: Vector2i) -> void:
	for side: Vector2i in [BarrowRoom.NORTH, BarrowRoom.EAST, BarrowRoom.SOUTH, BarrowRoom.WEST]:
		var next := cell + side
		var land := _dry(next) and not _wet(next)
		var out := Vector3(side.x, 0.0, side.y)
		if room.cells[cell] == "~" and (land or room.cells[next] == "-"):
			room.add_piece("bank_%d" % _rng.randi_range(0, 2), room.at(cell) + out,
					0.0 if side == BarrowRoom.NORTH else 90.0 if side == BarrowRoom.WEST else -90.0 if side == BarrowRoom.EAST else 180.0)
		if side == BarrowRoom.SOUTH or room.cells[next] in "~=" or (room.cells[cell] == "-" and not land):      # sotto un ponte la riva c'è lo stesso: dall'arco si vedeva il nero
			continue
		if room.cells[next] == "O":
			_shore(room.at(cell) + out * 0.32, out, DEEP - 0.1)      # fra i gomiti della fornace
		else:
			_shore(room.at(cell) + out, out, DEEP - 0.1 if land else ARCH)
			for end: Vector2i in [BarrowRoom.EAST, BarrowRoom.WEST]:             # dove il metallo passa sotto un muro va avanti anche la riva: sotto l'arco c'era il nero
				if side == BarrowRoom.NORTH and land and room.is_solid(cell + end):
					_shore(room.at(cell) + out + Vector3(end.x, 0.0, 0.0) * BarrowRoom.CELL, out, DEEP - 0.1)


## Parete del canale: roccia tagliata alla buona, più sporgente in basso ma non agli angoli (si aprirebbero sul nero), che arde quanto è vicina
## al metallo.
func _shore(where: Vector3, out: Vector3, foot: float) -> void:
	var across := out.cross(Vector3.UP)
	var rows: Array[PackedVector3Array] = []
	for y: float in [0.0, foot * 0.5, foot]:
		var row := PackedVector3Array()
		for k in 5:
			row.append(where + across * (k * 0.5 - 1.0) + Vector3.UP * y - out * (_rng.randf_range(0.02, 0.22) * -y * [0.0, 0.3, 1.0, 0.3, 0.0][k]))
		rows.append(row)
	for y in 2:
		for k in 4:
			room.add_rock(rows[y][k], rows[y][k + 1], rows[y + 1][k + 1], rows[y + 1][k], -out, 0.4, _hot(foot * 0.5 * y), _hot(foot * 0.5 * (y + 1)))


func _hot(y: float) -> float:
	return 0.05 + 0.95 * pow(y / (DEEP - 0.1), 1.25)


## Un cippo a ogni angolo della riva e a ogni testa di ponte.
func _posts() -> void:
	var seen := {}
	for cell in room.cells:
		if room.cells[cell] != "~":
			continue
		for corner: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]:       # l'angolo a nord-ovest della casella è (0, 0)
			var knot := cell + corner
			if seen.has(knot):
				continue
			seen[knot] = true
			var away := Vector2.ZERO           # dalla parte opposta al metallo
			var land := Vector2.ZERO
			var molten := 0
			var walls := 0
			for k: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO]:
				var way := Vector2(k) + Vector2(0.5, 0.5)
				walls += int(room.is_solid(knot + k))
				if room.cells.get(knot + k, "#") == "~":
					molten += 1
					away -= way
				elif not _wet(knot + k):
					land += way
			if walls or molten == 4 or (molten == 2 and (away == Vector2.ZERO or land.x * land.y == 0.0)):
				continue                       # dritta lungo la riva
			var spot := (away.sign() + (land.sign() if molten == 2 else Vector2.ZERO)).limit_length(1.42) * 0.21
			room.add_piece("bank_post", room.at(knot) + Vector3(spot.x - 1.0, 0.0, spot.y - 1.0), 90.0 * _rng.randi_range(0, 3) + 5.0)


# --- metallo -----------------------------------------------------------------------------------------------------------------------------

## La superficie: una maglia di mezzo metro sotto rive e ponti. Ogni punto sa quanto dista dalla gola (l'ordine in cui il metallo
## arriva) e da che parte va la corrente.
func _fill() -> void:
	var squares: Array[Vector2i] = []      # angolo a nord-ovest di ogni maglia
	for cell in room.cells:
		if _wet(cell):
			for x in range(-2 - 2 * int(room.is_solid(cell + BarrowRoom.WEST)), 2 + 2 * int(room.is_solid(cell + BarrowRoom.EAST))):      # sotto i muri va avanti un metro
				for y in range(-2, 2):
					squares.append(cell * 4 + Vector2i(x, y))
	for p in squares:
		for corner: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i.ONE, Vector2i(0, 1)]:
			_along[p + corner] = INF
	var start := Vector2i(roundi(mouth.x / STEP), roundi(mouth.z / STEP) + 3)       # dove cade la colata
	_along[start] = 0.0
	var rings: Dictionary[int, Array] = {0: [start]}
	var far := 0
	while not rings.is_empty():
		for p: Vector2i in rings.get(far, []):
			for x in range(-1, 2):
				for y in range(-1, 2):
					var q := p + Vector2i(x, y)
					var next := far + (7 if x and y else 5)
					if next * 0.1 < _along.get(q, 0.0):
						_along[q] = next * 0.1
						rings.get_or_add(next, []).append(q)
		rings.erase(far)
		far += 1
	for p in _along:
		_along[p] += SPILL
		_end = maxf(_end, _along[p])
	var dots: Dictionary[Vector2i, int] = {}
	var ways: Dictionary[Vector2i, Vector2] = {}       # da che parte va ogni casella
	for cell in room.cells:
		if _wet(cell):
			var gain := Vector2(_along[cell * 4 + Vector2i(2, 0)] - _along[cell * 4 - Vector2i(2, 0)], _along[cell * 4 + Vector2i(0, 2)] - _along[cell * 4 - Vector2i(0, 2)])
			ways[cell] = Vector2(signf(gain.x), 0.0) if absf(gain.x) > absf(gain.y) else Vector2(0.0, signf(gain.y))
	for p in _along:
		var flow := Vector2.ZERO           # la media attorno: girando rallenta, e la trama non si stira
		var many := 0
		for x: float in [-1.4, -0.7, 0.0, 0.7, 1.4]:
			for y: float in [-1.4, -0.7, 0.0, 0.7, 1.4]:
				var cell := Vector2i(((Vector2(p) * STEP + Vector2(x, y)) / BarrowRoom.CELL).round())
				if ways.has(cell):
					flow += ways[cell]
					many += 1
		var edge := 1.0 - minf(_to_bank(Vector2(p) * STEP) / SHORE, 1.0)
		dots[p] = room.melt.dot(Vector3(p.x * STEP, DEEP, p.y * STEP), edge, _along[p], flow / maxi(many, 1) * FLOW, lerpf(0.85, 0.5, _along[p] / _end))
	for p in squares:
		room.melt.face(dots[p], dots[p + Vector2i(1, 0)], dots[p + Vector2i.ONE], dots[p + Vector2i(0, 1)])


## Metri dalla riva più vicina. Dove il canale passa sotto un muro o un ponte la riva non c'è.
func _to_bank(p: Vector2) -> float:
	var cell := Vector2i((p / BarrowRoom.CELL).round())
	var best := SHORE
	for x in range(-1, 2):
		for y in range(-1, 2):
			var near := cell + Vector2i(x, y)
			if _dry(near) and not _wet(near):
				var gap := ((p - Vector2(near) * BarrowRoom.CELL).abs() - Vector2.ONE).max(Vector2.ZERO)
				best = minf(best, gap.length())
	return best


## Dalla gola al canale: scorre sul letto fra le ganasce, piega e cade, stringendosi. E dietro le orbite brucia.
func _pour() -> void:
	var before: Array[int] = []
	var along := 0.0
	var last := Vector2(0.02, -0.7)
	for bit: Array in [[Vector2(0.02, -0.7), 0.6], [Vector2(0.02, 0.3), 0.6], [Vector2(0.01, 1.0), 0.56], [Vector2(-0.05, 1.27), 0.5], [Vector2(-0.24, 1.44), 0.44],
			[Vector2(-0.55, 1.54), 0.41], [Vector2(DEEP - 0.03, 1.6), 0.46]]:
		along += last.distance_to(bit[0])
		last = bit[0]
		var falls := clampf(-last.x / 0.2, 0.25, 1.0)      # già sul letto si spacca
		var row: Array[int] = []
		for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			row.append(room.melt.dot(mouth + Vector3(bit[1] * k, last.x, last.y), absf(k) * lerpf(0.8, 0.5, falls), along, Vector2(0.0, 1.1), 0.95, falls))
		for k in 4 if before else 0:
			room.melt.face(before[k], before[k + 1], row[k + 1], row[k])
		before = row
	for side: float in [-1.0, 1.0]:
		var eye := mouth + Vector3(0.74 * side, 2.44, 0.45)
		var up := Vector3(0.0, 0.88, -0.48) * 0.2
		var wide := Vector3(0.38, 0.0, 0.0)
		room.melt.plate(PackedVector3Array([eye - wide + up, eye + wide + up, eye + wide - up, eye - wide - up]), 0.4, 0.85, 0.0, Vector2(mouth.x, mouth.z) + BarrowRoom.SINK)
	var splash := mouth + Vector3(0.0, DEEP + 0.04, 1.6)         # a filo del metallo: più su tagliava la colata con una riga
	_sparks.append(room.air.put(BarrowAir.Kind.GLOW, splash, Vector2(2.6, 2.0), BarrowKit.fire, 0.0))
	for i in 14:
		_sparks.append(room.air.put(BarrowAir.Kind.EMBER, splash + Vector3(_rng.randf_range(-0.6, 0.6), 0.0, 0.0), Vector2.ONE * _rng.randf_range(0.03, 0.055), BarrowKit.fire, 0.0, 0.7))
	for cell: Vector2i in room.spot("~"):
		_sparks.append(room.air.put(BarrowAir.Kind.EMBER, room.at(cell) + Vector3(_rng.randf_range(-0.8, 0.8), DEEP + 0.1, _rng.randf_range(-0.8, 0.8)),
				Vector2.ONE * _rng.randf_range(0.025, 0.045), BarrowKit.fire, 0.0, 0.7))


# --- quello che ci lavorava --------------------------------------------------------------------------------------------------------------

func _tools() -> void:
	for cell: Vector2i in room.spot("m"):          # stampi colati a metà: la spada e un lingotto sì, gli altri no
		var bed := room.at(cell) + Vector3.UP * 0.222
		var sword := PackedVector3Array()
		for p in BLADE:
			sword.append(bed + Vector3(p.x, 0.0, -p.y))
		var there := _along[_knot(room.at(cell))]
		_mould(sword, there)
		var ingot := bed + Vector3(-0.72, 0.0, 0.25)
		_mould(PackedVector3Array([ingot + Vector3(-0.21, 0.0, -0.12), ingot + Vector3(0.21, 0.0, -0.12), ingot + Vector3(0.21, 0.0, 0.12), ingot + Vector3(-0.21, 0.0, 0.12)]), there + 1.0)
		var helper := MeshInstance3D.new()         # l'aiutante è rimasto lì
		helper.mesh = BarrowKit.bones()
		helper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(helper)
		helper.position = room.at(cell) + Vector3(0.5, 0.0, 1.35)
		helper.rotation.y = 0.7
	for cell: Vector2i in room.spot("i"):          # e sull'incudine una lama ancora rossa
		var iron := room.at(cell) + Vector3.UP * 0.925
		var long := Vector3(0.52, 0.0, 0.11)
		var wide := Vector3(-0.009, 0.0, 0.042)
		room.melt.plate(PackedVector3Array([iron - long - wide, iron + long * 0.8 - wide, iron + long * 1.15, iron + long * 0.8 + wide, iron - long + wide]), 0.0, 0.62)
	for side: float in [-1.0, 1.0]:
		var foot := mouth + Vector3(2.75 * side, 0.0, 1.25)
		room.add_piece("bellows", foot, -133.0 * side)
		room._block(foot + Vector3(0.62 * side, 0.0, 0.58), Vector3(1.3, 1.2, 1.3))
		var lung := BarrowKit.piece("bellows_lung")
		lung.layers = 2
		lung.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lung)
		lung.position = foot + Vector3.UP * 0.5
		lung.rotation_degrees.y = -133.0 * side
		_lungs.append(lung)
	# appesi sopra il metallo, sagome nere sul chiaro: la siviera, catene coi ganci
	var over := Vector3(mouth.x, 0.0, _middle())
	var ladle := over + Vector3(1.1, 0.0, 0.5)
	room.add_piece("ladle", ladle, 24.0)
	var rim := PackedVector3Array()
	for k in 10:
		rim.append(ladle + Vector3(sin(TAU * k / 10.0) * -0.37, 2.0, cos(TAU * k / 10.0) * 0.37))
	room.melt.plate(rim, 0.0, 0.85, 0.0, Vector2(ladle.x, ladle.z))
	for spot: Vector2 in [Vector2(-3.6, -0.5), Vector2(3.4, 0.7), Vector2(-9.0, 0.2)]:
		room.add_piece("chain_hook", over + Vector3(spot.x * -signf(mouth.x), _rng.randf_range(-0.5, 0.4), spot.y), _rng.randf_range(0.0, 360.0))


## Il punto di canale più vicino.
func _knot(where: Vector3) -> Vector2i:
	var p := Vector2(where.x, where.z) / STEP
	var best := Vector2i.ZERO
	for q in _along:
		if best == Vector2i.ZERO or p.distance_squared_to(q) < p.distance_squared_to(best):
			best = q
	return best


## Uno stampo che si riempie quando il metallo gli passa accanto. Il contorno non è convesso: si taglia in triangoli.
func _mould(rim: PackedVector3Array, along: float) -> void:
	var flat := PackedVector2Array()
	for p in rim:
		flat.append(Vector2(p.x, p.z))
	var cut := Geometry2D.triangulate_polygon(flat)
	for k in range(0, cut.size(), 3):
		var a := room.melt.dot(rim[cut[k]], 0.0, along, Vector2.ZERO, 0.75)
		var b := room.melt.dot(rim[cut[k + 1]], 0.0, along, Vector2.ZERO, 0.75)
		var c := room.melt.dot(rim[cut[k + 2]], 0.0, along, Vector2.ZERO, 0.75)
		if (rim[cut[k + 1]] - rim[cut[k]]).cross(rim[cut[k + 2]] - rim[cut[k]]).y > 0.0:       # orario visto da sopra
			room.melt.tri(a, c, b)
		else:
			room.melt.tri(a, b, c)


# --- luce --------------------------------------------------------------------------------------------------------------------------------

## Riga di mezzo del canale che va da muro a muro (z della stanza).
func _middle() -> float:
	var low := INF
	var high := -INF
	for cell: Vector2i in room.spot("="):
		low = minf(low, room.at(cell).z)
		high = maxf(high, room.at(cell).z)
	return (low + high) * 0.5


## I punti da cui il metallo fa luce: spenti finché non ci arriva. E quello che corre con l'onda verso le grate.
func _warm() -> void:
	var fork := Vector3(mouth.x, 0.3, _middle())
	var grate := Vector3.ZERO
	for cell: Vector2i in room.spot("="):
		grate += room.at(cell) / room.spot("=").size()
	grate.y = 0.3
	for warm: Array in [[mouth + Vector3(0.0, 0.3, 2.2), 2.6], [fork, 2.2], [fork + Vector3(-3.8, 0.0, 0.0), 2.0], [fork + Vector3(3.8, 0.0, 0.0), 2.0],
			[Vector3(-9.6, 0.3, fork.z), 1.8], [Vector3(9.6, 0.3, fork.z), 1.8]]:
		_lights.append([_along[_knot(warm[0])], room.add_heat(warm[0]), warm[1]])
	_reach = _along[_knot(grate)]
	_run = [mouth + Vector3(0.0, 0.3, 1.5), fork, grate]
	room.runner = room.add_heat(_run[0])


# --- ogni passo --------------------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null:
		return
	if _time < 0.0:
		if not room.holds(player.global_position) or room.to_local(player.global_position).z > -3.0:
			return
		_time = 0.0
	_time += delta
	if _struck < STRIKES.size() and _time >= STRIKES[_struck]:
		_strike()
	var front := (_time - POUR) * SPEED
	if front < 0.0:
		return
	if _calm == 0.0:
		_flood(front)
	else:
		_breathe(_time - _calm)
	_hum.volume_db = lerpf(_hum.volume_db, -9.0 - 1.6 * maxf(_away() - 1.5, 0.0), 0.2)


## Tre colpi, da qualche parte più avanti: la fornace si sveglia.
func _strike() -> void:
	BarrowKit.blow(self, player.global_position, 0.35 + 0.15 * _struck)
	_struck += 1


## Il metallo arriva: si accende la luce di ogni tratto mentre la testa della colata ci passa.
func _flood(front: float) -> void:
	if not _hum.playing:
		BarrowKit.sound(self, BarrowKit.BLAZE, player.global_position + Vector3(0.0, 1.0, -6.0), 1.0, 0.6)
		BarrowKit.shake(self, 0.7)
		_hum.global_position = room.to_global(mouth)
		_hum.volume_db = -40.0
		_hum.play()
		for i in _sparks.size():
			room.air.set_level(_sparks[i], 0.55 if i == 0 else 1.4)
	room.melt.set_instance_shader_parameter(&"flood", front)
	for i in range(_lights.size() - 1, -1, -1):
		if front > _lights[i][0]:
			room.light_flame(_lights[i][1], _lights[i][2])
			_lights.remove_at(i)
	if front > _end + 1.0:
		room.melt.set_instance_shader_parameter(&"flood", 1000.0)
		_calm = _time
		_fire._time = fposmod(BarrowFire.QUIET + BarrowFire.WARN - _reach / SPEED, BEAT)       # brucia quando l'onda è lì sotto
		_fire.process_mode = Node.PROCESS_MODE_INHERIT


## Un colpo di mantice, un'onda.
func _breathe(since: float) -> void:
	var beat := fmod(since, BEAT)
	var wave := beat * SPEED
	room.melt.set_instance_shader_parameter(&"surge", wave)
	var full := 1.0 - smoothstep(0.0, 0.35, beat) if beat < 0.35 else smoothstep(0.5, 2.8, beat)
	for lung in _lungs:
		lung.scale.y = lerpf(0.3, 1.0, full)
	if int(since / BEAT) >= _breath:
		_breath += 1
		var loud := hush(room.to_global(mouth))
		if loud > -INF:
			BarrowKit.sound(self, BarrowKit.BELLOWS, room.to_global(mouth), loud - 2.0, 0.75)
	var far := wave - SPILL
	var legs := [_run[0].distance_to(_run[1]), _run[1].distance_to(_run[2])]
	room.torches[room.runner] = _run[0].lerp(_run[1], clampf(far / legs[0], 0.0, 1.0)) if far < legs[0] else _run[1].lerp(_run[2], clampf((far - legs[0]) / legs[1], 0.0, 1.0))
	room.powers[room.runner] = 1.1 * smoothstep(0.0, 2.0, far) * (1.0 - smoothstep(legs[0] + legs[1], legs[0] + legs[1] + 3.0, far)) * room.night


## Metri dal PG al canale.
func _away() -> float:
	var by := room.to_local(player.global_position)
	return maxf(absf(by.z - _middle()) - BarrowRoom.CELL, 0.0)
