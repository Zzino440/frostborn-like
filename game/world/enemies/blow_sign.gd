class_name BlowSign
extends MeshInstance3D
## Il lampo di un nemico che sta per colpire (docs/combat.md → «Quando schivare»): si accende davanti a lui EnemyMoveData.READ
## secondi prima dell'impatto, con un anello che gli si stringe attorno: chiuso l'anello, arriva il colpo. Stesso segno e stesso
## tempo per ogni nemico e ogni colpo, così si impara una volta sola. Sul pulsante della schivata si chiude lo stesso anello.
## Un disegno solo, senza luci; quello che manca lo chiede al nemico: se il colpo si annulla sparisce da sé.

const SHADER := preload("res://game/world/enemies/blow_sign.gdshader")
const SIDE := 1.25                     ## metri, su un nemico alto come un uomo
const MAN := 2.15                      ## EnemyData.bar_height di chi è alto come un uomo
const AHEAD := 0.6                     ## metri davanti al petto (o alle spalle di una bestia): sul corpo, non sull'arma che sporge

static var _quad: QuadMesh

var _me: Enemy
var _look := ShaderMaterial.new()


func _init(me: Enemy) -> void:
	if not _quad:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE * SIDE
	mesh = _quad
	_look.shader = SHADER
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()
	if not me:
		return
	_me = me
	var top := me.data.bar_height
	scale = Vector3.ONE * clampf(top / MAN, 0.8, 1.5)
	position = Vector3(0.0, top * 0.6, AHEAD)
	me.add_child(self)


func _ready() -> void:
	set_process(false)


## Sta caricando un colpo: da qui guarda quanto manca.
func watch() -> void:
	set_process(true)


func _process(_delta: float) -> void:
	var left := _me.blow_left()
	visible = left <= EnemyMoveData.READ
	if visible:
		_look.set_shader_parameter(&"left", clampf(left / EnemyMoveData.READ, 0.0, 1.0))
	elif _me.state != Enemy.State.ATTACK:
		set_process(false)


## Sotto la schermata di caricamento: acceso un attimo, così la GPU ne prepara la grafica prima del primo colpo.
static func warm(parent: Node3D) -> void:
	var me := BlowSign.new(null)
	parent.add_child(me)
	me.show()
