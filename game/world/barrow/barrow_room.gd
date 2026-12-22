class_name BarrowRoom
extends Node3D
## Una stanza dei tumuli (docs/dungeon.md → «Le stanze»). La scena porta solo la **pianta**: un carattere = 2 m, il nord (−Z, verso
## cui si avanza) in alto. Da lì `build` cuce i pezzi del kit in una mesh sola, mette le collisioni, le torce e i segnaposti, che
## `Barrow` riempie (nemici, bauli, trappole). Una stanza nuova è un testo nuovo.
##   #  roccia piena          E  ingresso (sud)       X  uscita (nord)          .  pavimento        spazio  vuoto
##   T  muro con la torcia    S  loculi coi morti     N  nicchia con un draugr che dorme   n  nicchia vuota   F  fregio
##   K  lastra con un segno   V  muso che sputa dardi H  muro crepato           P  pilastro  p  spezzato       l  mozzato
##   B  braciere              D  sarcofago chiuso     C  contenitore            u  urne      o  macerie        t  stele
##   g  guardiano  a  arciere  w  chi porta l'ascia   v  sfiato del fuoco       d  lastra a scatto  A  ascia a pendolo
##   1 2 3  pilastri da girare  *  stanza nascosta dietro H, col baule in $ e un braciere in b (coperta finché non si sfonda)
##   G  porta di una cameretta (muro est o ovest), + il suo pavimento, & il suo centro: coperta finché non la si apre, e non c'è a ogni
##      discesa (`with_side`)
##   q  roccia senza muro: lì c'è già la cornice della porta ad anelli
## Una riga vuota di roccia attorno la mette `build` da sé.

signal cleared                         ## niente più nemici vivi: la sbarra della porta si ritira
signal fire_settled(i: int)            ## un fuoco acceso dopo ha preso del tutto (BarrowLight lo cuoce con gli altri)
signal fire_waking                     ## la stanza si sta accendendo (`light_up_from`) o si è spenta (`dim`)
signal opened_up                       ## la stanza nascosta è entrata nella pianta

const CELL := 2.0
const SOLID := "#TSNnFKVq"
const HIDDEN := "H*$b"
const FULL := 100.0                    ## `awake` di una stanza tutta accesa
const SIDE := "G+&"
const VEIL := 0.45                     ## secondi dalla spinta a quando si vede oltre l'architrave
const GROUPS: Array[StringName] = [Targeting.GROUP, LootContainer.GROUP, MapMarker.GROUP]     ## quello che il giocatore può trovare
const CAP := -0.6                      ## altezza della terra nera attorno alla stanza
const POST := 10000.0                  ## (UV2) colonna: si dissolve solo se copre il PG
const ALWAYS := 5000.0                 ## (UV2) sempre basso; col meno, sempre intero
const SINK := Vector2(0.0, 0.5)        ## un muro a nord si abbassa quando il PG è già sulla soglia, non quando l'ha passata
const LANDING := 2.4                   ## altezza del pianerottolo della scala d'ingresso
const NORTH := Vector2i(0, -1)
const EAST := Vector2i(1, 0)
const SOUTH := Vector2i(0, 1)
const WEST := Vector2i(-1, 0)
const FLAME := Vector2(1.08, 1.15)      ## la fiamma rispetto alla misura del fuoco: cresce solo il disegno, non la luce
const TORCH_AT := Vector2(2.32, 0.58)    ## la fiamma di una torcia: altezza e metri dal muro
const CHEST := preload("res://game/world/ruins/ruin_chest.tscn")

@export_multiline var plan := ""
@export var corridor := false          ## ci si passa e basta: la porta in fondo è già pronta
@export var night := 1.0               ## forza delle torce (meno di 1 = stanza più buia)
@export var way_in := false            ## prima stanza: l'ingresso è la scala che scende da fuori
@export var ring_door := false         ## l'uscita è la porta ad anelli: niente portale
@export var way_up := false            ## ultima stanza di una cripta: oltre l'uscita la scala risale alla luce

var cells: Dictionary[Vector2i, String] = {}
var exit_cell := Vector2i.ZERO         ## casella dell'uscita, con l'ingresso in (0, 0)
var torches: Array[Vector3] = []       ## punti luce nello spazio della stanza (torce e bracieri accesi)
var powers: Array[float] = []
var flames: Array[int] = []            ## la fiamma di ogni punto luce in `air`, stesso ordine
var tints: Array[Color] = []           ## e il suo colore (quello delle trappole è sempre arancione)
var steady: Array[bool] = []           ## acceso e fermo: si può cuocere (chi sta prendendo e le trappole no)
var settled: Array[bool] = []          ## già cotto nella mappa della luce (BarrowLight), o ancora vivo
var glims: Array[Vector4] = []         ## lumini fissi (posizione, forza): solo cotti, non costano niente
var shades: Array[Vector4] = []        ## cose in piedi: x, z, raggio, 1 = ferma la luce
var shafts: Array[Vector4] = []        ## luce dalle crepe: x, z, raggio, forza
var air := BarrowAir.new()             ## fiamme, braci, pulviscolo, gocce
var awake := FULL                      ## fin dove si è accesa (m da `wake_point`): più in là è buio
var wake_point := Vector3.ZERO
var spots: Dictionary[String, Array] = {}   ## carattere → caselle, per chi riempie la stanza
var enemies: Array[Node3D] = []        ## vivi o addormentati
var returning := 0                     ## caduti che si stanno rialzando (prova «Ritorno»): la stanza non è ancora vuota
var secret: BarrowSecret               ## muro crepato, se la stanza ne ha uno
var present := true                    ## la stanza c'è e si muove (`set_awake`)
var with_side := false                 ## la cameretta segnata nella pianta c'è davvero (da dire prima di `build`)
var side: BarrowSide                   ## cameretta di lato, se c'è
var solved := true                     ## falso finché l'enigma della stanza aspetta
var beyond: Node3D                     ## la scala oltre l'uscita, dove ce n'è una: si vede solo a porta aperta
var way_out := Vector3.ZERO            ## in cima alla scala d'uscita, dove ce n'è una (`add_ascent`)
var body := StaticBody3D.new()

