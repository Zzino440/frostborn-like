class_name BarrowCross
extends RefCounted
## La pianta dei tumuli dei re (docs/dungeon.md → «La sala di mezzo»). In fondo alla scala una navata, in cima alla navata la porta ad anelli,
## e attorno tre ali da fare nell'ordine che si vuole:
##   la bassa  una stanza accanto alla navata: ci si entra vicino alla scala, e la sua uscita riporta davanti alla porta del re;
##   la corta  una stanza, da una parte della traversa;
##   la lunga  una o due stanze, dall'altra parte.
## Corta e lunga finiscono con una nicchia, per la lastra. Decide solo dove va ogni cosa e scrive la pianta della sala: a costruire ci pensa
## `Barrow`. Misure in caselle, con l'ingresso della sala in (0, 0) e il nord verso y negativo.

const LOW_ROWS := 9                    ## righe della stanza bassa, al più: la navata è lunga quanto lei
const NAVE := 3                        ## dal mezzo della navata al suo bordo
const CLEAR := 7                       ## dal mezzo della sala del re a dove può cominciare un'ala
const COLUMNS := 2                     ## dove stanno pilastri e bracieri della navata
const FRONT := "#T#qXq#T#"             ## il muro della porta ad anelli

var hub := BarrowRoom.new()
var spots: Dictionary[BarrowRoom, Vector2i] = {}   ## stanza → dove va il suo ingresso
var ways: Dictionary[BarrowRoom, Vector2i] = {}    ## prima stanza di un'ala → la sua porta nella sala
var fires: Dictionary[BarrowRoom, Vector2i] = {}   ## → il suo braciere, spento
var graves: Dictionary[BarrowRoom, Array] = {}     ## → le nicchie di chi le ha giurato
var loop := Vector2i.ZERO                          ## dove si rientra uscendo dall'ala bassa

var _marks: Dictionary[Vector2i, String] = {}


static func rows(scene: PackedScene) -> int:
	var room: BarrowRoom = scene.instantiate()
	var many := room.plan.split("\n", false).size()
	room.free()
	return many


## `around` = bassa, corta e una o due della lunga. `dead` = morti per ala nelle nicchie della sala, `chambers` = camerette al più.
func lay(around: Array[BarrowRoom], rng: RandomNumberGenerator, dead: int, chambers: int) -> void:
	var low := around[0]
	var short := around[1]
	var first := around[2]
	var second: BarrowRoom = around[3] if around.size() > 3 else null
	var side := 1 if rng.randf() < 0.5 else -1         # da che parte sta l'ala bassa (1 = est)…
	var out := 1 if rng.randf() < 0.5 else -1          # …e da che parte la lunga
	low.loops = true
	short.dead_end = true
	around[-1].dead_end = true
	for n in around.size():
		chambers -= _face(around[n], [side, -out, out, out][n], chambers > 0, rng)
	var long := 1 - low.exit_cell.y                    # quanto è lunga la stanza bassa, e con lei la navata
	var top := -(long + 7)
	spots[low] = Vector2i(side * (NAVE + 2 + _near(low, side)), -4)
	loop = spots[low] + low.exit_cell + BarrowRoom.NORTH
	spots[short] = Vector2i(-out * (CLEAR + _near(short, -out)), top - 1)
	var far := CLEAR + _near(first, out)
	if second:                                         # nemmeno la seconda finisce addosso alla sala del re
		far = maxi(far, CLEAR + _near(second, out) - first.exit_cell.x * out)
	spots[first] = Vector2i(out * far, top - 1)
	if second:
		spots[second] = spots[first] + first.exit_cell + BarrowRoom.NORTH
	for room: BarrowRoom in [low, short, first]:
		ways[room] = spots[room] + BarrowRoom.SOUTH
	var reach := {side: absi(loop.x) + 1, -side: 0}    # quanto è lunga la traversa, per parte
	for room: BarrowRoom in [short, first]:
		var way := signi(ways[room].x)
		reach[way] = maxi(reach[way], absi(ways[room].x) + 1)
	_open(Vector2i(-NAVE, -(long + 4)), Vector2i(NAVE, -1))
	_open(Vector2i(-reach[-1], top + 1), Vector2i(reach[1], top + 2))
	_open(Vector2i(NAVE + 1, -2) * Vector2i(side, 1), Vector2i(spots[low].x + side, -1))
	_line(side, long)
	for i in FRONT.length():
		_marks[Vector2i(i - FRONT.length() / 2, top)] = FRONT[i]
	for room: BarrowRoom in ways:
		_marks[ways[room] + BarrowRoom.WEST] = "T"
		_marks[ways[room]] = "Y"
		_marks[ways[room] + BarrowRoom.EAST] = "T"
	for room: BarrowRoom in [short, first]:
		var way := signi(ways[room].x)
		fires[room] = Vector2i(way * reach[way], top + 2)
		_dig(room, Vector2i(ways[room].x - way * 2, top), -way * 2, dead)
		if way == side:
			_dig(low, Vector2i(ways[room].x - way * 3, top), -way * 2, dead)
	fires[low] = Vector2i(loop.x - side, top + 2)
	for room: BarrowRoom in fires:
		_marks[fires[room]] = "f"
	_marks[loop] = "J"
	_marks[Vector2i.ZERO] = "E"
	hub.name = "Hub"
	hub.plan = _write()
	hub.corridor = true
	hub.way_in = true
	hub.ring_door = true
	hub.tales.assign(["court_*", "fled", "camp"])


