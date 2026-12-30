class_name FireStag
extends MeshInstance3D
## Il cervo di fuoco: il terzo colpo di un bastone con `StaffData.stag` (docs/combat.md → «Il Veggente»). È solo come si vede: a colpire è il
## dardo di sempre, e lui gli corre sotto coi piedi a terra. Balza fuori dalla brace, e dove il dardo scoppia lo attraversa e si sfalda.
## Con `flies` è una bestia con le ali (il drago): sta alla quota del dardo e batte le ali.
##   FireStag.follow(map, dardo, da_dove, vola)       poi  .scatter()

const SHADER := preload("res://game/systems/combat/fire_stag.gdshader")
const SIZE := 0.86
const GROWS := 0.13                    ## secondi da dentro la brace alla sua misura
const LANDS := 0.20                    ## …e per arrivare coi piedi a terra
const STRIDE := 3.6                    ## metri a balzo
const HOP := 0.22
const BEAT := 4.4                      ## metri a battito d'ali
const FLIES_AT := 1.0                  ## a che quota ha il corpo, nel suo modello
const SCATTER := 0.30                  ## secondi in cui si sfalda
const ONWARD := 0.45                   ## quota della sua corsa che tiene mentre si sfalda
const SPARK_EVERY := 0.03

static var _meshes := {}

var _bolt: Node3D
var _flies := false
var _look := ShaderMaterial.new()
var _from := Vector3.ZERO
var _speed := Vector3.ZERO
var _run := 0.0                        ## metri corsi
var _age := 0.0
var _gone := -1.0                      ## secondi da quando si sfalda (−1 = corre)
var _spark := 0.0


static func follow(map: Node, shape: PackedScene, bolt: Node3D, from: Vector3, flies := false) -> FireStag:
	var me := _made(shape)
	me._flies = flies
	me._look.set_shader_parameter(&"flies", flies)
	me._bolt = bolt
	me._from = from
	map.add_child(me)
	me.global_position = from
	me._place()
	return me


## Fermo in `at`, per far preparare lo shader durante il caricamento. Se ne va con `parent`.
static func warm(parent: Node, shape: PackedScene, at: Vector3) -> void:
	var me := _made(shape)
	me.set_physics_process(false)
	parent.add_child(me)
	me.global_position = at


static func _made(shape: PackedScene) -> FireStag:
	var me := FireStag.new()
	if not _meshes.has(shape):
		var scene := shape.instantiate()
		_meshes[shape] = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
	me.mesh = _meshes[shape]
	me._look.shader = SHADER
	me._look.set_shader_parameter(&"seed", randf() * 50.0)
	me.material_override = me._look
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return me


## Il dardo è arrivato: la corsa finisce attraverso chi ha preso. `rush` = chi è colpito da vicino, prima ancora che lui corra (m/s).
func scatter(rush := Vector3.ZERO) -> void:
	if _gone < 0.0:
		_gone = 0.0
		if rush != Vector3.ZERO:
			_speed = rush * Vector3(1, 0, 1)
			scale = Vector3.ONE * SIZE
			if _flies:
				global_position.y -= FLIES_AT * SIZE
			else:
				global_position.y = _ground(global_position)
		_sparks(16, 0.5)


func _physics_process(delta: float) -> void:
	_age += delta
	if _gone >= 0.0:
		_gone += delta
		global_position += _speed * ONWARD * delta
		_run += _speed.length() * ONWARD * delta
		_look.set_shader_parameter(&"gone", _gone / SCATTER)
		if _gone >= SCATTER:
			queue_free()
			return
	elif is_instance_valid(_bolt) and not _bolt.is_queued_for_deletion():
		var was := global_position
		_place()
		_speed = (global_position - was) * Vector3(1, 0, 1) / delta
		_run += _speed.length() * delta
	else:
		scatter()
	_look.set_shader_parameter(&"stride", _run / (BEAT if _flies else STRIDE))
	_spark -= delta
	if _spark <= 0.0:
		_spark = SPARK_EVERY
		_sparks(2, 0.35)


## Sotto il dardo: all'inizio scende dalla brace, poi tocca terra e va a balzi. Chi vola sta dov'è il dardo.
func _place() -> void:
	var at := _bolt.global_position
	var down := smoothstep(0.0, LANDS, _age)
	var ground := _ground(at)
	at.y = lerpf(_from.y - 0.9, ground + HOP * absf(sin(_run / STRIDE * TAU * 0.5)), down)
	scale = Vector3.ONE * SIZE * lerpf(0.25, 1.0, smoothstep(0.0, GROWS, _age))
	if _flies:
		at.y = _bolt.global_position.y - FLIES_AT * scale.y
	global_position = at
	var way := -_bolt.global_basis.z * Vector3(1, 0, 1)
	if way.length() > 0.01:
		rotation = Vector3(0.0, atan2(-way.x, -way.z), 0.0)


func _ground(at: Vector3) -> float:
	var map := get_tree().get_first_node_in_group(&"game_map")
	var height := Ground.height(map.terrain.data, at) if map and map.terrain else NAN
	return at.y - 1.0 if is_nan(height) else height


func _sparks(count: int, spread: float) -> void:
	Burst.spawn(get_parent(), global_position + Vector3.UP * 0.9 * scale.y + global_basis.z * 0.5, {count = count, color = Color(1.0, 0.66, 0.24),
			end = Color(0.9, 0.2, 0.05, 0.01), size = 0.1, speed = 1.6, seconds = 0.45, fall = 1.5, radius = spread, lift = 0.4, spread = 120.0, drag = 2.0, glow = true})