var _away: Array = []                  ## (nodo, gruppo) tolti dal gioco mentre è spenta
var _veil: MeshInstance3D              ## buio sul passaggio oltre la porta chiusa
var _cover: MeshInstance3D             ## tetto di roccia sulla stanza nascosta
var _covered := false
var _sky := -1                         ## il fascio di luce in cima alla scala, spento finché la porta è chiusa
var _drains := 0
var _waking: Tween
var _unlit: Array[Node3D] = []         ## chi non legge la luce della stanza: compare quando ci arriva
var _tool := SurfaceTool.new()
var _iron := SurfaceTool.new()
var _prop := SurfaceTool.new()         ## arredi dell'atlante
var _torch := SurfaceTool.new()        ## torce al muro
var _has_torches := false
var _black := SurfaceTool.new()        ## la cima della roccia piena
var _bands: Array[Transform3D] = []    ## fasce scolpite
var _rng := RandomNumberGenerator.new()


## Costruisce la stanza. `mirrored` = specchiata sull'asse nord–sud: la stessa pianta non si riconosce.
func build(seed_value: int, mirrored := false) -> void:
	_rng.seed = seed_value
	add_child(air)
	_read(mirrored)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prop.begin(Mesh.PRIMITIVE_TRIANGLES)
	_black.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in cells:
		if is_solid(cell):
			_cap(cell)
		else:
			_floor(cell)
	for cell in cells:
		if not is_solid(cell):
			for side: Vector2i in [NORTH, EAST, SOUTH, WEST]:
				if cells.has(cell + side) and is_solid(cell + side):
					_wall(cell, side)
				elif cells.get(cell + side) == "H" and not cells[cell] in HIDDEN:
					_hide(cell, side)
				elif cells.get(cell + side) == "G" and not cells[cell] in SIDE:
					_close_side(cell, side)
			_corners(cell)
			_furnish(cell)
	if exit_cell != Vector2i.ZERO:
		if not ring_door:
			add_piece("door_frame", at(exit_cell) + Vector3(0.0, 0.0, 1.0))
		add_piece("sill", at(exit_cell) + Vector3(0.0, 0.012, 1.0))
	if way_in:
		_stairs()
	BarrowDecor.dress(self, seed_value)
	if way_up:
		_way_to_light()
	_sew_black()
	_sew_bands()
	_finish(_tool, BarrowKit.STONE, "Stone")
	_finish(_iron, BarrowKit.IRON, "Iron")
	_finish(_prop, BarrowKit.PROP, "Props")
	if _has_torches:
		_finish(_torch, BarrowKit.TORCH, "Torches")
	_collide()
	if exit_cell != Vector2i.ZERO and not ring_door:
		# fin dietro l'architrave e sopra i muri del passaggio: più basso o più stretto le loro cime spuntano oltre la porta
		_veil = _dark_box(at(exit_cell) + Vector3(-1.85, 0.0, -1.7), at(exit_cell) + Vector3(1.85, 3.1, 0.35))


func is_solid(cell: Vector2i) -> bool:
	return not cells.has(cell) or cells[cell] in SOLID


# --- accesa e spenta --------------------------------------------------------------------------------------------------------------

## Spenta, per il giocatore non c'è: non si vede, non si muove, non sta sulla minimappa, niente da agganciare o da toccare. Restano
## solo pavimento e muri, che nessuno possa cadere.
func set_awake(on: bool) -> void:
	if on == present:
		return
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	present = on
	if on:
		bring_back(_away)
	else:
		_away = put_away(self)


## Toglie dai gruppi del gioco tutto quello che sta sotto `root`: restituisce cosa, per `bring_back`.
static func put_away(root: Node) -> Array:
	var out := []
	for group in GROUPS:
		for node in root.get_tree().get_nodes_in_group(group):
			if root.is_ancestor_of(node):
				node.remove_from_group(group)
				out.append([node, group])
	return out


static func bring_back(away: Array) -> void:
	for pair in away:
		if is_instance_valid(pair[0]):
			pair[0].add_to_group(pair[1])
	away.clear()


## Casella coperta finché qualcuno non sfonda il muro o apre la porta.
func is_hidden(cell: Vector2i) -> bool:
	return cells[cell] in HIDDEN or cells[cell] in SIDE


## Il punto (mondo) sta sul pavimento di questa stanza.
func holds(point: Vector3) -> bool:
	var p := to_local(point) / CELL
	return not is_solid(Vector2i(roundi(p.x), roundi(p.z)))


## Centro della casella nello spazio della stanza.
func at(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0.0, cell.y * CELL)


func spot(mark: String) -> Array:
	return spots.get(mark, [])


## Mesh del kit cucita nella stanza (`turn` in gradi attorno a Y).
func add_piece(piece: String, where: Vector3, turn := 0.0, iron := false, size := 1.0) -> void:
	var basis_turned := Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size)
	var mesh := BarrowKit.mesh(piece)
	if turn == 0.0 and _faces_south(piece):
		mesh = pinned(mesh, Vector2(where.x, where.z) + SINK)
	elif absf(turn) == 90.0 and _faces_south(piece):
		mesh = pinned(mesh, _side_pin(where))
	elif piece.begins_with("pillar"):
		mesh = pinned(mesh, Vector2(where.x, where.z + POST))
	elif piece in ["door_frame", "wall_corner"]:
		mesh = pinned(mesh, Vector2(where.x, where.z))
	elif piece == "coals":
		mesh = _hot(mesh)
	(_iron if iron else _prop if BarrowKit.is_prop(piece) else _tool).append_from(mesh, 0, Transform3D(basis_turned, where))


