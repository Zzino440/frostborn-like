class_name HitSpark
extends MeshInstance3D
## Il punto in cui un colpo entra (docs/combat.md → «Chi prende il colpo»): un lampo di traverso alla direzione del colpo e
## qualche raggio, per un decimo di secondo. Chiaro se colpisce il PG, d'oro se è un colpo forte, rosso se lo prende lui.
##   HitSpark.spawn(map, punto, da_dove, colore, metri)
## Un disegno solo, senza luci né particelle; si toglie da sé.

const SHADER := preload("res://game/systems/combat/hit_spark.gdshader")
const SECONDS := 0.16
const STEEL := Color(1.0, 0.93, 0.78)
const GOLD := Color(1.0, 0.72, 0.3)
const PAIN := Color(1.0, 0.36, 0.2)

static var _quad: QuadMesh


static func spawn(parent: Node3D, at: Vector3, from: Vector3, color := STEEL, size := 1.3) -> void:
	if not _quad:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	var me := HitSpark.new()
	me.mesh = _quad
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	me.scale = Vector3.ONE * size
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter(&"color", color)
	look.set_shader_parameter(&"seed", randf() * 100.0)
	me.material_override = look
	me.position = parent.to_local(at)
	parent.add_child(me)
	var camera := me.get_viewport().get_camera_3d()
	if camera:
		var way := camera.global_basis.inverse() * (at - from)
		look.set_shader_parameter(&"turn", atan2(-way.y, way.x) + PI * 0.5 + randf_range(-0.4, 0.4))
	var tween := me.create_tween()
	tween.tween_method(func(age: float) -> void: look.set_shader_parameter(&"age", age), 0.0, 1.0, SECONDS)
	tween.tween_callback(me.queue_free)
