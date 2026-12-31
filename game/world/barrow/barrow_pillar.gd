class_name BarrowPillar
extends StaticBody3D
## Un pilastro della sala del re (docs/dungeon.md → «I pilastri che cadono»): un nodo suo, fuori dalla mesh cucita, perché Vemund che ci
## carica contro lo butta giù. È fatto dei massi del suo pezzo del kit, uno sull'altro: quando trema ballano e restano smossi, quando crolla
## quelli sopra rotolano via e quelli sotto sono il moncone. Le pietre che cadono non fanno danno: è la sala, non una trappola.
##   var pillar := BarrowPillar.of(&"pillar_stack_0", 40.0)      pillar.tremble()      pillar.topple(verso)

signal fell                            ## è crollato: la luce non ha più niente in mezzo

const GROUP := &"pillars"
const RADIUS := 0.5
const TALL := 3.0
const CUT := 1.1                       ## i massi col centro più in alto di così cadono, gli altri restano (m)
const ONE_STONE := 1.5                 ## un masso più alto di così è un pilastro d'un pezzo solo: si spezza e sotto resta `pillar_broken`
const SQUARE := 0.92                   ## di striscio (oltre questa quota dei due raggi) chi corre gli passa accanto
const BARE := 0.72                     ## la luce più bassa sulla pietra di un masso caduto
const SWAY := 0.022                    ## quanto ballano i massi in cima (m)…
const SHIFTS := Vector2(0.055, 7.0)    ## …e quanto restano smossi: metri e gradi
const SLIPS := 0.35                    ## secondi in cui si smuovono
const CRUMBLE := preload("res://assets/third_party/freesound/rock_break_stones_settle.ogg")
const KNOCK := preload("res://game/systems/harvest/hit_debris_stone.tres")

static var _made: Dictionary[StringName, Parts] = {}

var stands := true

var _parts: Parts
var _shown := MeshInstance3D.new()     ## intero, coi massi smossi o il moncone: una mesh sola
var _stones: Array[MeshInstance3D] = []        ## i massi di sopra, sciolti: si vedono solo mentre trema
var _trunk := CylinderShape3D.new()
var _shape := CollisionShape3D.new()
var _left := 0.0                       ## secondi di tremito che restano
var _slip := 0.0                       ## 0 = come l'hanno messo su, 1 = smosso
var _clock := 0.0


## Di cosa è fatto un pezzo del kit: si smonta una volta sola e vale per tutti i pilastri uguali.
class Parts:
	var whole: Mesh
	var loose: Mesh
	var stump: Mesh
	var stones: Array[Mesh] = []
	var bare: Array[Mesh] = []                 ## gli stessi una volta caduti: senza il buio dei giunti, che non ci sono più
	var shifted: Array[Transform3D] = []       ## dove sta ogni masso quando è smosso
	var height := TALL                         ## del moncone


static func of(piece: StringName, turn: float) -> BarrowPillar:
	var me := BarrowPillar.new()
	me.name = "Pillar"
	me.set_meta(&"surface", &"stone")
	me.add_to_group(GROUP)
	me.rotation_degrees.y = turn
	me._parts = _take_apart(piece)
	me._trunk.radius = RADIUS
	me._shape.shape = me._trunk
	me._tall(TALL)
	me.add_child(me._shown)
	me.add_child(me._shape)
	me._shown.mesh = me._parts.whole
	for stone in me._parts.stones:
		var node := MeshInstance3D.new()
		node.mesh = stone
		node.visible = false
		me._stones.append(node)
		me.add_child(node)
	for node: MeshInstance3D in [me._shown] + me._stones:
		node.material_override = BarrowKit.STONE
		node.layers = 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	me.set_process(false)
	return me


## Com'è in piedi, e quello che ne resta: a chi disegna le ombre dei fuochi (BarrowBake).
func whole() -> Mesh:
	return _parts.whole


func stump() -> Mesh:
	return _parts.stump


## Il primo pilastro in piedi contro cui finisce chi corre `run` metri da `from` verso `dir`, largo `girth`; null = strada libera.
static func on_the_way(who: Node3D, from: Vector3, dir: Vector3, run: float, girth: float) -> BarrowPillar:
	var out: BarrowPillar = null
	for pillar: BarrowPillar in who.get_tree().get_nodes_in_group(GROUP):
		var to := (pillar.global_position - from) * Vector3(1.0, 0.0, 1.0)
		var ahead := to.dot(dir)
		if pillar.stands and ahead > 0.0 and ahead - RADIUS - girth < run and absf(to.cross(dir).y) < (RADIUS + girth) * SQUARE:
			run = ahead - RADIUS - girth
			out = pillar
	return out