## Le cose di un muro a nord (senza giro) si abbassano intere, col muro: mentre il PG passa la porta, vertice per vertice le pietre si
## stiravano in punte. Per i muri di lato: `_side_pin`.
func _faces_south(piece: String) -> bool:
	return piece.begins_with("wall_") or piece.begins_with("roots_") or piece in ["niche", "shelves", "frieze", "slab", "dart_face", "banner", "door_frame", "wall_corner"]


## I muri di lato non coprono mai il PG (la camera guarda verso nord): si muovono il meno possibile. Quelli in fondo alla riga restano
## interi, sempre; quelli del passaggio a nord si abbassano con la porta, tutti insieme; quelli del passaggio a sud sono bassi e basta.
## Il resto (blocchi in mezzo alla stanza) si abbassa pezzo per pezzo, ognuno intero.
func _side_pin(where: Vector3) -> Vector2:
	var row := roundi(where.z / CELL)
	if exit_cell != Vector2i.ZERO and row <= exit_cell.y:
		return Vector2(where.x, at(exit_cell).z + 1.0) + SINK
	if row >= 0:                       # il passaggio a sud e la scala d'ingresso
		return Vector2(where.x, ALWAYS)
	return Vector2(where.x, -ALWAYS if _stands(where) else where.z)


## Muro di lato oltre il quale la stanza è finita, in questa riga e nelle due più a nord.
func _stands(where: Vector3) -> bool:
	var row := roundi(where.z / CELL)
	if row >= 0:
		return false
	var edge := where.x / CELL
	for way: int in [-1, 1]:
		if cells.keys().all(func(cell: Vector2i) -> bool: return (cell.x - edge) * way < 0.0 or cell.y > row or cell.y < row - 2 or is_solid(cell)):
			return true
	return false


## Copia del pezzo col suo punto sul pavimento in UV2: davanti al PG si abbassa tutto insieme. Vertice per vertice (come i muri
## lunghi) un pilastro diventava una piramide nera.
static func pinned(mesh: Mesh, where: Vector2) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var pins := PackedVector2Array()
	pins.resize(arrays[Mesh.ARRAY_VERTEX].size())
	pins.fill(where)
	arrays[Mesh.ARRAY_TEX_UV2] = pins
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Il carbone dei bracieri: nero da spento, si arrossa con la luce del suo fuoco (UV2 nello shader della pietra).
func _hot(mesh: Mesh) -> ArrayMesh:
	return pinned(mesh, Vector2(-1000.0, 0.0))


## Un fuoco: fiamma, alone, scintille, filo di fumo e punto luce. Con `power` 0 è spento e aspetta `light_flame` (o chi gli cambia la forza a mano).
## `lift` = quanto la fiamma sta sopra il punto, senza spostare la luce; `stands` = su un muro che resta intero davanti al PG.
func add_torch(where: Vector3, power: float, size: Vector2, tint := BarrowKit.torch, lift := 0.0, stands := false) -> void:
	var on := 1.0 if power > 0.0 else 0.0
	var smoke := air.put(BarrowAir.Kind.SMOKE, where + Vector3.UP * size.y * 0.5, Vector2(0.8, 1.6), tint, on, 0.0, randf(), stands) if size.y > 0.7 else -1       # prima della fiamma: le sta dietro
	var flame := air.put(BarrowAir.Kind.FLAME, where + Vector3.UP * lift, size * FLAME, tint, on, 1.0, randf(), stands)
	flames.append(flame)
	if smoke >= 0:
		air.follow(flame, smoke, 1.0)
	torches.append(where + Vector3.UP * size.y * 0.35)
	powers.append(power * night)
	tints.append(tint)
	steady.append(power > 0.0)
	settled.append(false)
	for i in maxi(roundi(BarrowKit.look.embers * 8.0 * size.y), 3 if size.y > 0.7 else 0):
		air.follow(flame, air.put(BarrowAir.Kind.EMBER, where + Vector3.UP * 0.1, Vector2.ONE * randf_range(0.022, 0.045), tint, on * 1.6, size.x * 0.5, randf(), stands), 1.6)


## Un lumino (candele): fiammella e una luce piccola già cotta.
func add_glim(where: Vector3, power := 0.5, size := 0.16) -> void:
	if size > 0.0:
		air.put(BarrowAir.Kind.FLAME, where, Vector2(size * 0.6, size), BarrowKit.look.glim, 1.0, 1.5)
	glims.append(Vector4(where.x, where.y + 0.1, where.z, power * night))


## Luce di fuori: una chiazza azzurra sul pavimento, cotta nella mappa della luce, e il fascio che scende.
## `level` 0 = il fascio aspetta (`unveil`).
func add_daylight(where: Vector3, level := 0.32) -> int:
	shafts.append(Vector4(where.x, where.z, 1.9, 1.5))
	return air.put(BarrowAir.Kind.SHAFT, where, Vector2(3.0, 4.2), BarrowKit.look.shaft_color, level)


## Oltre l'uscita la scala continua a scendere, nel buio (tumulo senza fondo).
func add_descent() -> void:
	_new_beyond()
	var top := at(exit_cell) + Vector3(0.0, 0.0, -1.0)
	var steps := BarrowKit.piece("stairs")
	steps.layers = 2
	beyond.add_child(steps)
	steps.position = top + Vector3.DOWN * LANDING
	for side in [-1.0, 1.0]:
		for i in 2:
			var wall := BarrowKit.piece("wall_%d" % i)
			wall.layers = 2
			beyond.add_child(wall)
			wall.position = top + Vector3(1.1 * side, -1.6, -1.0 - 2.0 * i)
			wall.rotation_degrees.y = -90.0 * side
	_block(top + Vector3(0.0, 0.0, -0.9), Vector3(4.0, 3.0, 1.0))


func _new_beyond() -> void:
	beyond = Node3D.new()
	beyond.name = "Beyond"
	beyond.visible = false
	add_child(beyond)


