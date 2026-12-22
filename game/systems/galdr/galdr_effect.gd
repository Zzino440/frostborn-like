class_name GaldrEffect
extends Node3D
## Quello che un galdr fa nel mondo, dal momento in cui il canto esce a quando svanisce: sta nella mappa (uscendo sparisce con
## lei) e si toglie da sé. Un galdr nuovo = uno script che estende questo e riscrive `_begin` (e `_process` se dura).
## Vale per chiunque canti: per il PG i nemici sono i bersagli della mappa, per un nemico è il PG.

const KING_BONUS := 0.25               ## danno in più per ogni re abbattuto
const WAVE := preload("res://game/systems/galdr/galdr_wave.gdshader")
const STEP := 0.7                      ## metri fra i vertici del disegno piegato sul terreno

var song: GaldrData
var caster: CollisionObject3D
var target: Health                     ## null = parte da chi canta
var force := 1.0                       ## moltiplicatore del danno

var _terrain: Terrain3D


static func release(data: GaldrData, by: CollisionObject3D, aim: Health = null) -> GaldrEffect:
	var me: GaldrEffect = data.effect.new()
	me.song = data
	me.caster = by
	me.target = aim
	var map := by.get_tree().get_first_node_in_group(&"game_map")
	if by.is_in_group(&"player"):
		me.force += KING_BONUS * (by.get_node(^"/root/Progress").kings as Array).size()
	(map if map else by.get_parent()).add_child(me)
	me.global_position = by.global_position
	me._terrain = map.terrain if map else null
	me.sound(data.sound, by.global_position)
	me._begin()
	return me


func _begin() -> void:
	pass


# --- chi colpire ----------------------------------------------------------

## I nemici vivi di chi canta entro `radius` metri da `at`.
func foes(at: Vector3, radius: float) -> Array[Health]:
	var out: Array[Health] = []
	for body: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP if caster.is_in_group(&"player") else &"player"):
		var health := Health.of(body)
		if health and health.is_alive() and flat(body.global_position - at).length() <= radius:
			out.append(health)
	return out


func strike(foe: Health, amount: float) -> void:
	foe.damage(amount * force, caster.global_position if is_instance_valid(caster) else global_position,
			caster if is_instance_valid(caster) else null)


static func body_of(foe: Health) -> Node3D:
	return foe.get_parent() as Node3D


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# --- come si vede e si sente ----------------------------------------------

## Onda (o anelli) dipinta a terra attorno a `at`, piegata sul terreno: parte dal centro e si guida coi parametri dello shader
## (`front` = metri a cui è arrivata, `fade`). Un disegno solo, trasparente, largo quanto serve.
func wave(at: Vector3, radius: float, look := {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WAVE
	material.set_shader_parameter(&"size", radius * 2.0)
	for key: StringName in look:
		material.set_shader_parameter(key, look[key])
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	plane.subdivide_width = ceili(plane.size.x / STEP) - 1
	plane.subdivide_depth = plane.subdivide_width
	var arrays := plane.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i].y = ground(at + points[i]) - at.y + 0.06
	arrays[Mesh.ARRAY_VERTEX] = points
	var laid := ArrayMesh.new()
	laid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	laid.surface_set_material(0, material)
	add_mesh(laid, at)
	return material


func add_mesh(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = at
	return node


## Porta un parametro del disegno da `from` a `to` in `seconds`, dentro `tween`.
static func glide(tween: Tween, look: ShaderMaterial, parameter: StringName, from: float, to: float, seconds: float) -> MethodTweener:
	return tween.tween_method(func(value: float) -> void: look.set_shader_parameter(parameter, value), from, to, seconds)


## Quota del suolo sotto `at` (al chiuso, senza terreno: la quota di chi canta).
func ground(at: Vector3) -> float:
	if _terrain:
		var y := Ground.height(_terrain.data, at)
		if not is_nan(y):
			return y
	return global_position.y


## Lampo di luce senza ombra che si spegne in `seconds`.
func flash(at: Vector3, color: Color, energy: float, reach: float, seconds: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	add_child(light)
	light.global_position = at
	create_tween().tween_property(light, ^"light_energy", 0.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	return light


func sound(stream: AudioStream, at: Vector3, volume_db := 0.0) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.unit_size = 8.0
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
	p.global_position = at + Vector3.UP
	p.play()


func shake(direction: Vector3, strength: float) -> void:
	if caster.has_method(&"nudge_camera"):
		caster.nudge_camera(direction, strength)
