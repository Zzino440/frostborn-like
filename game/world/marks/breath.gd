class_name Breath
extends Node
## Il fiato che si vede nel freddo: con la neve a terra, e nei tumuli. È un nodo figlio di chi respira (PG, lupi, orsi, predoni):
## i morti che camminano non ce l'hanno. Le nuvolette sono di Flurry.

const FROM := 0.15                     ## neve mostrata da cui fa abbastanza freddo
const SEEN := 16.0                     ## metri dal PG oltre cui non serve
const LOOK := {color = Flurry.BREATH, speed = 0.2, lift = 0.2, size = 0.09, life = 1.3, fall = -0.3, drag = 1.2, spread = 0.03, bits = 0.0}

@export var bone := &"Head"
@export var mouth := Vector2(0.14, 0.05)          ## dalla testa alla bocca: metri avanti e in alto
@export var every := Vector2(3.4, 1.3)            ## secondi fra un respiro e l'altro: da fermo e di corsa
@export var puffs := 5

var _skeleton: Skeleton3D
var _head := -1
var _in := randf() * 3.0


func _process(delta: float) -> void:
	_in -= delta
	if _in > 0.0:
		return
	var body := get_parent() as CharacterBody3D
	_in = lerpf(every.x, every.y, clampf(body.velocity.length() / 3.5, 0.0, 1.0)) * randf_range(0.85, 1.15)
	if Flurry.here == null or not body.health.is_alive() or (GroundMarks.here and get_node(^"/root/Seasons").snow_shown < FROM):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null or player.global_position.distance_squared_to(body.global_position) > SEEN * SEEN:
		return
	if _skeleton == null:
		_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
		_head = _skeleton.find_bone(bone)
	var ahead := _skeleton.global_basis.z.normalized()   # i modelli guardano verso +Z
	var at := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head).origin + ahead * mouth.x + Vector3.UP * mouth.y
	Flurry.puff(at, puffs, LOOK.merged({ahead = ahead * 0.5 + body.velocity * 0.6}, true))