## Ultima stanza di una cripta: la scala verso la luce, in una mesh sua che si scopre con la porta.
func _way_to_light() -> void:
	_new_beyond()
	var room_tool := _tool
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_ascent(at(exit_cell) + Vector3(0.0, 0.0, -1.0))
	_finish(_tool, BarrowKit.STONE, "Stairs", beyond)
	_tool = room_tool
	_sky = add_daylight(way_out, 0.0)


## La scala che risale alla luce: due metri di passaggio da `from` verso nord, poi i gradini. Da chiamare mentre si costruisce.
func add_ascent(from: Vector3) -> void:
	add_piece("floor_2", from + Vector3(0.0, 0.0, -1.0))
	add_piece("stairs", from + Vector3(0.0, 0.0, -5.6), 180.0)
	for side in [-1.0, 1.0]:
		for i in 3:
			for level in 2:
				add_piece("wall_%d" % _rng.randi_range(0, 2), from + Vector3(1.2 * side, 2.4 * level, -1.35 - 2.0 * i), -90.0 * side)
	var ramp := CollisionShape3D.new()
	var slope := ConvexPolygonShape3D.new()
	slope.points = PackedVector3Array([from + Vector3(-1.4, 0, -1.8), from + Vector3(1.4, 0, -1.8), from + Vector3(-1.4, LANDING, -5.5),
			from + Vector3(1.4, LANDING, -5.5), from + Vector3(-1.4, LANDING, -9.0), from + Vector3(1.4, LANDING, -9.0),
			from + Vector3(-1.4, 0, -9.0), from + Vector3(1.4, 0, -9.0)])
	ramp.shape = slope
	body.add_child(ramp)
	_block(from + Vector3(-1.7, 0.0, -5.0), Vector3(1.0, 6.0, 7.4))
	_block(from + Vector3(1.7, 0.0, -5.0), Vector3(1.0, 6.0, 7.4))
	way_out = from + Vector3(0.0, LANDING, -6.4)


# --- chi si alza da una bara (sala del re, cripte) --------------------------------------------------------------------------------

