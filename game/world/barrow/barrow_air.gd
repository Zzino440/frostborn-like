class_name BarrowAir
extends MultiMeshInstance3D
## Fuochi e aria di una stanza dei tumuli in una sola draw call (barrow_air.gdshader): fiamme con l'alone, braci, pulviscolo, gocce,
## neve sottile, fasci di luce dalle crepe. Il moto è nello shader: qui si dice solo dove, quanto grande e quanto forte.

enum Kind { FLAME, GLOW, EMBER, DUST, DRIP, SNOW, SHAFT, SOOT, SMOKE, PUFF, PYRE }

const SHADER := preload("res://game/world/barrow/barrow_air.gdshader")
const FLAMES := preload("res://assets/environment/barrow/barrow_flame_sheet_v01.png")      ## fuoco simulato: tools/flame/sim_torch_flame.py
const PYRES := preload("res://assets/environment/fire/fire_pyre_sheet_v01.png")            ## quello largo: --shape pyre
const PUFFS := preload("res://assets/environment/ground/puff_v01.png")
const TRAP := Color(1.0, 0.45, 0.12)   ## fiamme delle trappole: sempre arancioni, si riconoscono in ogni tumulo
const STAYS := 1000.0                  ## `stays`: su una cosa che resta intera davanti al PG
const WEST := 2000.0                   ## `stays`: se ne va solo quando il PG entra nella stanza di lato, a ovest o a est (BarrowRoom.aside)
const EAST := 3000.0

static var material: ShaderMaterial

var margin := 2.5                      ## metri attorno ai piani che lo shader può muovere

var _items: Array[Array] = []          ## [Transform3D, Color, Color(tipo, seme, forza, alone)]
var _train: Dictionary[int, Array] = {}                ## fiamma → quello che le va dietro (scintille, fumo), [numero, quota della forza]
var _stale := false


static func dress() -> ShaderMaterial:
	if material == null:
		material = _made()
	return material


static func _made() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter(&"flame_tex", FLAMES)
	made.set_shader_parameter(&"pyre_tex", PYRES)
	made.set_shader_parameter(&"puff_tex", PUFFS)
	made.render_priority = 1
	return made


func _init() -> void:
	material_override = dress()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh.mesh = quad


## `extra` = quanto alone (fiamma) o su quanti metri si sparge (braci, pulviscolo). `stays` = quanti metri più a nord deve arrivare il PG
## perché se ne vada col suo muro (o STAYS, WEST, EAST): sta nella scala Z, più uno. Ritorna il numero con cui cambiarne la forza.
func put(kind: Kind, where: Vector3, size: Vector2, color: Color, level := 1.0, extra := 0.0, grain := randf(), stays := 0.0) -> int:
	_items.append([Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1.0 + stays)), where), color, Color(kind, grain, level, extra)])
	if not _stale:
		_stale = true
		_fill.call_deferred()
	return _items.size() - 1


## Il nero che una torcia lascia sul muro: `out` = verso cui guarda il muro.
func stain(where: Vector3, out: Vector3, size: Vector2, level: float, stays := 0.0) -> void:
	put(Kind.SOOT, where, size, Color.BLACK, level)
	_items[-1][0] = Transform3D(Basis(out.cross(Vector3.UP).normalized() * size.x, Vector3.UP * size.y, out * (1.0 + stays)), where)


## Scintille e fumo di una fiamma: si accendono e si spengono con lei.
func follow(flame: int, item: int, share: float) -> void:
	_train.get_or_add(flame, []).append([item, share])


func set_level(i: int, level: float) -> void:
	for pair: Array in _train.get(i, []):
		set_level(pair[0], level * pair[1])
	var data: Color = _items[i][2]
	if is_equal_approx(data.b, level):
		return
	data.b = level
	_items[i][2] = data
	if not _stale:
		multimesh.set_instance_custom_data(i, data)


func _fill() -> void:
	_stale = false
	multimesh.instance_count = _items.size()
	var box := AABB()
	for i in _items.size():
		var pose: Transform3D = _items[i][0]
		multimesh.set_instance_transform(i, pose)
		multimesh.set_instance_color(i, _items[i][1])
		multimesh.set_instance_custom_data(i, _items[i][2])
		box = AABB(pose.origin, Vector3.ZERO) if i == 0 else box.expand(pose.origin)
	custom_aabb = box.grow(margin)         # lo shader sposta i piani: la scatola la diamo noi
