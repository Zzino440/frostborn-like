class_name SunShafts
extends Node3D
## Fasci di luce fra gli alberi (docs/world.md → «Ambientazione»): il sole basso passa nei varchi veri fra le chiome, si vede nell'aria,
## porta pulviscolo e lascia una chiazza chiara dove tocca terra. Quanto si vedono lo dice l'atmosfera (`AtmosphereData.shafts`): col
## coperto niente. Li mette GameMap nelle terre boscose (GameMap.shafts), quando gli alberi sono al loro posto. Tre draw call.

const LOOK := preload("res://game/world/ambience/sun_shafts.gdshader")
const POOL := preload("res://game/world/ambience/sun_pool.gdshader")
const MOTES := preload("res://game/world/ambience/sun_motes.gdshader")
const SMOKE := preload("res://assets/environment/air/air_fog_bank_v01.png")
const SUNSET := preload("res://data/world/light/sunset.tres")
const WARM_UP := 6                     ## fotogrammi in cui si disegna spento sotto il caricamento: la grafica è pronta quando fa sera (Hunt)
const WIDTH := Vector2(1.2, 2.7)       ## m
const EACH := 3                        ## fasci in un varco: il primo pieno, gli altri più tenui accanto
const TOP := 6.5                       ## m d'altezza da cui scendono
const CROWN := Vector2(1.9, 6.5)       ## m, chioma di un pino: raggio in basso e altezza (un cono)
const BESIDE := Vector2(0.3, 1.1)      ## m fra la chioma e il raggio
const APART := 5.0                     ## m fra un varco e l'altro
const TRIES := 6                       ## punti provati attorno a ogni albero
const MOTES_EACH := 24
const POOL_WIDTH := 3.0
const STRENGTH := 0.2
const GOLD := Color(1.0, 0.95, 0.78)   ## più carico del sole: pallido sembrava terra battuta, di più è arancione
const FULL_SUN := 2.5                  ## energia del sole con cui sono pieni

var spots: Array[Vector3] = []         ## dove i fasci toccano terra
var _map: GameMap
var _count := 0
var _ambience: Node3D
var _sun: DirectionalLight3D
var _beams := _layer(LOOK, PlaneMesh.new())
var _pools := _layer(POOL, PlaneMesh.new())
var _dust := _layer(MOTES, QuadMesh.new())
var _laid_at := -1.0                   ## alzo del sole (gradi) per cui sono stati cercati i varchi
var _warm := WARM_UP
var _seen := Vector3.ZERO              ## forza, alzo ed energia dell'ultima volta


func _init(map: GameMap, count: int) -> void:
	name = "SunShafts"
	_map = map
	_count = count
	_ambience = map.get_node(^"Ambience")
	_sun = _ambience.get_node(^"Sun")
	_look(_beams).set_shader_parameter(&"smoke", SMOKE)


func _ready() -> void:
	_lay(SUNSET.sun_elevation)         # subito: a metà visita sarebbe uno scatto


func _process(_delta: float) -> void:
	if _warm > 0:
		_warm -= 1
		return
	var sky: AtmosphereData = _ambience.sky
	if sky.shafts > 0.0 and not is_equal_approx(_laid_at, sky.sun_elevation):
		_lay(sky.sun_elevation)
	var power: float = _ambience.shafts if Settings.get_quality() > 0 else 0.0      # a qualità Bassa niente
	var now := Vector3(power, _sun.rotation.x, _sun.light_energy)
	if now.is_equal_approx(_seen):
		return
	_seen = now
	visible = power > 0.01
	if not visible:
		return
	power *= STRENGTH * minf(_sun.light_energy / FULL_SUN, 1.0)
	for layer: MultiMeshInstance3D in [_beams, _pools, _dust]:
		_look(layer).set_shader_parameter(&"light", _sun.light_color * GOLD)
		_look(layer).set_shader_parameter(&"strength", power)
	_look(_beams).set_shader_parameter(&"toward_sun", _sun.global_basis.z)