## Il coperchio scorre di lato e cade.
func open_coffin(lid: Node3D, coffin: Vector3) -> void:
	BarrowKit.sound(self, BarrowKit.SLIDE, to_global(coffin), 1.0)
	BarrowKit.dust(self, to_global(coffin) + Vector3.UP * 0.9, Vector3(0.6, 0.05, 1.2), 24)
	var slide := create_tween()
	slide.tween_property(lid, ^"position:x", coffin.x + 0.75, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slide.tween_property(lid, ^"position", coffin + Vector3(1.55, 0.42, 0.0), 0.28).set_ease(Tween.EASE_IN)
	slide.parallel().tween_property(lid, ^"rotation:z", deg_to_rad(-52.0), 0.28)
	await slide.finished
	BarrowKit.sound(self, BarrowKit.SLAB, to_global(coffin), 2.0)
	BarrowKit.dust(self, to_global(coffin) + Vector3(1.5, 0.2, 0.0), Vector3(0.4, 0.1, 1.2), 26)


## Il morto si alza, scavalca il bordo e scende: solo adesso si può colpire.
func climb_out(who: Node3D, coffin: Vector3) -> void:
	who.visible = true
	who.global_position = to_global(coffin) + Vector3.DOWN * 1.3
	who.rotation.y = 0.0
	who.process_mode = Node.PROCESS_MODE_INHERIT
	who.set_physics_process(false)
	BarrowKit.sound(self, BarrowKit.KING_RISE, to_global(coffin) + Vector3.UP, 3.0)
	var rise := create_tween()
	rise.tween_property(who, ^"global_position:y", global_position.y + 0.3, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	rise.tween_interval(0.5)
	rise.tween_property(who, ^"global_position", to_global(coffin + Vector3(0.0, 0.0, 2.2)), 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await rise.finished
	who.home = who.global_position
	who.set_physics_process(true)
	who.add_to_group(Targeting.GROUP)


## Una cosa sale dal pavimento: il baule di chi è caduto, la pietra del canto.
func _raise(node: Node3D, where: Vector3, turn: float) -> void:
	add_child(node)
	node.position = where + Vector3.DOWN * 1.8
	node.rotation_degrees.y = turn
	BarrowKit.dust(self, to_global(where) + Vector3.UP * 0.1, Vector3(0.6, 0.05, 0.5), 20)
	BarrowKit.sound(self, BarrowKit.SLIDE, to_global(where), -2.0, 0.92)
	create_tween().tween_property(node, ^"position:y", 0.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout


func _read(mirrored: bool) -> void:
	var rows := plan.split("\n", false)
	var origin := Vector2i.ZERO
	var read: Dictionary[Vector2i, String] = {}
	var width := 0
	for row in rows:
		width = maxi(width, row.length())
	for r in rows.size():
		var row := rows[r].rpad(width)
		if mirrored:
			row = row.reverse()
		for c in row.length():
			if row[c] == " ":
				continue
			if row[c] in SIDE and not with_side:
				if row[c] == "G":
					read[Vector2i(c, r)] = "#"
				continue
			read[Vector2i(c, r)] = row[c]
			if row[c] == "E":
				origin = Vector2i(c, r)
	for cell in read:
		cells[cell - origin] = read[cell]
	for cell in cells.keys():
		if not is_solid(cell):
			for x in [-1, 0, 1]:
				for y in [-1, 0, 1]:
					var near: Vector2i = cell + Vector2i(x, y)
					if not cells.has(near) and near != Vector2i(0, 1) and not (cells[cell] == "X" and near == cell + NORTH):
						cells[near] = "#"
	for cell in cells:
		var mark := cells[cell]
		if mark == "X":
			exit_cell = cell
		if not spots.has(mark):
			spots[mark] = []
		spots[mark].append(cell)


## Terra nera al posto della roccia piena, sempre sotto il pavimento: alta, camminando verso sud spuntava alle spalle del PG in blocchi
## neri che coprivano la stanza.
func _cap(cell: Vector2i) -> void:
	var c := at(cell)
	_black.set_normal(Vector3.UP)
	_black.set_color(Color(1, _rng.randf(), 1, 1))
	_black.set_uv(Vector2(0, 1))
	var a := c + Vector3(-1, CAP, -1)
	var b := c + Vector3(1, CAP, -1)
	var d := c + Vector3(1, CAP, 1)
	var e := c + Vector3(-1, CAP, 1)
	for v: Vector3 in [a, b, d, a, d, e]:
		_black.add_vertex(v)


func _floor(cell: Vector2i) -> void:
	var name := "floor_%d" % _rng.randi_range(0, 3)
	var other := _other(BarrowKit.look.floors)
	if other and cells[cell] in ".og" and (other != "floor_drain" or _drains < 1):
		name = other
		_drains += 1 if other == "floor_drain" else 0
	var turn := 90.0 * _rng.randi_range(0, 3)
	if name == "floor_pool":
		_tool.append_from(_uneven(BarrowKit.mesh(name), cell.x * 1.7 + cell.y * 2.3), 0, Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at(cell)))
		add_piece("ice_sheet" if BarrowKit.look.glitter > 0.5 else "puddle", at(cell) + Vector3.DOWN * 0.07)
		return
	if name == "floor_ember":              # due crepe vicine non sono mai girate uguali
		turn = 90.0 * posmod(cell.x + cell.y * 2, 4)
	add_piece(name, at(cell), turn)
	if name == "floor_ember":
		add_piece("ember_cracks", at(cell), turn)
	elif name == "floor_drain":
		add_piece("floor_bars", at(cell), 0.0, true)


## Una pozza diversa dall'altra: il giro di pietre entra ed esce a onde, i lati della casella restano dritti (combaciano coi vicini).
func _uneven(mesh: Mesh, phase: float) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var p := Vector2(points[i].x, points[i].z)
		var a := p.angle()
		var hold := (1.0 - smoothstep(0.7, 0.97, maxf(absf(p.x), absf(p.y)))) * smoothstep(0.3, 0.6, p.length())
		var pull := -0.1 + 0.14 * sin(a * 2.0 + phase) + 0.09 * sin(a * 3.0 - phase * 2.0) + 0.05 * sin(a * 7.0 + phase * 3.0)
		p *= 1.0 + pull * hold
		points[i] = Vector3(p.x, points[i].y, p.y)
	arrays[Mesh.ARRAY_VERTEX] = points
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## La roccia che chiude gli angoli, dove due muri lasciano un buco dietro.
func _corners(cell: Vector2i) -> void:
	for turn: int in 4:
		var side: Vector2i = [NORTH, WEST, SOUTH, EAST][turn]
		var other: Vector2i = [WEST, SOUTH, EAST, NORTH][turn]
		if is_solid(cell + side) and is_solid(cell + other) and is_solid(cell + side + other) and _shut(cell + side) and _shut(cell + other) \
				and not "q" in [cells.get(cell + side), cells.get(cell + other), cells.get(cell + side + other)]:
			var piece := "rock_edge_corner" if SOUTH in [side, other] else "wall_corner"
			if BarrowKit.has_piece(piece):
				add_piece(piece, at(cell) + Vector3(side.x + other.x, 0.0, side.y + other.y), 90.0 * turn)


## Un pezzo diverso dal solito, ogni tanto ("" = quello normale). Chi non è nel kit si salta.
func _other(list: Dictionary[StringName, float]) -> String:
	var draw := _rng.randf()
	for name in list:
		draw -= list[name]
		if draw < 0.0:
			return name if BarrowKit.has_piece(name) else ""
	return ""


func _wall(cell: Vector2i, side: Vector2i) -> void:
	var where := at(cell) + Vector3(side.x, 0.0, side.y)
	if side == SOUTH:
		add_piece("rock_edge" if BarrowKit.has_piece("rock_edge") and _rng.randf() < 0.6 else "ledge", where, 180.0)
		return
	var turn := 0.0 if side == NORTH else 90.0 if side == WEST else -90.0
	var mark := cells[cell + side]
	if ((cells[cell] == "X" or cells[cell] in HIDDEN) and mark in "NnT") or cells[cell] in SIDE:
		mark = "#"                     # nicchie e torce accanto all'uscita, o alla stanza nascosta, guardano solo la stanza
	match mark:
		"N", "n":
			add_piece("niche", where, turn)
		"S":
			add_piece("shelves", where, turn)
		"q":
			return
		_:
			var other := _other(BarrowKit.look.walls) if mark == "#" else ""
			add_piece(other if other else "wall_%d" % _rng.randi_range(0, 2), where, turn)
			if other:
				return
	var out := Vector3(-side.x, 0.0, -side.y)
	match mark:
		"N":                           # un lumino ai piedi di chi dorme: senza, col muro abbassato, sembrava appeso nel vuoto
			add_glim(where - out * 0.1 + out.cross(Vector3.UP) * 0.4 + Vector3.UP * 0.12, 0.55, 0.13)
		"T":
			if not _has_torches:
				_has_torches = true
				_torch.begin(Mesh.PRIMITIVE_TRIANGLES)
			_torch.append_from(pinned(BarrowKit.mesh("torch"), Vector2(where.x, where.z) + SINK if side == NORTH else _side_pin(where)), 0,
					Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), where))
			var stands := side != NORTH and _stands(where)
			air.stain(where + out * 0.27 + Vector3.UP * 2.7, out, Vector2(1.7, 1.5), 0.85, stands)
			add_torch(where + out * TORCH_AT.y + Vector3.UP * TORCH_AT.x, 1.9, Vector2(0.82, 1.25), BarrowKit.torch, 0.0, stands)
		"F":
			add_piece("frieze", where, turn)
			_carve(Vector2(1.8, 0.45), where + out * 0.115 + Vector3.UP * 1.5, turn)
		"K":
			add_piece("slab", where, turn)
		"V":
			add_piece("dart_face", where, turn)
		"#":
			if _rng.randf() < BarrowKit.look.roots:
				add_piece("roots_%d" % _rng.randi_range(0, 1), where, turn)


## Muro crepato fra la stanza e quella nascosta, che resta sotto un tetto nero finché non lo si sfonda.
func _hide(cell: Vector2i, side: Vector2i) -> void:
	secret = BarrowSecret.new()
	add_child(secret)
	secret.position = at(cell) + Vector3(side.x, 0.0, side.y)
	secret.rotation_degrees.y = 0.0 if side == NORTH else 90.0 if side == WEST else -90.0
	secret.found.connect(_reveal)
	_cover = _cover_cells(HIDDEN, cell)
	_covered = true


## La porta in fondo si apre: via il buio, e si vede la scala se dietro c'è quella. Non subito: a battenti ancora chiusi spunterebbe
## sopra l'architrave.
func unveil() -> void:
	await _wait(VEIL)
	if is_instance_valid(_veil):
		_veil.queue_free()
	if beyond:
		beyond.show()
	if _sky >= 0:
		air.set_level(_sky, 0.32)


## Scatola nera senza fondo: dalla camera non si vede cosa c'è dentro.
func _dark_box(low: Vector3, high: Vector3) -> MeshInstance3D:
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	dark.set_normal(Vector3.UP)
	dark.set_color(Color(0, 0, 0, 0.5))
	var a := Vector3(low.x, high.y, low.z)
	var b := Vector3(high.x, high.y, low.z)
	var c := high
	var d := Vector3(low.x, high.y, high.z)
	for v: Vector3 in [a, b, c, a, c, d]:
		dark.add_vertex(v)
	return _finish(dark, BarrowKit.STONE, "Veil")


## Porta chiusa e, dietro, la cameretta al buio.
func _close_side(cell: Vector2i, way: Vector2i) -> void:
	side = BarrowSide.new()
	side.name = "Side"
	side.room = self
	side.heart = at(spot("&")[0])
	add_child(side)
	var where := at(cell) + Vector3(way.x, 0.0, way.y)
	var turn := 90.0 if way == WEST else -90.0
	add_piece("door_frame", where, turn)
	add_child(side.door)
	side.door.position = where
	side.door.rotation_degrees.y = turn
	side.cover = _cover_cells(SIDE, cell)
	side.found.connect(opened_up.emit)        # la luce si ricuoce con dentro anche lei


## Tetto e fianchi neri sulle caselle di questi segni; `cell` = la casella della stanza da cui ci si entra.
func _cover_cells(marks: String, cell: Vector2i) -> MeshInstance3D:
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	dark.set_normal(Vector3.UP)
	dark.set_color(Color(0, 0, 0, 0.5))       # nero e basta: con la trama si vedeva la scatola
	for hidden in cells:
		if not cells[hidden] in marks:
			continue
		var c := at(hidden)
		for v: Vector3 in [Vector3(-1, 3, -1.6), Vector3(1, 3, -1.6), Vector3(1, 3, 1.42), Vector3(-1, 3, -1.6), Vector3(1, 3, 1.42), Vector3(-1, 3, 1.42)]:
			dark.add_vertex(c + v)
		for way: Vector2i in [SOUTH, EAST, WEST]:       # e i fianchi, che da sud si vedrebbe dentro
			if cells.get(hidden + way, "?") in marks:
				continue
			var out := Vector3(way.x, 0.0, way.y)
			var across := out.cross(Vector3.UP)
			var face := c + out * (0.7 if hidden + way == cell else 1.42 if way == SOUTH else 1.0)     # dietro il muro crepato, davanti al bordo basso
			var south := maxf(across.z, 0.0) - maxf(-across.z, 0.0)      # i fianchi arrivano fin dove arriva il tetto
			var a := face - across * (1.42 if south < 0.0 else 1.0)
			var b := face + across * (1.42 if south > 0.0 else 1.0)
			for v: Vector3 in [a, b, b + Vector3.UP * 3, a, b + Vector3.UP * 3, a + Vector3.UP * 3, a, b + Vector3.UP * 3, b, a, a + Vector3.UP * 3, b + Vector3.UP * 3]:
				dark.add_vertex(v)
	var cover := MeshInstance3D.new()
	cover.mesh = dark.commit()
	cover.material_override = BarrowKit.STONE
	cover.layers = 2
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cover)
	return cover


