class_name TargetRing
extends MeshInstance3D
## Anello a terra sotto il bersaglio agganciato: lo segue finché c'è, più tenue se il bersaglio è a terra (vita 0).
## Lo stesso anello segna anche il contenitore a portata (cadavere da saccheggiare) e il nodo da raccogliere: `follow_body`.
## Griglia 9×9 piegata sull'altezza del terreno (lo shader alza ogni vertice): dossi e pendenze non lo tagliano.
## Bersaglio staccato dal terreno (su un pavimento della base): anello piatto ai suoi piedi.

const SIZE := 1.3                      ## diametro in metri
const LIFT := 0.04                     ## sopra il terreno, contro lo z-fighting
const GRID := 9                        ## vertici per lato (heights[81] nello shader)
const OFF_GROUND := 0.3                ## piedi più alti del terreno di così: è su un pavimento, anello piatto
const MARGIN := 0.15                   ## tra il bordo della collisione e i trattini (`diameter_around`)

var dimmed := false                    ## più tenue anche senza vita (nodo da raccogliere senza l'attrezzo giusto)

var _target: Health
var _body: Node3D                      ## seguito senza vita (contenitore): sempre pieno
var _material := ShaderMaterial.new()
var _heights := PackedFloat32Array()


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	plane.subdivide_width = GRID - 2
	plane.subdivide_depth = GRID - 2
	_material.shader = preload("res://game/systems/combat/target_ring.gdshader")
	_material.set_shader_parameter(&"size", SIZE)
	plane.material = _material
	mesh = plane
	custom_aabb = AABB(Vector3(-SIZE, -2.0, -SIZE), Vector3(SIZE, 2.0, SIZE) * 2.0)   # i vertici si spostano nello shader
	_heights.resize(GRID * GRID)
	hide()


func set_color(color: Color) -> void:
	_material.set_shader_parameter(&"color", color)


func follow(target: Health) -> void:
	_target = target
	follow_body(target.get_parent() as Node3D if target else null)


## `diameter` > 0: l'anello prende quella misura (es. `diameter_around(body)`); 0 = tiene la sua scala.
func follow_body(body: Node3D, diameter := 0.0) -> void:
	_body = body
	if diameter > 0.0:
		scale = Vector3(diameter / SIZE, 1.0, diameter / SIZE)
	visible = body != null
	_process(0.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(_body) or _body.is_queued_for_deletion() or not _body.is_inside_tree():
		if visible:
			follow(null)
		return
	global_position = _body.global_position + Vector3.UP * LIFT
	_fit_terrain()
	_material.set_shader_parameter(&"fade", 0.4 if dimmed or (is_instance_valid(_target) and not _target.is_alive()) else 1.0)


## Diametro che gira attorno alle collisioni del corpo (sfere, cilindri, capsule, scatole), con MARGIN:
## piccolo sotto un ramo, largo attorno a un giacimento.
static func diameter_around(body: Node3D) -> float:
	var radius := 0.0
	for child in body.get_children():
		var collision := child as CollisionShape3D
		if not collision or not collision.shape:
			continue
		var shape := collision.shape
		var r := 0.5
		if shape is SphereShape3D or shape is CylinderShape3D or shape is CapsuleShape3D:
			r = shape.radius
		elif shape is BoxShape3D:
			r = Vector2(shape.size.x, shape.size.z).length() * 0.5
		radius = maxf(radius, r + Vector2(collision.position.x, collision.position.z).length())
	radius *= body.global_basis.get_scale().x
	return (radius + MARGIN) / 0.86 * 2.0     # il filo sta a 0,86 del raggio dell'anello (shader)


## Diametro che gira attorno a quello che si vede (le mesh del corpo), con MARGIN: per le cose piccole da cogliere a mano, che hanno
## la collisione molto più larga di loro perché il dito le trovi.
static func diameter_of_model(body: Node3D) -> float:
	var radius := 0.0
	var to_body := body.global_transform.affine_inverse()
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var box := (to_body * mesh.global_transform) * mesh.get_aabb()
		for side: float in [-box.position.x, -box.position.z, box.end.x, box.end.z]:
			radius = maxf(radius, side)
	if radius <= 0.0:
		return diameter_around(body)
	return (radius * body.global_basis.get_scale().x + MARGIN) / 0.86 * 2.0


func _fit_terrain() -> void:
	var map := get_tree().get_first_node_in_group(&"game_map")
	var data: Terrain3DData = map.terrain.data if map and map.terrain else null
	var ground := Ground.height(data, global_position) if data else NAN   # superficie vera: get_height sbaglia fino a 0,6 m (ground.gd)
	var flat := is_nan(ground) or global_position.y - LIFT - ground > OFF_GROUND
	for gz in GRID:
		for gx in GRID:
			var h := 0.0
			if not flat:
				var local := Vector3((gx / (GRID - 1.0) - 0.5) * SIZE, 0.0, (gz / (GRID - 1.0) - 0.5) * SIZE)
				var y := Ground.height(data, global_transform * local)
				h = 0.0 if is_nan(y) else y + LIFT - global_position.y
			_heights[gz * GRID + gx] = h
	_material.set_shader_parameter(&"heights", _heights)
