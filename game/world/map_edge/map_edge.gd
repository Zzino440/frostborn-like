class_name MapEdge
extends Node3D
## Bordo quadrato di una mappa, centrato sull'origine: nebbia che si infittisce verso l'esterno,
## un'area che segnala l'uscita e un muro invisibile oltre, finché non c'è la mappa del mondo.
## Tutto si costruisce all'avvio dai valori qui sotto (distanze dal centro, in metri).

signal exit_reached(body: Node3D)

@export var fog_start := 44.0
@export var fog_full := 54.0
@export var exit_at := 50.0          ## oltre questa distanza, fermandosi, si esce dalla mappa
@export var stop_time := 0.5         ## quanto stare fermi nella fascia d'uscita prima di uscire (passarci correndo non basta)
@export var reach := 90.0            ## fin dove arrivano gli strati di nebbia
@export var layer_heights: Array[float] = [0.4, 4.8]   ## 2 strati: da 5 a 2 quasi uguale a vista, −1,8 ms sul telefono al bordo (docs/optimization.md)
@export var fog_color := Color(0.8, 0.83, 0.86)   ## di ogni terra il suo: la luce resta quella unica
@export var shader: Shader = preload("res://game/world/map_edge/fog_edge.gdshader")


func _ready() -> void:
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.02
	for h in layer_heights:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("inner", fog_start)
		mat.set_shader_parameter("outer", fog_full)
		mat.set_shader_parameter("noise", noise)
		mat.set_shader_parameter("fog_color", fog_color)
		mat.set_shader_parameter("layer_alpha", 0.65)
		mat.set_shader_parameter("drift", 0.014 * (1.0 + h * 0.2))
		_add_strips(h, mat)
	var area: Area3D = _add_ring(Area3D.new(), exit_at, 6.0)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	_add_ring(StaticBody3D.new(), fog_full, 2.0)


## Quattro strisce piane che coprono la fascia [fog_start, reach] senza sovrapporsi agli angoli.
func _add_strips(height: float, mat: Material) -> void:
	var depth := reach - fog_start
	for s in [-1.0, 1.0]:
		_add_plane(Vector2(2.0 * reach, depth), Vector3(0, height, s * (fog_start + depth * 0.5)), mat)
		_add_plane(Vector2(depth, 2.0 * fog_start), Vector3(s * (fog_start + depth * 0.5), height, 0), mat)


func _add_plane(size: Vector2, pos: Vector3, mat: Material) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	add_child(mi)


## Quattro box spessi `thickness` appena oltre `distance`, alti 20 m.
func _add_ring(body: CollisionObject3D, distance: float, thickness: float) -> CollisionObject3D:
	var long := 2.0 * (distance + thickness)
	for s in [-1.0, 1.0]:
		for along_x in [true, false]:
			var box := BoxShape3D.new()
			box.size = Vector3(long, 20.0, thickness) if along_x else Vector3(thickness, 20.0, long)
			var cs := CollisionShape3D.new()
			cs.shape = box
			var off: float = s * (distance + thickness * 0.5)
			cs.position = Vector3(0, 5.0, off) if along_x else Vector3(off, 5.0, 0)
			body.add_child(cs)
	add_child(body)
	return body


var _inside: CharacterBody3D   ## il PG, quando sta nella fascia d'uscita
var _still := 0.0              ## da quanto ci sta fermo


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"player"):   # un lupo che lo insegue fin qui prenderebbe il suo posto
		_inside = body
		_still = 0.0


func _on_body_exited(body: Node3D) -> void:
	if body == _inside:
		_inside = null


## Si esce solo fermandosi nella fascia d'uscita (anche contro il muro in fondo), non passandoci.
func _physics_process(delta: float) -> void:
	if not is_instance_valid(_inside):
		return
	if Vector2(_inside.velocity.x, _inside.velocity.z).length() > 0.3:
		_still = 0.0
		return
	_still += delta
	if _still >= stop_time:
		_still = 0.0
		exit_reached.emit(_inside)
