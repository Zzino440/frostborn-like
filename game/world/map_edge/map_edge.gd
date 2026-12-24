class_name MapEdge
extends Node3D
## Bordo quadrato di una mappa, centrato sull'origine: nebbia che si infittisce verso l'esterno e un muro invisibile in fondo.
## Camminandoci dentro verso fuori la foschia si chiude sullo schermo (`veil`) e si esce; voltandosi si riapre
## (docs/world.md → «Uscita dalla nebbia»). Tutto si costruisce all'avvio dai valori qui sotto (distanze dal centro, in metri).

signal exit_reached(body: Node3D)

const LEAVE_TIME := 0.7            ## s andando in fuori (o fermi dove è fitta) prima di uscire
const BACK_TIME := 0.35            ## s perché la foschia si riapra
const OUTWARD := 0.35              ## quota della corsa verso fuori sotto la quale si sta andando lungo il bordo

@export var fog_start := 44.0
@export var fog_full := 54.0
@export var exit_at := 45.0          ## oltre questa distanza andando in fuori si esce: un metro dentro la nebbia
@export var reach := 90.0            ## fin dove arrivano gli strati di nebbia
@export var layer_heights: Array[float] = [0.4, 4.8]   ## 2 strati: da 5 a 2 quasi uguale a vista, −1,8 ms sul telefono al bordo (docs/optimization.md)
@export var fog_color := Color(0.8, 0.83, 0.86)   ## di ogni terra il suo: la luce resta quella unica
@export var shader: Shader = preload("res://game/world/map_edge/fog_edge.gdshader")

var veil: FogVeil
var may_leave := func() -> bool: return true   ## chi carica la mappa può trattenere il PG (un assalto: prima si chiede)
var _gone := 0.0                    ## 0 = è qui, 1 = la foschia si è chiusa, si esce
var _held := false                  ## stava uscendo e lo si è trattenuto: appena può, esce anche da fermo
var _from := Vector2.UP             ## da che lato dello schermo arriva la foschia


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
	_add_ring(StaticBody3D.new(), fog_full, 2.0)
	veil = FogVeil.new(fog_color, noise)
	add_child(veil)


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


## Il PG sta uscendo: oltre `exit_at`, va in fuori o sta fermo dove la nebbia è fitta. Correre lungo il bordo, un gesto (un
## cadavere da aprire, un colpo), un pulsante tenuto o un pannello davanti no.
func _is_leaving(player: CharacterBody3D) -> bool:
	var p := player.global_position
	var far := maxf(absf(p.x), absf(p.z))
	if far < exit_at:
		_held = false
		return false
	if not player.is_free() or player.attacking or player.gathering or get_viewport().disable_3d:
		return false
	var run := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if run.length() > 0.3 and run.normalized().dot(_outward(p)) < OUTWARD:
		_held = false
		return false
	if run.length() <= 0.3 and not _held and far < (exit_at + fog_full) * 0.5:
		return false
	if not may_leave.call():
		_held = true
		return false
	return true


static func _outward(p: Vector3) -> Vector3:
	return Vector3(signf(p.x), 0.0, 0.0) if absf(p.x) > absf(p.z) else Vector3(0.0, 0.0, signf(p.z))


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	var leaving := player != null and _is_leaving(player)
	if not leaving and _gone <= 0.0:
		return
	if _gone <= 0.0 and get_parent().has_node(^"AmbientSound"):
		(get_parent().get_node(^"AmbientSound") as AmbiencePlayer).blow()
	_gone = move_toward(_gone, 1.0 if leaving else 0.0, delta / (LEAVE_TIME if leaving else BACK_TIME))
	if leaving:
		var camera := get_viewport().get_camera_3d()
		_from = (camera.unproject_position(player.global_position + _outward(player.global_position))
				- camera.unproject_position(player.global_position)).normalized()
	veil.close(_gone, _from)
	if _gone >= 1.0:
		_gone = 0.0
		exit_reached.emit(player)
