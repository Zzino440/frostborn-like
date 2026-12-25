class_name MapEdge
extends Node3D
## Bordo quadrato di una mappa, centrato sull'origine: un banco di nebbia bassa che si infittisce verso l'esterno e un muro
## invisibile in fondo. Il banco è una pelle sola sopra il terreno (fog_bank.gdshaderinc): un margine trasparente che si sfilaccia
## verso la mappa e, oltre, nebbia piena e opaca disegnata per prima, che risparmia il terreno sotto (docs/optimization.md).
## Camminandoci dentro verso fuori la foschia si chiude sullo schermo (`veil`) e si esce; voltandosi si riapre
## (docs/world.md → «Uscita dalla nebbia»). Tutto si costruisce all'avvio dai valori qui sotto (distanze dal centro, in metri).

signal exit_reached(body: Node3D)

const LEAVE_TIME := 0.7            ## s andando in fuori (o fermi dove è fitta) prima di uscire
const BACK_TIME := 0.35            ## s perché la foschia si riapra
const OUTWARD := 0.35              ## quota della corsa verso fuori sotto la quale si sta andando lungo il bordo
const SMOKE := preload("res://assets/environment/air/air_fog_bank_v01.png")
const EDGE := preload("res://game/world/map_edge/fog_edge.gdshader")
const DEEP := preload("res://game/world/map_edge/fog_deep.gdshader")
const TONGUES := 2.0               ## m prima di `fog_start` a cui arrivano le lingue più lunghe
const ACROSS := 64                 ## quadretti per lato lungo il bordo
const FURTHER: Array[float] = [1.5, 3.5, 6.0, 10.0, 17.0]   ## righe della nebbia piena, m oltre il margine: poi `reach`

@export var fog_start := 44.0
@export var fog_full := 54.0
@export var exit_at := 45.0          ## oltre questa distanza andando in fuori si esce: un metro dentro la nebbia
@export var reach := 90.0            ## fin dove arriva la nebbia
@export var fog_color := Color(0.8, 0.83, 0.86)   ## di ogni terra il suo: la luce resta quella unica

var veil: FogVeil
var may_leave := func() -> bool: return true   ## chi carica la mappa può trattenere il PG (un assalto: prima si chiede)
var _gone := 0.0                    ## 0 = è qui, 1 = la foschia si è chiusa, si esce
var _held := false                  ## stava uscendo e lo si è trattenuto: appena può, esce anche da fermo
var _from := Vector2.UP             ## da che lato dello schermo arriva la foschia


func _ready() -> void:
	_add_ring(StaticBody3D.new(), fog_full, 2.0)
	veil = FogVeil.new(fog_color, SMOKE)
	add_child(veil)


## Stende il banco sul terreno. Lo chiama la mappa, quando il terreno c'è.
func lay(data: Terrain3DData) -> void:
	var edge: Array[float] = []
	var far := fog_start - TONGUES
	while far < fog_full:
		edge.append(far)
		far += 1.0
	edge.append(fog_full)
	var deep: Array[float] = [fog_full]
	for more in FURTHER:
		deep.append(fog_full + more)
	deep.append(reach)
	for rows: Array[float] in [edge, deep]:
		var mat := ShaderMaterial.new()
		mat.shader = EDGE if rows == edge else DEEP
		mat.render_priority = -1        # prima del terreno (piena) e delle altre cose trasparenti (margine)
		mat.set_shader_parameter(&"fog_color", fog_color)
		mat.set_shader_parameter(&"inner", fog_start)
		mat.set_shader_parameter(&"outer", fog_full)
		mat.set_shader_parameter(&"smoke", SMOKE)
		for side in 4:
			var bank := MeshInstance3D.new()
			bank.mesh = _side(Basis(Vector3.UP, side * PI * 0.5), rows, data)
			bank.material_override = mat
			bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bank.extra_cull_margin = 3.0   # le gobbe le alza lo shader
			add_child(bank)


## Un lato del banco: una striscia a trapezio, una riga di punti per ogni distanza dal centro, alla quota del terreno.
func _side(turn: Basis, rows: Array[float], data: Terrain3DData) -> ArrayMesh:
	var points := PackedVector3Array()
	var faces := PackedInt32Array()
	for row in rows.size():
		for i in ACROSS + 1:
			var p := turn * Vector3((2.0 * i / ACROSS - 1.0) * rows[row], 0.0, -rows[row])
			p.y = Ground.height(data, p)
			if is_nan(p.y):                # oltre il terreno: come il punto prima
				p.y = points[-ACROSS - 1].y if row > 0 else 0.0
			points.append(p)
			if row > 0 and i > 0:
				var at := points.size() - 1
				faces.append_array([at, at - ACROSS - 1, at - 1, at - 1, at - ACROSS - 1, at - ACROSS - 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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
