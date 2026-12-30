class_name SnowLay
## Dove si posa la neve attorno agli oggetti (docs/world.md → «Neve»): ammucchiata contro rocce, muri e tronchi, di più sottovento,
## e poca sotto le chiome. Si scrive una volta al caricamento nell'alfa del color map (0,5 = come altrove), che il gioco non salva;
## la legge terrain_light.gdshader. Così la neve ha un motivo per stare dove sta.

const REACH := 3.0              ## metri attorno a un oggetto
const PILE := 0.45              ## quanto si alza contro un oggetto…
const LEE := 0.5                ## …e in più sottovento
const SHELTER := Vector2(0.7, 2.7)   ## metri dal tronco: al riparo della chioma fino al primo, come altrove dal secondo
const BARE := 0.62              ## quanta ne manca lì sotto
const COLLAR := 0.8             ## quanta se ne ammucchia contro il tronco: il piede dell'albero ci affonda (tree_wood.gdshader)
const GROUP := &"leafy"         ## gli alberi con la chioma ancora in piedi
const LEAFY: PackedStringArray = ["tree_fir.tscn", "tree_fir_old.tscn", "tree_fir_snow.tscn", "tree_scots.tscn", "tree_bent.tscn", "tree_birch.tscn",
		"tree_oak.tscn", "tree_pine.tscn"]   ## alberi con la chioma


static func paint(map: Node3D, data: Terrain3DData, half: float) -> void:
	var side := ceili(half) * 2 + 1
	var lay := PackedFloat32Array()
	lay.resize(side * side)
	var from := -ceili(half)
	var wind := map.get_node_or_null(^"Ambience/Wind")
	var lee := Vector2.from_angle(deg_to_rad(wind.direction_deg if wind else 20.0))
	var edge := FastNoiseLite.new()
	edge.seed = 4
	edge.frequency = 0.33
	for body: StaticBody3D in map.find_children("*", "StaticBody3D", true, false):
		if body.get_parent() is MapEdge or body.is_queued_for_deletion():   # alberi già tagliati della base
			continue
		if body.has_meta(&"buried"):       # il terreno gli sale addosso (la porta di una cripta): niente mucchi né ombra al piede
			continue
		var at := map.to_local(body.global_position)
		if body.scene_file_path.get_file() in LEAFY:
			_shelter(lay, side, from, at, lee, edge)
			continue
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			_heap(lay, side, from, map, shape, lee)
	for z in side:
		for x in side:
			var p := Vector3(from + x, 0.0, from + z)
			if not is_nan(data.get_roughness(p)):   # l'alfa del color map si scrive solo così: set_color lo scarta
				data.set_roughness(p, clampf(0.5 + 0.5 * lay[z * side + x], 0.0, 1.0))
	_weld_regions(data, from, side)
	data.update_maps()


## Il color map non sfuma fra una regione di Terrain3D e l'altra: due valori diversi ai lati del confine fanno un taglio dritto nel
## suolo. Ai due lati si mette la media.
static func _weld_regions(data: Terrain3DData, from: int, side: int) -> void:
	for along in range(from, from + side):
		_weld(data, Vector3(-1.0, 0.0, along), Vector3(0.0, 0.0, along))
	for along in range(from, from + side):
		_weld(data, Vector3(along, 0.0, -1.0), Vector3(along, 0.0, 0.0))


static func _weld(data: Terrain3DData, a: Vector3, b: Vector3) -> void:
	var col := data.get_color(a).lerp(data.get_color(b), 0.5)
	if is_nan(col.r):
		return
	var lay := (data.get_roughness(a) + data.get_roughness(b)) * 0.5
	for p: Vector3 in [a, b]:
		data.set_color(p, col)
		data.set_roughness(p, lay)


## Sotto una chioma: poca neve, dal bordo irregolare e più largo sottovento, e il mucchietto contro il tronco.
static func _shelter(lay: PackedFloat32Array, side: int, from: int, at: Vector3, lee: Vector2, edge: FastNoiseLite) -> void:
	const REACHED := 3.8
	for z in range(maxi(floori(at.z - REACHED) - from, 0), mini(ceili(at.z + REACHED) - from, side - 1) + 1):
		for x in range(maxi(floori(at.x - REACHED) - from, 0), mini(ceili(at.x + REACHED) - from, side - 1) + 1):
			var off := Vector2(from + x - at.x, from + z - at.z)
			var d := off.length()
			var bent := d + edge.get_noise_2d((from + x) * 2.6 + 40.0, (from + z) * 2.6) * 1.1 - 0.35 * off.normalized().dot(lee)
			lay[z * side + x] += COLLAR * exp(-maxf(d - 0.5, 0.0) / 0.42) - BARE * (1.0 - smoothstep(SHELTER.x, SHELTER.y, bent))


static func _heap(lay: PackedFloat32Array, side: int, from: int, map: Node3D, shape: CollisionShape3D, lee: Vector2) -> void:
	var h := Vector2(0.3, 0.3)
	if shape.shape is BoxShape3D:
		h = Vector2(shape.shape.size.x, shape.shape.size.z) * 0.5
	elif shape.shape is CylinderShape3D or shape.shape is SphereShape3D or shape.shape is CapsuleShape3D:
		h = Vector2.ONE * float(shape.shape.radius)
	var t := map.global_transform.affine_inverse() * shape.global_transform
	var inv := t.affine_inverse()
	var r := h.length() + REACH
	for z in range(maxi(floori(t.origin.z - r) - from, 0), mini(ceili(t.origin.z + r) - from, side - 1) + 1):
		for x in range(maxi(floori(t.origin.x - r) - from, 0), mini(ceili(t.origin.x + r) - from, side - 1) + 1):
			var p := Vector3(from + x, t.origin.y, from + z)
			var near := _dist(inv * p, h)
			var tail := _dist(inv * (p - Vector3(lee.x, 0.0, lee.y) * 1.3), h)
			var k := PILE * exp(-near / 0.6) + LEE * exp(-tail / 0.7)
			lay[z * side + x] = maxf(lay[z * side + x], minf(k, 1.0)) if lay[z * side + x] >= 0.0 else lay[z * side + x] + k * 0.5


static func _dist(p: Vector3, h: Vector2) -> float:
	return Vector2(maxf(absf(p.x) - h.x, 0.0), maxf(absf(p.z) - h.y, 0.0)).length()