## La sala trema, o lui punta i piedi verso di qua: i massi ballano, dai giunti scende la polvere.
func tremble(seconds := 0.9) -> void:
	if not stands:
		return
	_left = maxf(_left, seconds)
	_shown.mesh = _parts.stump if _parts.shifted else _parts.whole
	for stone in _stones:
		stone.visible = not _parts.shifted.is_empty()
	set_process(true)
	for height: float in [1.1, 1.9, 2.7]:
		Flurry.puff(global_position + Vector3.UP * height, 5, {color = BarrowKit.DUST, speed = 0.4, lift = 0.0, size = 0.26, life = 1.2, fall = 2.6, spread = Vector3(0.4, 0.06, 0.4), bits = 0.55})
	BarrowKit.sound(self, KNOCK, global_position + Vector3.UP * 1.5, -7.0, 0.62)


func _process(delta: float) -> void:
	_left -= delta
	_clock += delta
	_slip = minf(_slip + delta / SLIPS, 1.0)
	var much := SWAY * clampf(_left / 0.3, 0.0, 1.0)      # si ferma piano
	if _parts.shifted.is_empty():
		_shown.position = Vector3(sin(_clock * 61.0), 0.0, cos(_clock * 47.0)) * much * 0.5
	for i in _parts.shifted.size():
		var jig := Vector3(sin(_clock * 61.0 + i * 2.3), 0.0, cos(_clock * 47.0 + i * 1.7)) * much * (i + 1.0) / _stones.size()
		_stones[i].transform = Transform3D(Basis(), jig) * Transform3D().interpolate_with(_parts.shifted[i], _slip)
	if _left > 0.0:
		return
	set_process(false)
	_shown.position = Vector3.ZERO
	_shown.mesh = _parts.loose
	for stone in _stones:
		stone.visible = false


## Crolla verso `way`: i massi di sopra vanno giù un po' di qua e un po' di là, i più alti più lontano.
func topple(way: Vector3) -> void:
	if not stands:
		return
	stands = false
	set_process(false)
	_shown.position = Vector3.ZERO
	_shown.mesh = _parts.stump
	_tall(_parts.height)
	var at := global_position
	for i in _stones.size():
		var high := _stones[i].mesh.get_aabb().get_center().y / TALL
		_stones[i].mesh = _parts.bare[i]
		var aside := way.rotated(Vector3.UP, randf_range(0.3, 1.1) * (1.0 if i % 2 else -1.0))
		Shard.fling(get_parent(), _stones[i], _stones[i].global_transform, aside * lerpf(0.8, 3.4, high), lerpf(0.2, 1.4, high), at.y)
		_stones[i].queue_free()
	_stones.clear()
	Flurry.puff(at + Vector3.UP * 0.3, 34, {color = BarrowKit.DUST, ahead = way * 0.6, speed = 1.7, lift = 0.3, size = 0.55, life = 1.6, fall = 0.7, spread = Vector3(0.5, 0.15, 0.5), bits = 0.25})
	Flurry.puff(at + Vector3.UP * 1.7, 30, {color = BarrowKit.DUST, ahead = way * 1.6, speed = 1.5, lift = 0.4, size = 0.42, life = 1.3, fall = 2.4, spread = Vector3(0.4, 0.7, 0.4), bits = 0.5})
	BarrowKit.sound(self, BarrowKit.SLAB, at + Vector3.UP, 4.0, 0.78)
	BarrowKit.sound(self, CRUMBLE, at + Vector3.UP, 3.0, 0.62)
	for wait: float in [0.45, 0.62, 0.9]:              # i massi a terra
		get_tree().create_timer(wait, false).timeout.connect(func() -> void: BarrowKit.sound(self, KNOCK, at, -2.0, randf_range(0.5, 0.65)))
	fell.emit()


func _tall(height: float) -> void:
	_trunk.height = height
	_shape.position.y = height * 0.5


# --- i massi di un pezzo ------------------------------------------------------------------------------------------------------------------

static func _take_apart(piece: StringName) -> Parts:
	if _made.has(piece):
		return _made[piece]
	var out := Parts.new()
	out.whole = _standing(BarrowKit.mesh(piece))
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(piece)
	var low := SurfaceTool.new()
	var loose := SurfaceTool.new()
	for stone in _stones_in(out.whole):
		var box := stone.get_aabb()
		if box.size.y > ONE_STONE:
			return _break_one(out, piece, box.end.y)
		if box.get_center().y < CUT:
			low.append_from(stone, 0, Transform3D())
			loose.append_from(stone, 0, Transform3D())
			continue
		var middle := box.get_center()
		var turn := Basis(Vector3.UP, deg_to_rad(dice.randf_range(-SHIFTS.y, SHIFTS.y)))
		var aside := Vector3(SHIFTS.x, 0.0, 0.0).rotated(Vector3.UP, dice.randf() * TAU)
		out.stones.append(stone)
		out.bare.append(_closed(_open(stone, 0.0)))
		out.shifted.append(Transform3D(turn, middle - turn * middle + aside))
		loose.append_from(stone, 0, out.shifted[-1])
	out.loose = loose.commit()
	out.stump = _open(low.commit(), CUT - 0.4)
	out.height = out.stump.get_aabb().end.y
	_made[piece] = out
	return out


