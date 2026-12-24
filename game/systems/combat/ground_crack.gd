class_name GroundCrack
extends MeshInstance3D
## La terra che si spacca sotto un colpo pesante (docs/combat.md → «Schianti»): crepe che corrono dal punto del colpo al bordo
## della forma annunciata, accese un attimo, poi scure finché si richiudono.
##   GroundCrack.split(map, at, verso, 2.8)                    # tutto attorno
##   GroundCrack.split(map, at, verso, 5.0, 70.0)              # a ventaglio
##   GroundCrack.run(map, at, verso, 6.5, 1.4)                 # lungo una striscia
## Sono nastri posati sul terreno: si disegnano solo le crepe, non tutta la forma. Un disegno solo, niente luci né texture.

const STEP := 0.34                     ## metri fra una svolta e l'altra
const LIFT := 0.03
const LASTS := 3.6
const MOST := 6                        ## insieme: oltre, la più vecchia si toglie

static var _open: Array[GroundCrack] = []

var _points := PackedVector3Array()
var _uvs := PackedVector2Array()
var _faces := PackedInt32Array()
var _far := 1.0                        ## metri dal colpo al bordo della forma
var _age := 0.0
var _look := ShaderMaterial.new()


static func split(parent: Node, at: Vector3, dir: Vector3, reach: float, arc_deg := 360.0, hot := Telegraph.DANGER) -> GroundCrack:
	var me := _new(reach, hot)
	var arc := deg_to_rad(arc_deg)
	var count := maxi(roundi((4.0 + reach * 1.3) * arc / TAU), 3)
	var first := atan2(dir.x, dir.z) + (randf() * TAU if arc_deg >= 360.0 else -arc * 0.5)
	for i in count:
		me._crack(Vector2.ZERO, first + arc * (i + 0.5 + randf_range(-0.28, 0.28)) / count, reach * randf_range(0.62, 1.0), randf_range(0.09, 0.14) + reach * 0.012)
	return me._lay(parent, at)


static func run(parent: Node, at: Vector3, dir: Vector3, length: float, width: float, hot := Telegraph.DANGER) -> GroundCrack:
	var me := _new(length, hot)
	var heading := atan2(dir.x, dir.z)
	me._crack(Vector2.ZERO, heading, length, 0.2)
	var side := 1.0
	var at_m := 0.5
	while at_m < length * 0.92:
		me._crack(Vector2(sin(heading), cos(heading)) * at_m, heading + side * randf_range(0.6, 1.0), width * randf_range(0.5, 0.75), 0.1, at_m)
		side = -side
		at_m += randf_range(0.45, 0.8)
	return me._lay(parent, at)


static func _new(far: float, hot: Color) -> GroundCrack:
	var me := GroundCrack.new()
	me._far = far
	me._look.shader = preload("res://game/systems/combat/ground_crack.gdshader")
	me._look.set_shader_parameter(&"hot", hot)
	me._look.set_shader_parameter(&"lasts", LASTS)
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return me


## Una crepa a zig-zag da `from` verso `heading`, sempre più sottile; le lunghe si diramano. `before` = metri già corsi fin lì.
func _crack(from: Vector2, heading: float, length: float, width: float, before := 0.0) -> void:
	var steps := maxi(ceili(length / STEP), 2)
	var at := from
	var bend := 1.0 if randf() < 0.5 else -1.0
	for i in steps + 1:
		var u := float(i) / steps
		var turn := heading + bend * randf_range(0.12, 0.5)
		var half := maxf(width * 0.5 * pow(1.0 - u, 0.7) * randf_range(0.75, 1.25), 0.016)   # più sottile di così diventa un tratteggio
		var side := Vector2(cos(turn), -sin(turn)) * half
		for edge: float in [-1.0, 1.0]:
			var p := at + side * edge
			_points.append(Vector3(p.x, 0.0, p.y))
			_uvs.append(Vector2(edge, (before + length * u) / _far))
		if i > 0:
			var k := _points.size() - 4
			_faces.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
		if width > 0.07 and length > 1.2 and i in [roundi(steps * 0.4), roundi(steps * 0.7)] and randf() < 0.75:
			_crack(at, heading - bend * randf_range(0.6, 1.0), length * randf_range(0.22, 0.36), width * 0.45, before + length * u)
		at += Vector2(sin(turn), cos(turn)) * length / steps
		bend = -bend


## La maglia, ogni punto alla quota del terreno che ha sotto (al chiuso: piatta).
func _lay(parent: Node, at: Vector3) -> GroundCrack:
	parent.add_child(self)
	global_position = at
	var map := get_tree().get_first_node_in_group(&"game_map")
	var terrain: Terrain3D = map.terrain if map else null
	for i in _points.size():
		_points[i].y = LIFT
		if terrain:
			var ground := Ground.height(terrain.data, at + _points[i])
			if not is_nan(ground):
				_points[i].y += ground - at.y
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_INDEX] = _faces
	var laid := ArrayMesh.new()
	laid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	laid.surface_set_material(0, _look)
	mesh = laid
	_open = _open.filter(func(old: Variant) -> bool: return is_instance_valid(old))
	if _open.size() >= MOST:
		_open.pop_front().queue_free()
	_open.append(self)
	return self


func _process(delta: float) -> void:
	_age += delta
	_look.set_shader_parameter(&"age", _age)
	if _age >= LASTS:
		queue_free()