## Il muro è caduto: via il tetto, il braciere prende.
func _reveal() -> void:
	_cover.free()
	_covered = false
	opened_up.emit()
	for i in flames.size():
		if cells.get(Vector2i((torches[i] / CELL).round().x, (torches[i] / CELL).round().z)) == "b":
			await get_tree().create_timer(0.5, false).timeout
			light_flame(i, 2.4)


## Un fuoco spento prende: fiamma e luce salgono insieme.
func light_flame(i: int, power: float) -> void:
	BarrowKit.sound(self, BarrowKit.IGNITE, to_global(torches[i]), -1.0, randf_range(0.9, 1.1))
	var grow := create_tween()
	grow.tween_method(func(v: float) -> void:
			air.set_level(flames[i], v)
			powers[i] = v * power * night, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_callback(func() -> void:
			steady[i] = true
			fire_settled.emit(i))


## Al buio finché qualcuno non la accende (`light_up_from`).
func dim() -> void:
	awake = 0.0
	wake_point = global_position
	fire_waking.emit()


## La stanza si sveglia: la luce corre da `point` (mondo) verso il fondo e i fuochi prendono uno dopo l'altro al suo passaggio.
func light_up_from(point: Vector3, seconds: float) -> void:
	if _waking:
		_waking.kill()
	wake_point = point
	var far := 0.0
	var order: Array = []
	for k in torches.size():
		if powers[k] > 0.01 and not covers(torches[k]):
			var away := BarrowTrap.flat(to_global(torches[k]), point)
			far = maxf(far, away)
			order.append(away)
	order.sort()
	var floor_area := light_area()
	for corner: Vector2 in [floor_area.position, floor_area.end, Vector2(floor_area.position.x, floor_area.end.y), Vector2(floor_area.end.x, floor_area.position.y)]:
		far = maxf(far, BarrowTrap.flat(to_global(Vector3(corner.x, 0.0, corner.y)), point))
	far = minf(far, 24.0) + 4.0                # fino in fondo: alla fine non deve saltare fuori niente di colpo
	awake = 0.0
	_hide_unlit()
	fire_waking.emit()
	_waking = get_parent().create_tween()      # non suo: mentre i battenti girano la stanza è ancora ferma, la luce no
	_waking.tween_method(func(reach: float) -> void:
			awake = reach
			_show_unlit()
			fire_waking.emit(), 0.0, far, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_waking.tween_callback(func() -> void:
			awake = FULL
			_show_unlit()
			fire_waking.emit())
	for n in mini(order.size(), 3):            # si sentono i primi, gli altri si vedono e basta
		get_tree().create_timer(seconds * (0.15 + 0.7 * order[n] / far), false).timeout.connect(func() -> void:
				if is_inside_tree():
					BarrowKit.sound(get_parent(), BarrowKit.IGNITE, point, -5.0 - 3.0 * n, 0.9 + 0.12 * n))


## Corpi, bauli e fili di luce sotto le porte non passano dallo shader della pietra: nel buio pieno galleggerebbero.
func _hide_unlit() -> void:
	for node in get_children():
		var shown := (node.gleaming() if node is BarrowDoor else node) as Node3D
		if is_instance_valid(shown) and shown.visible and (node is BarrowDoor or node is CharacterBody3D or node.has_method(&"open_lid")):
			shown.visible = false
			_unlit.append(shown)


func _show_unlit() -> void:
	for i in range(_unlit.size() - 1, -1, -1):
		var node: Variant = _unlit[i]
		if is_instance_valid(node):
			if awake < FULL and awake < BarrowTrap.flat(node.global_position, wake_point) + 1.5:
				continue
			node.visible = true
		_unlit.remove_at(i)


## Quanto è già accesa la stanza in quel punto (stesso conto degli shader).
func lit_at(where: Vector3) -> float:
	return 0.0 if covers(where) else 1.0 if awake >= FULL else lerpf(0.1, 1.0, smoothstep(0.0, 3.5, awake - BarrowTrap.flat(to_global(where), wake_point)))


## Sta sotto il tetto della stanza nascosta, che nessuno ha ancora trovato.
func covers(where: Vector3) -> bool:
	return _unseen(cells.get(Vector2i(roundi(where.x / CELL), roundi(where.z / CELL)), "#"))


## Segno di una parte ancora chiusa: la stanza nascosta non trovata, la cameretta con la porta chiusa.
func _unseen(mark: String) -> bool:
	return (_covered and mark in HIDDEN) or (side != null and side.door.is_shut and mark in SIDE)


## Il rettangolo di stanza che la mappa della luce copre (XZ locale). Non passa le porte: là comincia quella dopo.
func light_area() -> Rect2:
	var low := 1000
	var high := -1000
	for cell in cells:
		low = mini(low, cell.x)
		high = maxi(high, cell.x)
	var from := Vector2(low * CELL - 1.0, exit_cell.y * CELL - 1.0 - (11.0 if way_up else 0.0))
	return Rect2(from, Vector2(high * CELL + 1.0, 10.0 if way_in else 1.0) - from)


## Metri dal muro più vicino (meno di zero = dentro la roccia) e dal bordo verso la camera, per chi cuoce la luce.
func edges(p: Vector3) -> Vector2:
	if (way_in and p.z > 1.0) or (way_up and p.z < exit_cell.y * CELL - 1.0):
		return Vector2(1.2 - absf(p.x - (exit_cell.x * CELL if p.z < 0.0 else 0.0)), 5.0)
	var cell := Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))
	var inside := not _shut(cell)
	var off := Vector2(p.x - cell.x * CELL, p.z - cell.y * CELL)
	var best := 2.0
	for x in range(-1, 2):
		for y in range(-1, 2):
			if (x or y) and _shut(cell + Vector2i(x, y)) == inside:
				var gap := Vector2(1.0 - off.x * x if x else 0.0, 1.0 - off.y * y if y else 0.0)
				best = minf(best, gap.length())
	var south := 5.0
	if inside and _shut(cell + SOUTH):
		south = 1.0 - off.y
	elif inside and _shut(cell + SOUTH + SOUTH):
		south = 3.0 - off.y
	return Vector2(best if inside else -best * (0.12 if cells.get(cell, "#") == "N" else 1.0), south)      # chi dorme in una nicchia si vede anche col muro abbassato