## Cerca i varchi per questo alzo del sole e ci mette fasci, pulviscolo e chiazze.
func _lay(elevation: float) -> void:
	_laid_at = elevation
	var up := Basis.from_euler(Vector3(-deg_to_rad(elevation), _sun.rotation.y, 0.0)).z
	var slant := up / up.y                                          # di quanto ci si sposta salendo di un metro lungo il raggio
	var across := Vector3(-up.z, 0.0, up.x).normalized()
	var trees: Array[Vector3] = []
	for tree: ResourceNode in _map.find_children("*", "ResourceNode", true, false).filter(func(n: ResourceNode) -> bool: return n.falls):
		trees.append(tree.global_position)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(_map.map_id) + trees.size()
	var gaps: Array[Vector3] = []                                   # x e z dove il raggio tocca terra, y quante chiome sfiora
	for tree in trees:
		for i in TRIES:
			var h := dice.randf_range(2.0, 4.0)
			var side := (_crown(h) + dice.randf_range(BESIDE.x, BESIDE.y)) * (1.0 if i % 2 else -1.0)
			var at := tree + across * side - slant * h
			var near := _crowns_near(at, slant, trees)
			if near > 0:
				gaps.append(Vector3(at.x, near, at.z))
	gaps.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)      # prima i varchi stretti fra più alberi
	spots.clear()
	var inside: float = _map.get_node(^"MapEdge").fog_start
	for gap in gaps:
		if spots.size() >= _count:
			break
		var at := Vector3(gap.x, 0.0, gap.z)
		if maxf(absf(at.x), absf(at.z)) < inside and spots.all(func(p: Vector3) -> bool: return Vector2(p.x - at.x, p.z - at.z).length() > APART):
			at.y = Ground.height(_map.terrain.data, at)
			spots.append(at)
	_beams.multimesh.instance_count = spots.size() * EACH
	_pools.multimesh.instance_count = spots.size()
	_dust.multimesh.instance_count = spots.size() * MOTES_EACH
	var length := TOP / up.y
	for i in spots.size():
		var at := spots[i]
		for k in EACH:
			var side := (1.0 if k == 1 else -1.0) * minf(k, 1.0)
			var there := at + across * dice.randf_range(0.5, 1.2) * side - up * dice.randf_range(0.0, 1.5) * minf(k, 1.0)
			_beams.multimesh.set_instance_transform(i * EACH + k, Transform3D(Basis(), there))
			_beams.multimesh.set_instance_custom_data(i * EACH + k,
					Color(dice.randf_range(WIDTH.x, WIDTH.y), length * dice.randf_range(0.8, 1.1), 1.0 if k == 0 else dice.randf_range(0.35, 0.7), dice.randf()))
		var flat := Basis(Quaternion(Vector3.UP, Ground.normal(_map.terrain.data, at, 2.0))) * Basis(Vector3.UP, atan2(up.x, up.z))
		_pools.multimesh.set_instance_transform(i, Transform3D(flat * Basis.from_scale(Vector3(POOL_WIDTH, 1.0, POOL_WIDTH * 0.8 / up.y)), at + Vector3.UP * 0.12))
		for k in MOTES_EACH:
			var mote := at + up * dice.randf_range(0.6, length * 0.55) + Vector3(dice.randfn(0.0, 0.6), dice.randfn(0.0, 0.3), dice.randfn(0.0, 0.6))
			_dust.multimesh.set_instance_transform(i * MOTES_EACH + k, Transform3D(Basis(), mote))
			_dust.multimesh.set_instance_custom_data(i * MOTES_EACH + k, Color(dice.randf(), dice.randf(), dice.randf(), dice.randf()))


## Quante chiome sfiora il raggio che tocca terra in `at`; 0 se una lo ferma.
func _crowns_near(at: Vector3, slant: Vector3, trees: Array[Vector3]) -> int:
	var near := 0
	for tree in trees:
		var closest := INF
		for h: float in [1.5, 2.5, 3.5, 4.5, 5.5]:
			closest = minf(closest, Vector2(at.x + slant.x * h - tree.x, at.z + slant.z * h - tree.z).length() - _crown(h))
		if closest < BESIDE.x * 0.5:
			return 0
		near += int(closest < BESIDE.y * 1.5)
	return near


func _crown(h: float) -> float:
	return CROWN.x * (1.0 - h / CROWN.y)


func _layer(shader: Shader, mesh: PrimitiveMesh) -> MultiMeshInstance3D:
	var look := ShaderMaterial.new()
	look.shader = shader
	mesh.set(&"size", Vector2.ONE)
	mesh.material = look
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_custom_data = true
	node.multimesh.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 120))
	add_child(node)
	return node


func _look(layer: MultiMeshInstance3D) -> ShaderMaterial:
	return (layer.multimesh.mesh as PrimitiveMesh).material
