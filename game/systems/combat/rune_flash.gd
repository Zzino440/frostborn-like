class_name RuneFlash
extends MeshInstance3D
## La runa d'oro dei colpi forti (docs/combat.md → «Il Guerriero»): si accende a terra sotto il terzo colpo della catena e sotto
## Giro e Balzo, si stringe di scatto e si spegne. Un disegno solo, senza luci; si toglie da sé.

const SHADER := preload("res://game/systems/combat/rune_flash.gdshader")
const POP := 0.12                      ## secondi in cui si stringe alla sua misura
const SECONDS := 0.6

static var _quad: PlaneMesh


## `at` = punto a terra, `radius` = metri dal centro all'orlo. Il segno si legge dalla camera, comunque sia girato il colpo.
static func spawn(parent: Node, at: Vector3, glyph: Texture2D, radius: float) -> void:
	if not _quad:
		_quad = PlaneMesh.new()
	var me := RuneFlash.new()
	me.mesh = _quad
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter(&"glyph", glyph)
	me.material_override = look
	parent.add_child(me)
	me.global_position = at + Vector3.UP * 0.08
	var camera := me.get_viewport().get_camera_3d()
	me.rotation.y = camera.global_rotation.y if camera else 0.0
	var tween := me.create_tween().set_parallel()
	tween.tween_property(me, ^"scale", Vector3(radius, 1.0, radius), POP).from(Vector3(radius, 1.0, radius) * 1.35) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	GaldrEffect.glide(tween, look, &"heat", 1.0, 0.0, SECONDS * 0.6)
	GaldrEffect.glide(tween, look, &"fade", 1.0, 0.0, SECONDS * 0.55).set_delay(SECONDS * 0.45)
	tween.chain().tween_callback(me.queue_free)