## Un pilastro d'un pezzo solo: trema tutto intero, e quando cede volano dei massi al posto della metà di sopra.
static func _break_one(out: Parts, piece: StringName, top: float) -> Parts:
	out.loose = out.whole
	out.stump = _standing(BarrowKit.mesh("pillar_broken"))
	out.height = out.stump.get_aabb().end.y
	out.stones.clear()
	out.shifted.clear()
	for i in 4:
		var stones := _stones_in(_standing(BarrowKit.mesh("boulder_%d" % (i % 3))))
		stones.sort_custom(func(a: Mesh, b: Mesh) -> bool: return a.get_aabb().size.y > b.get_aabb().size.y)      # il masso, senza i sassi attorno
		var chunk := SurfaceTool.new()
		chunk.append_from(_closed(stones[0]), 0,
				Transform3D(Basis(Vector3.UP, i * 1.9).scaled(Vector3.ONE * 0.6), Vector3(0.0, lerpf(CUT, top - 0.5, i / 3.0), 0.0)))
		out.stones.append(chunk.commit())
		out.bare.append(out.stones[-1])
	_made[piece] = out
	return out


## Dove due massi si toccavano il kit ha dipinto il buio della fessura (R), e più in alto vanno più sono scuri: rimasti soli sembravano
## cavi. Da `from` in su la pietra è all'aperto.
static func _open(mesh: Mesh, from: float) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		if points[i].y >= from:
			colors[i].r = lerpf(BARE, 1.0, colors[i].r)
	arrays[Mesh.ARRAY_COLOR] = colors
	return _made_of(arrays)


## Il kit toglie il sotto di ogni masso, che in piedi non si vede: per aria era una buccia vuota. Il bordo del buco sono i lati di una
## faccia sola.
static func _closed(mesh: Mesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var rim := {}                          # [da, a] → i due vertici
	for k in corners.size():
		var a := corners[k]
		var b := corners[k - 2 if k % 3 == 2 else k + 1]
		var side := [points[a].snappedf(0.001), points[b].snappedf(0.001)]
		if not rim.erase([side[1], side[0]]):
			rim[side] = [a, b]
	if rim.is_empty():
		return mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)   # `append_from` da solo non apre il disegno: le facce in più si perdevano
	tool.append_from(mesh, 0, Transform3D())
	var middle := Vector3.ZERO
	for side: Array in rim:
		middle += side[0] / rim.size()
	var many := points.size()
	for pair: Array in rim.values():
		for point: Vector3 in [points[pair[1]], points[pair[0]], middle]:
			tool.set_normal(Vector3.DOWN)
			tool.set_color((arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[pair[0]])
			tool.set_uv2((arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[pair[0]])
			tool.add_vertex(point)
			tool.add_index(many)
			many += 1
	return tool.commit()


## Come lo cuce la stanza (`BarrowRoom.add_piece`): intero anche davanti al PG, che dietro si vede la sua sagoma. Con A = 0,5 non si
## dissolve nemmeno un masso che rotola.
static func _standing(mesh: Mesh) -> ArrayMesh:
	var arrays := BarrowRoom.pinned(mesh, Vector2(0.0, -BarrowRoom.ALWAYS)).surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		colors[i].a = 0.5
	arrays[Mesh.ARRAY_COLOR] = colors
	return _made_of(arrays)


## Le facce che si toccano sono un masso solo.
static func _stones_in(mesh: Mesh) -> Array[ArrayMesh]:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var here := {}                         # punto → il primo vertice che ci sta
	var root := PackedInt32Array()         # vertice → un altro dello stesso masso, fino a quello che li rappresenta tutti
	for i in points.size():
		root.append(here.get_or_add(points[i].snappedf(0.001), i))
	for k in range(0, corners.size(), 3):
		var top := mini(_root(root, corners[k]), mini(_root(root, corners[k + 1]), _root(root, corners[k + 2])))
		for n in 3:
			root[_root(root, corners[k + n])] = top
			root[corners[k + n]] = top
	var groups: Dictionary[int, PackedInt32Array] = {}
	for corner in corners:
		var top := _root(root, corner)
		if not groups.has(top):
			groups[top] = PackedInt32Array()
		groups[top].append(corner)
	var out: Array[ArrayMesh] = []
	for group: PackedInt32Array in groups.values():
		out.append(_pick(arrays, group))
	return out


static func _root(root: PackedInt32Array, i: int) -> int:
	while root[i] != i:
		i = root[i]
	return i


## Solo queste facce, coi vertici che usano.
static func _pick(arrays: Array, corners: PackedInt32Array) -> ArrayMesh:
	var place := {}
	var used := PackedInt32Array()
	var index := PackedInt32Array()
	for corner in corners:
		if not place.has(corner):
			place[corner] = used.size()
			used.append(corner)
		index.append(place[corner])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]:
		var kept: Variant = arrays[slot].duplicate()
		kept.resize(used.size())
		for i in used.size():
			kept[i] = arrays[slot][used[i]]
		out[slot] = kept
	out[Mesh.ARRAY_INDEX] = index
	return _made_of(out)


static func _made_of(arrays: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
