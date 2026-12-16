class_name TargetRing
extends MeshInstance3D
## Anello a terra sotto il bersaglio agganciato: lo segue finché c'è, più tenue se il bersaglio è a terra (vita 0).
## Lo stesso anello segna anche il contenitore a portata (cadavere da saccheggiare): `follow_body`.

const SIZE := 1.3                      ## diametro in metri
const LIFT := 0.04                     ## sopra il terreno, contro lo z-fighting

var _target: Health
var _body: Node3D                      ## seguito senza vita (contenitore): sempre pieno
var _material := ShaderMaterial.new()


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(SIZE, SIZE)
	quad.orientation = PlaneMesh.FACE_Y
	_material.shader = preload("res://game/systems/combat/target_ring.gdshader")
	quad.material = _material
	mesh = quad
	hide()


func set_color(color: Color) -> void:
	_material.set_shader_parameter(&"color", color)


func follow(target: Health) -> void:
	_target = target
	follow_body(target.get_parent() as Node3D if target else null)


func follow_body(body: Node3D) -> void:
	_body = body
	visible = body != null
	_process(0.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(_body) or _body.is_queued_for_deletion():
		if visible:
			follow(null)
		return
	global_position = _body.global_position + Vector3.UP * LIFT
	_material.set_shader_parameter(&"fade", 0.4 if is_instance_valid(_target) and not _target.is_alive() else 1.0)