func _shut(cell: Vector2i) -> bool:
	if cell == SOUTH or cell == exit_cell + NORTH:       # le porte
		return false
	return is_solid(cell) or _unseen(cells[cell])


## Fascia a catena scolpita (larga `size`): tutte quelle della stanza in un MultiMesh solo.
func _carve(size: Vector2, where: Vector3, turn: float) -> void:
	_bands.append(Transform3D(Basis(Vector3.UP, deg_to_rad(turn)) * Basis.from_scale(Vector3(size.x, size.y, 1.0)), where))


func _sew_bands() -> void:
	if _bands.is_empty():
		return
	var one := BarrowKit.carving(BarrowKit.BAND, Vector2.ONE)
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = one.mesh
	all.instance_count = _bands.size()
	for i in _bands.size():
		all.set_instance_transform(i, _bands[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = all
	shown.material_override = one.material_override
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	one.free()


func _furnish(cell: Vector2i) -> void:
	var c := at(cell)
	match cells[cell]:
		"P":
			add_piece("pillar", c)
			_block(c, Vector3(0.95, 3.0, 0.95))
			_carve(Vector2(0.62, 0.155), c + Vector3(0.0, 1.78, 0.37), 0.0)
		"p":
			add_piece("pillar_broken", c, 90.0 * _rng.randi_range(0, 3))
			_block(c, Vector3(0.95, 1.4, 0.95))
		"l":
			add_piece("pillar_low", c)
			_block(c, Vector3(0.95, 1.4, 0.95))
		"B":
			add_piece("brazier", c)
			add_piece("coals", c)
			_block(c, Vector3(0.7, 1.2, 0.7))
			add_torch(c + Vector3.UP * 0.86, 2.5, Vector2(1.2, 1.3))
		"D":
			add_piece("sarcophagus", c)
			add_piece("lid", c + Vector3(0.0, 0.85, 0.0), _rng.randf_range(-4.0, 4.0))
			_block(c, Vector3(1.4, 1.6, 2.6))
		"v":
			add_piece("vent", c)
		"b":
			add_piece("brazier", c)
			add_piece("coals", c)
			_block(c, Vector3(0.7, 1.2, 0.7))
			add_torch(c + Vector3.UP * 0.86, 0.0, Vector2(1.2, 1.3))
		"o":
			add_piece("rubble", c + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.3, 0.3)), _rng.randf_range(0.0, 360.0), false, 0.85)