## La navata: torce, scudi e bracieri sui muri, i pilastri, e davanti alla porta chi ha giurato al re.
func _line(side: int, long: int) -> void:
	for y in range(1, long + 4):
		for way: int in [-1, 1]:
			if way != side or y > 3:
				_marks[Vector2i(way * (NAVE + 1), -y)] = ["T", "#", "S" if (y / 3) % 2 == 0 else "F"][y % 3]
	for way: int in [-1, 1]:
		for y: int in [3, 6]:
			_marks[Vector2i(way * COLUMNS, -y)] = "P"
		if long >= LOW_ROWS:
			_marks[Vector2i(way * COLUMNS, -long)] = "p"
		_marks[Vector2i(way * COLUMNS, -(long + 4))] = "B"
		for y: int in [1, 3]:
			_marks[Vector2i(way, -(long + y))] = "4"
	_marks[Vector2i(-COLUMNS * side, -1)] = "5"
	_marks[Vector2i(-NAVE * side, -4)] = "6"


## Due nicchie per ala nel muro della porta, da `at` verso il mezzo: ci sta chi le ha giurato, e dove non c'è nessuno restano vuote.
func _dig(room: BarrowRoom, at: Vector2i, step: int, dead: int) -> void:
	graves[room] = []
	for n in 2:
		var cell := at + Vector2i(step * n, 0)
		_marks[cell] = "N" if n < dead else "n"
		if n < dead:
			graves[room].append(cell)


func _open(a: Vector2i, b: Vector2i) -> void:
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			_marks[Vector2i(x, y)] = "."


## Caselle dall'ingresso della stanza al suo muro dalla parte della sala, se la stanza sta dalla parte `way`.
func _near(room: BarrowRoom, way: int) -> int:
	return room.span().x if way > 0 else room.span().y


## Gira la stanza col lato corto verso la sala. La cameretta c'è solo se dà verso fuori. Torna quante ne ha messe.
func _face(room: BarrowRoom, way: int, chamber: bool, rng: RandomNumberGenerator) -> int:
	var near: Array[int] = []
	var open: Array[int] = []                          # lo stesso, con la cameretta
	for mirrored: bool in [false, true]:
		room.with_side = false
		room.sketch(mirrored)
		near.append(_near(room, way))
		room.with_side = true
		room.sketch(mirrored)
		open.append(_near(room, way))
	var turned := rng.randf() < 0.5
	if near[0] != near[1]:
		turned = near[1] < near[0]
	elif open[0] != open[1]:
		turned = open[1] < open[0]
	room.with_side = chamber and room.plan.contains("G") and open[int(turned)] == near[int(turned)]
	room.sketch(turned)
	return int(room.with_side)


func _write() -> String:
	var low := Vector2i.ZERO
	var high := Vector2i.ZERO
	for cell in _marks:
		low = low.min(cell)
		high = high.max(cell)
	var out := ""
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			out += _marks.get(Vector2i(x, y), " ")
		out += "\n"
	return out
