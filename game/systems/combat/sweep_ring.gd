class_name SweepRing
extends MeshInstance3D
## Il giro di lama del terzo colpo (via di Týr, Falce): un anello all'altezza della cintura che si allarga fin dove arriva il
## colpo e svanisce. Anche l'aria che spinge un re quando ulula o s'infuria (LordKing), del suo colore. Un disegno solo, si toglie da sé.

const HEIGHT := 0.8
const SECONDS := 0.3
const WAVE := preload("res://game/systems/galdr/galdr_wave.gdshader")

static var _quad: PlaneMesh


static func spawn(body: Node3D, reach: float, color := Color(0.95, 0.62, 0.25, 0.9), hot := Color(1.0, 0.93, 0.78), seconds := SECONDS) -> void:
	if not _quad:
		_quad = PlaneMesh.new()
	var me := SweepRing.new()
	me.mesh = _quad
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	me.scale = Vector3.ONE * reach             # la griglia è di 2 m: metà lato = `reach`
	var look := ShaderMaterial.new()
	look.shader = WAVE
	for part: Array in [[&"size", reach * 2.0], [&"color", color], [&"hot", hot],
			[&"width", 0.3], [&"trail", 1.5], [&"front", reach * 0.3]]:
		look.set_shader_parameter(part[0], part[1])
	me.material_override = look
	body.get_parent().add_child(me)
	me.global_position = body.global_position + Vector3.UP * HEIGHT
	var tween := me.create_tween().set_parallel()
	GaldrEffect.glide(tween, look, &"front", reach * 0.3, reach * 0.96, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	GaldrEffect.glide(tween, look, &"fade", 1.0, 0.0, seconds * 1.3).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(me.queue_free)
