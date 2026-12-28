class_name BreathFan
extends MeshInstance3D
## Il fiato che si vede: fili d'aria che corrono, sempre più in fretta, fra la bocca e il bordo del ventaglio di chi aspira o soffia, fino
## all'istante del colpo. Anche il sangue che lo Scarno si beve. Un disegno solo, si toglie da sé.
##   var fan := BreathFan.spawn(self, mouth, ahead, 5.0, 70.0, 1.2, {near = Color.RED})
##   fan.stop()                      # colpo annullato: quello che c'è sfuma

const THREADS := 46
const STEPS := 12
const LOOK := {near = Color(1.0, 0.2, 0.1), far = Color(0.5, 0.45, 0.41), thick = 0.5, wide = 1.0, out = false, fast = 3.4, waves = 0.0}
const FADE := 0.22

static var _threads: ArrayMesh         ## uguali per tutti: li apre lo shader

var _look := ShaderMaterial.new()
var _tween: Tween


## `mouth` = dove sta la bocca di `body`; `seconds` a quando arriva il colpo. In `wish`: colori alla bocca (`near`) e al bordo (`far`),
## `thick` quanto coprono i fili, `wide` quanto sono larghi, `fast` quante volte si percorrono, `out` = soffia: parte forte e si spegne, dal
## colpo in poi (`seconds` = quanto dura); `waves` = una voce: i fili corrono insieme, a fronti, tanti per volta.
static func spawn(body: Node3D, mouth: Vector3, ahead: Vector3, reach: float, arc_deg: float, seconds: float, wish := {}) -> BreathFan:
	var opt := LOOK.merged(wish, true)
	var ground := body.global_position.y
	var parent := body.get_parent() as Node3D
	var me := BreathFan.new()
	me.custom_aabb = AABB(Vector3(-reach, 0.0, -reach), Vector3(reach * 2.0, 3.0, reach * 2.0))
	for part: Array in [[&"arc", deg_to_rad(arc_deg)], [&"reach", reach], [&"mouth", Vector3(0.0, mouth.y - ground, 0.0)], [&"out_way", 1.0 if opt.out else -1.0],
			[&"near_color", opt.near], [&"far_color", opt.far], [&"thick", opt.thick], [&"wide", opt.wide], [&"waves", opt.waves]]:
		me._look.set_shader_parameter(part[0], part[1])
	me.rotation.y = atan2(ahead.x, ahead.z)
	me.position = parent.to_local(Vector3(mouth.x, ground, mouth.z))
	parent.add_child(me)
	me._tween = me.create_tween().set_parallel()
	GaldrEffect.glide(me._tween, me._look, &"shown", 0.0, 1.0, 0.08 if opt.out else seconds * 0.7)
	GaldrEffect.glide(me._tween, me._look, &"run", 0.0, opt.fast, seconds + FADE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if opt.out else Tween.EASE_IN)
	me._tween.chain().tween_callback(me.stop)
	return me


## La testa si muove, e i fili con lei.
func follow(mouth: Vector3) -> void:
	_look.set_shader_parameter(&"mouth", to_local(mouth))


## Lo shader non deve prepararsi a metà scontro: uno nel caricamento, dal `warm` di chi lo usa.
static func warm(holder: Node3D, at: Vector3) -> void:
	var me := BreathFan.new()
	me._look.set_shader_parameter(&"shown", 0.05)
	holder.add_child(me)
	me.global_position = at


func _init() -> void:
	if _threads == null:
		_threads = _weave()
	mesh = _threads
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shader = preload("res://game/world/enemies/breath_fan.gdshader")
	material_override = _look


func stop() -> void:
	_tween.kill()
	_tween = create_tween()
	GaldrEffect.glide(_tween, _look, &"shown", _look.get_shader_parameter(&"shown"), 0.0, FADE)
	_tween.tween_callback(queue_free)


## I fili, uno per ogni fetta del ventaglio: vicino a terra o ad altezza d'uomo, lunghi e corti.
static func _weave() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in THREADS:
		var thread := Vector3((i + dice.randf()) / THREADS - 0.5, dice.randf_range(0.06, 1.5), dice.randf_range(0.7, 1.0))
		var how := Vector2(dice.randf(), dice.randf_range(0.010, 0.034))
		for j in STEPS + 1:
			for side in [-1.0, 1.0]:
				made.set_uv(Vector2(side, float(j) / STEPS))
				made.set_uv2(how)
				made.add_vertex(thread)
		var first := i * (STEPS + 1) * 2
		for j in STEPS:
			for k: int in [0, 1, 2, 2, 1, 3]:
				made.add_index(first + j * 2 + k)
	return made.commit()
