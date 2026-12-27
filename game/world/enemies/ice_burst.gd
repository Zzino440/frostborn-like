class_name IceBurst
extends MultiMeshInstance3D
## Punte di ghiaccio che escono da terra dove arriva un colpo di gelo (burst_fx_ice.tscn, EnemyMoves.impact): attorno al punto, o
## in fila lungo la striscia. Escono di scatto, dal centro verso il bordo, e rientrano; se il gelo resta a terra restano anche
## loro. Tutte in un disegno solo, senza ombre; le muove lo shader. Finite, si tolgono da sé.

const APART := 1.05                    ## metri fra un gruppetto e l'altro: una punta alta e due piccole al piede
const HOLD := 0.5
const SINK := 0.45                     ## come lo shader: 0,3 s, più il ritardo di ognuna

## Lo stesso gesto fatto di roccia (burst_fx_rocks.tscn): spuntoni tozzi e scuri, e la crepa che li tira su.
@export var rock := false

static var _spike: ArrayMesh

var _look := ShaderMaterial.new()
var _age := 0.0
var _out := INF                        ## quando cominciano a rientrare


func _ready() -> void:
	if rock:
		_look.set_shader_parameter(&"deep", Vector3(0.03, 0.026, 0.022))
		_look.set_shader_parameter(&"body", Vector3(0.085, 0.074, 0.062))
		_look.set_shader_parameter(&"tip", Vector3(0.15, 0.135, 0.115))
		_look.set_shader_parameter(&"cold", 0.0)
	for c in get_children():
		if c is CPUParticles3D:
			c.emitting = true


## Da qui verso `dir` per `reach` metri: in fila larga `width` metri, o `arc` gradi attorno se `width` è 0. In fondo arrivano in
## `seconds`. Con `until` restano fuori finché quel nodo sta nella scena.
func spread(dir: Vector3, reach: float, arc: float, width: float, seconds := 0.16, until: Node = null) -> void:
	if until:
		until.tree_exiting.connect(_sink)
	else:
		_out = seconds + HOLD
		_look.set_shader_parameter(&"out_at", _out)
	var map := get_tree().get_first_node_in_group(&"game_map")
	var terrain: Terrain3D = map.terrain if map else null
	var spots: Array[Transform3D] = []
	var starts: Array[float] = []
	var rows := maxi(roundi(reach / (APART if width == 0.0 else APART * 0.62)), 1)
	for row in rows:
		var share := (row + 0.7) / rows
		var far := minf(reach * share, reach - 0.2)
		var here := 1 if width > 0.0 else maxi(roundi(deg_to_rad(arc) * far / (APART * 1.2)), 1)
		var turn := randf() * TAU if arc >= 360.0 else 0.0
		for i in here:
			var out := dir
			var spot := dir * (far + randf_range(-0.25, 0.25))
			if width > 0.0:
				var side := dir.cross(Vector3.UP) * (1.0 if row % 2 else -1.0)
				spot += side * width * randf_range(0.05, 0.38)
				out = (dir + side * randf_range(0.2, 0.9)).normalized()
			else:
				out = dir.rotated(Vector3.UP, turn + deg_to_rad(arc) * ((i + 0.5 + randf_range(-0.35, 0.35)) / here - 0.5))
				spot = out * (far + randf_range(-0.3, 0.2))
			for k in 3:                    # la prima alta, le altre al piede, storte per conto loro
				var lean := out if k == 0 else out.rotated(Vector3.UP, randf_range(0.7, 1.9) * (1.0 if k == 1 else -1.0))
				var at := spot if k == 0 else spot + lean * randf_range(0.13, 0.24)
				if terrain:
					at.y = Ground.height(terrain.data, global_position + at) - global_position.y
				var tall := randf_range(0.6, 1.0) + 0.3 * share if k == 0 else randf_range(0.25, 0.5)
				var thick := tall * randf_range(0.13, 0.17) if k == 0 else tall * randf_range(0.18, 0.24)
				if rock:
					tall *= 0.72
					thick *= 1.75
				var stand := Basis(Vector3.UP.cross(lean).normalized(), randf_range(0.2, 0.6) + 0.25 * mini(k, 1)) * Basis(Vector3.UP, randf() * TAU)
				spots.append(Transform3D(stand.scaled_local(Vector3(thick, tall, thick)), at))
				starts.append(seconds * share + 0.03 * k)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _shape()
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
		many.set_instance_custom_data(i, Color(starts[i], randf_range(0.0, SINK - 0.3), randf_range(0.75, 1.2)))
	multimesh = many
	_look.shader = preload("res://game/world/enemies/ice_burst.gdshader")
	material_override = _look


func _sink() -> void:
	_out = _age
	_look.set_shader_parameter(&"out_at", _out)


func _process(delta: float) -> void:
	_age += delta
	_look.set_shader_parameter(&"age", _age)
	if _age > _out + SINK:
		queue_free()


## Un cristallo a cinque facce alto un metro (più un quarto sotto terra) e largo uno, che si stringe fino alla punta storta: 15
## triangoli, facce piatte.
static func _shape() -> ArrayMesh:
	if _spike:
		return _spike
	const LOW: Array[float] = [1.0, 0.82, 1.08, 0.9, 1.0]
	const MID: Array[float] = [0.74, 0.92, 0.7, 0.86, 0.66]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var tip := Vector3(0.3, 1.0, 0.15)
	for i in 5:
		var j := (i + 1) % 5
		var a := Vector3(cos(TAU * i / 5.0), 0.0, sin(TAU * i / 5.0))
		var b := Vector3(cos(TAU * j / 5.0), 0.0, sin(TAU * j / 5.0))
		var low_a := a * LOW[i] + Vector3.DOWN * 0.25
		var low_b := b * LOW[j] + Vector3.DOWN * 0.25
		var mid_a := a * MID[i] + Vector3(0.05, 0.28 + 0.24 * (i % 3) / 2.0, 0.03)
		var mid_b := b * MID[j] + Vector3(0.05, 0.28 + 0.24 * (j % 3) / 2.0, 0.03)
		for p: Vector3 in [low_a, low_b, mid_a, low_b, mid_b, mid_a, mid_a, mid_b, tip]:
			tool.add_vertex(p)
	tool.generate_normals()
	_spike = tool.commit()
	return _spike
