class_name PackFit
extends Node3D
## Lo zaino addosso (slot Schiena): un sacco rigido appoggiato alla schiena e due spallacci tesi sul vestito che si porta, qualunque sia.
## Si vedono solo da dietro: davanti coprivano il disegno degli outfit (utente, 2026-12-28), quindi finiscono in cima alla spalla.
## Il modello (tools/blender/make_pack.py) dà il sacco, una striscia di cuoio stesa e dove si attacca. Qui, a ogni cambio di giacca o di elmo
## (CharacterModel.set_wear): la schiena del capo dice quanto sta indietro il sacco, e la striscia si posa sul capo e ne prende i pesi delle
## ossa, così segue le spalle senza bucarlo. Un vestito nuovo non chiede niente.

const RINGS := 30                      ## anelli della striscia (RINGS di make_pack.py)
const FAR := 0.7                       ## metri dal corpo da cui partono i raggi verso il vestito
const LIFT := 0.005                    ## metri fra il vestito e il mezzo della striscia
const SINK := 0.012                    ## quanto la schiena cede sotto il sacco
const SPINE_Z := 0.02                  ## il mezzo del busto, da cui si guarda in fuori
const OVER := Vector2(142.0, 94.0)     ## gradi del giro sopra la spalla, visto di lato: 180 dietro, 90 in alto, 0 davanti
const TUCK := 0.022                    ## di quanto la punta affonda nel vestito, in cima alla spalla
const SHOULDER_Y := 1.34

static var _surfaces := {}             ## mesh dei capi → Surface: leggere una giacca costa qualche millisecondo, si fa una volta

var quiver_spot := Transform3D.IDENTITY   ## la faretra con questo zaino, rispetto a lui

var _strap: Mesh
var _top: Vector3
var _chest: Vector3                    ## l'osso Chest a riposo


## La superficie di un capo a riposo, con i pesi: dove la incontra un raggio, e quali ossa la muovono lì.
class Surface extends RefCounted:
	var mesh := TriangleMesh.new()
	var bones := PackedInt32Array()    ## quattro per vertice, tre vertici per triangolo
	var weights := PackedFloat32Array()
	var points := PackedVector3Array()

	func _init(parts: Array) -> void:
		for part: MeshInstance3D in parts:
			for i in part.mesh.get_surface_count():
				var look := part.get_active_material(i) as BaseMaterial3D
				if look and look.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					continue                       # il pelo cede sotto la cinghia, e le sbuca attorno
				var arrays := part.mesh.surface_get_arrays(i)
				var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var bone: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var weight: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				for corner: int in arrays[Mesh.ARRAY_INDEX]:
					points.append(from[corner])
					for k in 4:
						bones.append(bone[corner * 4 + k])
						weights.append(weight[corner * 4 + k])
		if not points.is_empty():
			mesh.create_from_faces(points)

	## Il punto più in fuori lungo `way`, visto da `from`: {position, normal, face_index}, vuoto se lì non c'è niente.
	func outermost(from: Vector3, way: Vector3) -> Dictionary:
		return {} if points.is_empty() else mesh.intersect_ray(from + way * FAR, -way)

	## Le ossa in un punto di un triangolo: osso → peso.
	func pull(hit: Dictionary) -> Dictionary:
		var first: int = hit.face_index * 3
		var shares := Geometry3D.get_triangle_barycentric_coords(hit.position, points[first], points[first + 1], points[first + 2])
		var out := {}
		for corner in 3:
			for k in 4:
				var at := (first + corner) * 4 + k
				out[bones[at]] = out.get(bones[at], 0.0) + weights[at] * clampf(shares[corner], 0.0, 1.0)
		return out


## Toglie dal modello la striscia e i punti d'aggancio: resta il sacco.
func setup(scene: PackedScene, skeleton: Skeleton3D) -> void:
	var model := scene.instantiate()
	add_child(model)
	var strap := model.get_node(^"Strap") as MeshInstance3D
	_strap = strap.mesh
	_top = (model.get_node(^"StrapTop") as Node3D).position
	quiver_spot = (model.get_node(^"Quiver") as Node3D).transform
	strap.free()
	_chest = skeleton.get_bone_global_rest(skeleton.find_bone(&"Chest")).origin


## Appoggia il sacco ai capi `under` (giacca, o il busto nudo) e `above` (elmo e cappuccio, che cadono sulla schiena) e restituisce la
## mesh dei due spallacci, coi pesi: va sullo scheletro con la pelle (`Skin`) dei capi.
func fit(under: Array, above: Array, chest_bind: int) -> ArrayMesh:
	var coat := _surface(under)
	position = Vector3(0.0, 0.0, -_depth(coat, _surface(above))) - _chest
	var out := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_strap.surface_get_material(0))
	for side: float in [1.0, -1.0]:
		_lay(tool, coat, side, chest_bind)
	tool.commit(out)
	return out


static func _surface(parts: Array) -> Surface:
	var key := parts.map(func(part: MeshInstance3D) -> int: return part.mesh.get_instance_id())
	if not _surfaces.has(key):
		_surfaces[key] = [Surface.new(parts), parts.map(func(part: MeshInstance3D) -> Mesh: return part.mesh)]   # le mesh restano vive: il loro numero non passa a un'altra
	return _surfaces[key][0]


