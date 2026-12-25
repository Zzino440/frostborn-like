class_name Rain
extends Node3D
## La pioggia attorno a dove guarda la camera (docs/world.md → «Pioggia»): gocce che cadono e schizzi dove toccano terra. Due mesh in
## tutto, mosse nei vertici: niente particelle da simulare, due draw call. Terra bagnata e pozze le fa terrain_light.gdshader, il resto
## si scurisce da sé (snow.gdshaderinc). La mette e la comanda Wind.

const DROPS := 1100
const SPLASHES := 260
const FALL := 13.0                     ## m/s
const LEAN := Vector2(1.0, 6.5)        ## m/s nel verso del vento, a vento 0 e a vento 1

var _fallen := 0.0                     ## metri caduti finora: sommati qui, così una raffica le piega senza farle saltare
var _drops := _cloud(DROPS, preload("res://game/world/ambience/rain_drops.gdshader"))
var _splashes := _cloud(SPLASHES, preload("res://game/world/ambience/rain_splash.gdshader"))


func _init() -> void:
	name = "Rain"


## Altezze del terreno (Wind.read_ground): dove cadono gli schizzi.
func read_ground(heights: Texture2D) -> void:
	_splashes.set_shader_parameter(&"ground", heights)


## `at` = dove guarda la camera, `amount` quanta (0–1), `force` il vento di adesso (0–1).
func fall(at: Vector3, amount: float, dir: Vector3, force: float, delta: float) -> void:
	_fallen += FALL * delta
	var lean := dir * lerpf(LEAN.x, LEAN.y, force) / FALL
	_drops.set_shader_parameter(&"fallen", _fallen)
	_drops.set_shader_parameter(&"lean", Vector2(lean.x, lean.z))
	for look: ShaderMaterial in [_drops, _splashes]:
		look.set_shader_parameter(&"focus", at)
		look.set_shader_parameter(&"amount", amount)


## Una mesh di `count` quadratini: ogni vertice porta tre numeri a caso del suo (VERTEX), l'angolo (UV) e due numeri in più (UV2).
func _cloud(count: int, shader: Shader) -> ShaderMaterial:
	var dice := RandomNumberGenerator.new()
	dice.seed = count
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var corners := PackedVector2Array()
	var more := PackedVector2Array()
	var order := PackedInt32Array()
	for i in count:
		var mine := Vector3(dice.randf(), dice.randf(), dice.randf())
		var two := Vector2((i + 0.5) / count, dice.randf())
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			points.append(mine)
			corners.append(corner)
			more.append(two)
		for k in [0, 1, 2, 0, 2, 3]:
			order.append(i * 4 + k)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = more
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var look := ShaderMaterial.new()
	look.shader = shader
	mesh.surface_set_material(0, look)
	var cloud := MeshInstance3D.new()
	cloud.mesh = mesh
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.custom_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	add_child(cloud)
	return look
