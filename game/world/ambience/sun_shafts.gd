class_name SunShafts
extends MultiMeshInstance3D
## Lame di luce fra gli alberi (docs/world.md → «Ambientazione»): il sole passa accanto alle chiome e si vede nell'aria. Seguono il sole
## dell'atmosfera di adesso: lunghe e dorate al tramonto, quasi niente sotto la nevicata. Le mette GameMap nelle terre boscose
## (GameMap.shafts), quando gli alberi sono al loro posto. Una draw call, nessuna texture.

const WIDTH := Vector2(2.4, 4.6)
const TOP := 6.5                       ## m d'altezza da cui scendono
const BESIDE := Vector2(1.6, 2.8)      ## m fra il tronco e il raggio
const FULL_SUN := 1.25                 ## energia del sole con cui sono piene
const LOW_SUN := 0.44                  ## seno dell'alzo al tramonto: più il sole è alto, più sono tenui

var _ambience: Node3D
var _sun: DirectionalLight3D
var _air: Environment
var _look := ShaderMaterial.new()
var _seen := Vector4.ZERO              ## alzo, energia, fiocchi e qualità grafica dell'ultima volta


func _init(map: GameMap, count: int) -> void:
	name = "SunShafts"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ambience = map.get_node(^"Ambience")
	_sun = _ambience.get_node(^"Sun")
	_air = _ambience.get_node(^"WorldEnvironment").environment
	var trees := map.find_children("*", "ResourceNode", true, false).filter(func(n: ResourceNode) -> bool: return n.falls)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(map.map_id) + trees.size()
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_look.shader = preload("res://game/world/ambience/sun_shafts.gdshader")
	quad.material = _look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = mini(count, trees.size())
	for i in multimesh.instance_count:
		var tree: Node3D = trees.pop_at(dice.randi() % trees.size())
		var at := tree.global_position + Vector3.FORWARD.rotated(Vector3.UP, dice.randf() * TAU) * dice.randf_range(BESIDE.x, BESIDE.y)
		multimesh.set_instance_transform(i, Transform3D(Basis(), at))
		multimesh.set_instance_custom_data(i, Color(dice.randf_range(WIDTH.x, WIDTH.y), TOP, dice.randf_range(0.5, 1.0), dice.randf()))
	custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 120))


func _process(_delta: float) -> void:
	var now := Vector4(_sun.rotation.x, _sun.light_energy, _ambience.snowfall, Settings.get_quality())
	if now.is_equal_approx(_seen):
		return
	_seen = now
	var up := _sun.global_basis.z
	_look.set_shader_parameter(&"toward_sun", up / maxf(up.y, 0.3))      # lunghezza misurata in altezza: col sole basso si allungano
	var air := _air.fog_light_color      # è l'aria a farle vedere: nel bosco cupo sono verdi, non beige
	_look.set_shader_parameter(&"light", _sun.light_color * air / maxf(air.r, maxf(air.g, air.b)))
	_look.set_shader_parameter(&"strength", 0.13 * minf(pow(now.y / FULL_SUN, 2.0), 1.0) * pow(minf(LOW_SUN / up.y, 1.0), 2.0) * (1.0 - now.z))
	visible = now.y > 0.05 and now.z < 0.95 and now.w > 0.0      # a qualità Bassa niente