## Quanto sta indietro la schiena vestita, dove il sacco la tocca.
func _depth(coat: Surface, hood: Surface) -> float:
	var out := 0.0
	for y: float in [1.10, 1.17, 1.24, 1.31, 1.38, 1.45]:
		for x: float in [-0.10, -0.05, 0.0, 0.05, 0.10]:
			for cloth in [coat, hood]:
				var hit: Dictionary = cloth.outermost(Vector3(x, y, 0.0), Vector3.FORWARD)
				if hit:
					out = maxf(out, -hit.position.z)
	return out - SINK


## Stende uno spallaccio (`side`: 1 = sinistro) dall'attacco sul sacco fino in cima alla spalla, dove si infila nel vestito.
func _lay(tool: SurfaceTool, coat: Surface, side: float, chest_bind: int) -> void:
	var from := PackedVector3Array()       # da dove si guarda, in che direzione, e quanto lontano sta la striscia
	var way := PackedVector3Array()
	var least := PackedFloat32Array()
	var spots := PackedVector3Array()
	var pulls := []
	for i in RINGS:
		var t := float(i) / (RINGS - 1)
		var angle := deg_to_rad(lerpf(OVER.x, OVER.y, t))
		from.append(Vector3(side * lerpf(absf(_top.x), 0.128, smoothstep(0.0, 0.5, t)), SHOULDER_Y, SPINE_Z))
		way.append(Vector3(0.0, sin(angle), cos(angle)))
		var hit := coat.outermost(from[i], way[i])
		least.append((hit.position - from[i]).length() + LIFT - TUCK * smoothstep(0.75, 1.0, t) if hit else 0.12)
		spots.append(from[i] + way[i] * least[i])
		pulls.append(coat.pull(hit) if hit else {chest_bind: 1.0})
	spots[0] = Vector3(_top.x * side, _top.y, _top.z) + position + _chest
	pulls[0] = {chest_bind: 1.0}
	for round in 24:                       # il cuoio è teso: dove il vestito rientra passa dritto, mai sotto
		for i in range(1, RINGS - 1):
			var straight := ((spots[i - 1] + spots[i + 1]) * 0.5 - from[i]).dot(way[i])
			spots[i] = from[i] + way[i] * maxf(least[i], straight)
	_bend(tool, coat, spots, way, pulls, side)


## La striscia del modello piegata lungo `spots`: X = larghezza, Y = quanto è avanti (0–1), Z = fuori.
func _bend(tool: SurfaceTool, coat: Surface, spots: PackedVector3Array, way: PackedVector3Array, pulls: Array, side: float) -> void:
	var frames: Array[Basis] = []
	var tilts := PackedVector2Array()      # di quanto si alza ogni orlo per stare sul vestito
	var arrays := _strap.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var half := 0.0
	for point in points:
		half = maxf(half, absf(point.x))
	for i in RINGS:
		var along := (spots[mini(i + 1, RINGS - 1)] - spots[maxi(i - 1, 0)]).normalized()
		var across := along.cross(way[i]).normalized()
		frames.append(Basis(across, along, across.cross(along)))
		var tilt := Vector2.ZERO
		if i > 0 and i < RINGS - 1:
			for k in 2:
				var rim := spots[i] + across * half * (1.0 if k else -1.0)
				var hit := coat.outermost(rim - way[i] * 0.1, way[i])
				if hit:
					tilt[k] = clampf((hit.position - rim).dot(way[i]) + LIFT, -0.006, 0.02)
		tilts.append(tilt)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for corner: int in arrays[Mesh.ARRAY_INDEX]:
		var point := points[corner]
		var at := clampf(point.y, 0.0, 1.0) * (RINGS - 1)
		var i := mini(int(at), RINGS - 2)
		var part := at - i
		var frame := frames[i]
		var lift := lerpf(_lift(tilts[i], point.x / half), _lift(tilts[i + 1], point.x / half), part)
		tool.set_uv(uvs[corner])
		tool.set_normal((frame.x * normals[corner].x + frame.y * normals[corner].y + frame.z * normals[corner].z).normalized())
		_weigh(tool, pulls[i], pulls[i + 1], part)
		tool.add_vertex(spots[i].lerp(spots[i + 1], part) + frame.x.lerp(frames[i + 1].x, part) * point.x + frame.z.lerp(frames[i + 1].z, part) * (point.z + lift))


static func _lift(tilt: Vector2, x: float) -> float:
	return tilt[1] * maxf(x, 0.0) + tilt[0] * maxf(-x, 0.0)


## Le quattro ossa che pesano di più fra i due anelli.
static func _weigh(tool: SurfaceTool, a: Dictionary, b: Dictionary, part: float) -> void:
	var all := {}
	for bone: int in a:
		all[bone] = a[bone] * (1.0 - part)
	for bone: int in b:
		all[bone] = all.get(bone, 0.0) + b[bone] * part
	var order := all.keys()
	order.sort_custom(func(x: int, y: int) -> bool: return all[x] > all[y])
	var bones := PackedInt32Array([0, 0, 0, 0])
	var weights := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var sum := 0.0
	for k in mini(4, order.size()):
		sum += all[order[k]]
	for k in mini(4, order.size()):
		bones[k] = order[k]
		weights[k] = all[order[k]] / sum
	tool.set_bones(bones)
	tool.set_weights(weights)
