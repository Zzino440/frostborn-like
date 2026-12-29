class_name HornMark
extends MeshInstance3D
## I palchi bruciati a terra dove il cervo di fuoco è scoppiato (FireStag). Un disegno solo, niente luci; si toglie da sé.

const SHADER := preload("res://game/systems/combat/horn_mark.gdshader")
const LASTS := 3.4
const LIFT := 0.05

static var _quad: PlaneMesh

var _look := ShaderMaterial.new()
var _age := 0.0


## `at` = punto a terra, `way` = dove correva il cervo, `size` = metri di lato.
static func burn(map: Node, shape: Texture2D, at: Vector3, way: Vector3, size: float) -> void:
	if not _quad:
		_quad = PlaneMesh.new()
		_quad.size = Vector2.ONE
	var me := HornMark.new()
	me.mesh = _quad
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	me._look.shader = SHADER
	me._look.set_shader_parameter(&"shape", shape)
	me._look.set_shader_parameter(&"lasts", LASTS)
	me.material_override = me._look
	map.add_child(me)
	me.global_position = at + Vector3.UP * LIFT
	me.rotation.y = atan2(-way.x, -way.z)
	me.scale = Vector3(size, 1.0, size)


func _process(delta: float) -> void:
	_age += delta
	_look.set_shader_parameter(&"age", _age)
	if _age >= LASTS:
		queue_free()