## Scala d'ingresso: dal pianerottolo (2,4 m più in alto, con la luce di fuori) giù fino alla prima casella.
func _stairs() -> void:
	add_piece("stairs", Vector3(0.0, 0.0, 4.75))
	for side in [-1.0, 1.0]:
		for i in 3:
			for level in 2:
				add_piece("wall_%d" % _rng.randi_range(0, 2), Vector3(1.2 * side, 2.4 * level, 1.95 + 2.0 * i), -90.0 * side)
	add_piece("floor_0", Vector3(0.0, LANDING, 5.85), 0.0, false, 1.22)
	add_piece("floor_2", Vector3(0.0, LANDING, 8.25), 90.0, false, 1.22)
	add_daylight(Vector3(0.0, LANDING, 6.6))
	var ramp := CollisionShape3D.new()
	var slope := ConvexPolygonShape3D.new()
	slope.points = PackedVector3Array([Vector3(-1.4, 0, 0.9), Vector3(1.4, 0, 0.9), Vector3(-1.4, LANDING, 4.6), Vector3(1.4, LANDING, 4.6),
			Vector3(-1.4, LANDING, 8.0), Vector3(1.4, LANDING, 8.0), Vector3(-1.4, 0, 8.0), Vector3(1.4, 0, 8.0)])
	ramp.shape = slope
	body.add_child(ramp)
	_block(Vector3(-1.7, 0.0, 4.4), Vector3(1.0, 6.0, 7.2))
	_block(Vector3(1.7, 0.0, 4.4), Vector3(1.0, 6.0, 7.2))
	_block(Vector3(0.0, 0.0, 8.4), Vector3(4.0, 6.0, 1.0))


func _block(where: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = where + Vector3.UP * size.y * 0.5
	body.add_child(shape)
	if size.x < 1.5 and size.z < 2.7:      # pilastri, bracieri, sarcofagi: buio al piede, e quelli alti fermano la luce
		shades.append(Vector4(where.x, where.z, size.x * 0.55, 1.0 if size.y > 2.0 else 0.0))


## I neri scritti a mano entrano nella mesh della stanza: `append_from` cuce solo quello che ha gli indici.
func _sew_black() -> void:
	_black.index()
	_tool.append_from(_black.commit(), 0, Transform3D())


func _finish(tool_used: SurfaceTool, material: Material, called: String, parent: Node3D = self) -> MeshInstance3D:
	var mesh := tool_used.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var node := MeshInstance3D.new()
	node.name = called
	node.mesh = mesh
	node.material_override = material
	node.layers = 2                        # la pietra ha le torce nello shader: le luci vere sono per chi ci cammina
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Roccia piena a file (una scatola per ogni tratto) e un pavimento solo.
func _collide() -> void:
	body.name = "Body"
	body.set_meta(&"surface", &"stone")
	body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE     # anche spenta tiene su chi ci passa
	add_child(body)
	var low := Vector2i(1000, 1000)
	var high := Vector2i(-1000, -1000)
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	for z in range(low.y, high.y + 1):
		var start := low.x
		while start <= high.x:
			if not (cells.has(Vector2i(start, z)) and is_solid(Vector2i(start, z))):
				start += 1
				continue
			var end := start
			while end < high.x and cells.has(Vector2i(end + 1, z)) and is_solid(Vector2i(end + 1, z)):
				end += 1
			_block((at(Vector2i(start, z)) + at(Vector2i(end, z))) * 0.5, Vector3((end - start + 1) * CELL, 3.0, CELL))
			start = end + 1
	var size := Vector2(high - low + Vector2i.ONE) * CELL
	var middle := (at(low) + at(high)) * 0.5
	_block(middle + Vector3.DOWN, Vector3(size.x, 1.0, size.y))


## Il pavimento in pianta, una striscia per ogni tratto di riga (minimappa; piano XZ del mondo, metri). La stanza nascosta c'è
## solo dopo aver sfondato il muro, la cameretta a porta aperta.
func floor_plan() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for cell in cells:
		if not _on_plan(cell) or _on_plan(cell + WEST):
			continue
		var end := cell
		while _on_plan(end + EAST):
			end += EAST
		var corner := to_global(at(cell)) - Vector3(CELL, 0.0, CELL) * 0.5
		out.append(Rect2(corner.x, corner.z, (end.x - cell.x + 1) * CELL, CELL))
	return out


func _on_plan(cell: Vector2i) -> bool:
	return not is_solid(cell) and not _unseen(cells[cell])


func alive() -> int:
	var n := returning
	for enemy in enemies:
		if is_instance_valid(enemy) and Health.of(enemy).is_alive():
			n += 1
	return n
