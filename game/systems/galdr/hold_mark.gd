class_name HoldMark
extends MeshInstance3D
## Anello ai piedi di chi è tenuto fermo (Boato, Radici): si consuma in senso orario coi secondi che restano. Sta sul corpo e
## muore con lui.

const SHADER := preload("res://game/systems/galdr/hold_mark.gdshader")

static var _quad: PlaneMesh

var _health: Health


static func put(body: Node3D, seconds: float, color: Color) -> void:
	if not _quad:
		_quad = PlaneMesh.new()
		_quad.size = Vector2.ONE * 1.9
	var me := HoldMark.new()
	me.mesh = _quad
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"color", color)
	me.material_override = material
	me._health = Health.of(body)
	body.add_child(me)
	me.position.y = 0.12
	var tween := me.create_tween()
	GaldrEffect.glide(tween, material, &"left", 1.0, 0.0, seconds)
	tween.tween_callback(me.queue_free)
	if me._health:
		me._health.died.connect(me.queue_free)
