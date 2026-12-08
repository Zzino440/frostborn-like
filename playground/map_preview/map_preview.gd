extends Node3D
## Anteprima di un pezzo di mappa con le texture del terreno approvate (erba, terra, sottobosco).
## Tutto è generato in memoria all'avvio: nessun dato del terreno viene salvato.
## Alberi e rocce sono segnaposto (forme base) solo per giudicare l'insieme.

const GRASS := 0
const DIRT := 1
const FOREST := 2

@export var map_seed := 7
@export var half_size := 60            ## metà del lato dell'area dipinta (m)
@export var path_half_width := 1.6     ## metà larghezza del sentiero (m)
@export var hill_height := 2.0         ## ondulazione del terreno (m)
@export var tree_spacing := 4.5        ## distanza media tra gli alberi (m)
@export var edge_width := 0.12         ## larghezza della fascia bosco/prato (valore del rumore)
@export var forest_tint := Color(0.78, 0.8, 0.76)   ## sotto gli alberi: più scuro e meno arancio
@export var edge_tint := Color(0.9, 0.92, 0.85)     ## prato al margine del bosco, in ombra

@onready var _t: Terrain3D = $Terrain3D

var _forest := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _jitter := FastNoiseLite.new()


func _ready() -> void:
	for n in [_forest, _hills, _jitter]:
		n.seed = map_seed
	_forest.frequency = 0.025
	_hills.frequency = 0.012
	_jitter.frequency = 0.25
	for a in _t.assets.texture_list:
		a.detiling_rotation = 0.15
		a.detiling_shift = 0.25
	for v in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		_t.data.add_region_blankp(v)
	_paint()
	_t.data.update_maps()
	_place_trees()
	_place_rocks()


## Valore grezzo del bosco: > 0 dentro, < 0 fuori. Il bosco occupa soprattutto il lato nord (z negativo).
func _forest_value(x: float, z: float) -> float:
	return _forest.get_noise_2d(x, z) * 0.8 - z / 70.0 + _jitter.get_noise_2d(x, z) * 0.05


## 0..1: quanto un punto è "bosco". Fascia di passaggio larga (`edge_width`): aghi che invadono il prato.
func _forest_weight(x: float, z: float) -> float:
	return smoothstep(-edge_width, edge_width, _forest_value(x, z))


func _path_center(x: float) -> float:
	return 10.0 * sin(x * 0.045) + 4.0 * sin(x * 0.11 + 1.0)


## 0..1: quanto un punto è "sentiero" (bordi irregolari).
func _path_weight(x: float, z: float) -> float:
	var d := absf(z - _path_center(x)) + _jitter.get_noise_2d(x * 1.7, z * 1.7) * 0.6
	return smoothstep(path_half_width + 1.2, path_half_width - 0.3, d)


func _paint() -> void:
	for x in range(-half_size, half_size + 1):
		for z in range(-half_size, half_size + 1):
			var p := Vector3(x, 0, z)
			var wf := _forest_weight(x, z)
			var wp := _path_weight(x, z)
			var h := _hills.get_noise_2d(x, z) * hill_height - wp * 0.15
			_t.data.set_height(p, h)
			# mappa colore: moltiplica l'albedo. Il margine del prato si scurisce già prima che arrivino gli aghi.
			var shade := smoothstep(-edge_width * 2.5, -edge_width, _forest_value(x, z))
			var tint := Color.WHITE.lerp(edge_tint, shade).lerp(forest_tint, wf)
			_t.data.set_color(p, Color(tint.r, tint.g, tint.b, 0.5))  # alfa 0.5 = roughness invariata
			if wp > 0.01:
				_t.data.set_control_base_id(p, FOREST if wf > 0.5 else GRASS)
				_t.data.set_control_overlay_id(p, DIRT)
				_t.data.set_control_blend(p, wp)
			else:
				_t.data.set_control_base_id(p, GRASS)
				_t.data.set_control_overlay_id(p, FOREST)
				_t.data.set_control_blend(p, wf)


func _place_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	var xf: Array[Transform3D] = []
	var x := -half_size + 2.0
	while x < half_size - 2.0:
		var z := -half_size + 2.0
		while z < half_size - 2.0:
			var px := x + rng.randf_range(-1.5, 1.5)
			var pz := z + rng.randf_range(-1.5, 1.5)
			if _forest_weight(px, pz) > 0.8 and _path_weight(px, pz) < 0.01 and rng.randf() < 0.7:
				var s := rng.randf_range(0.8, 1.3)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
				xf.append(Transform3D(b, Vector3(px, _t.data.get_height(Vector3(px, 0, pz)), pz)))
			z += tree_spacing
		x += tree_spacing
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.25
	trunk.height = 2.0
	trunk.radial_segments = 6
	trunk.material = _mat(Color(0.3, 0.2, 0.13))
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.7
	crown.height = 5.5
	crown.radial_segments = 8
	crown.material = _mat(Color(0.13, 0.22, 0.14))
	_multimesh(trunk, xf, Vector3(0, 1.0, 0))
	_multimesh(crown, xf, Vector3(0, 4.2, 0))


func _place_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + 1
	var xf: Array[Transform3D] = []
	for i in 40:
		var px := rng.randf_range(-half_size, half_size)
		var pz := rng.randf_range(-half_size, half_size)
		if _path_weight(px, pz) > 0.01:
			continue
		var s := rng.randf_range(0.3, 1.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.3, s * 0.6, s))
		xf.append(Transform3D(b, Vector3(px, _t.data.get_height(Vector3(px, 0, pz)), pz)))
	var rock := SphereMesh.new()
	rock.radial_segments = 7
	rock.rings = 4
	rock.material = _mat(Color(0.42, 0.41, 0.38))
	_multimesh(rock, xf, Vector3.ZERO)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _multimesh(mesh: Mesh, xf: Array[Transform3D], offset: Vector3) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i].translated_local(offset))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)
