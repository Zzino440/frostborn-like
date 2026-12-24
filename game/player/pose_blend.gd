class_name PoseBlend
extends SkeletonModifier3D
## Raccordo fra due gesti. Quando uno ne interrompe un altro (un urlo a metà colpo, un colpo sulla coda di un urlo) l'AnimationTree
## cambia clip e ossa in un fotogramma e il corpo scatterebbe: `catch_pose` si tiene la posa mostrata adesso e in `TIME` la
## lascia andare verso quella nuova. Spento non costa niente.

const TIME := 0.14

var _turns: Array[Quaternion] = []
var _places: Array[Vector3] = []
var _left := 0.0


func _ready() -> void:
	active = false


func catch_pose() -> void:
	var bones := get_skeleton()
	if not active:                     # se sta già raccordando, la posa mostrata è quella dell'ultimo giro
		_turns.resize(bones.get_bone_count())
		_places.resize(bones.get_bone_count())
		for i in bones.get_bone_count():
			_turns[i] = bones.get_bone_pose_rotation(i)
			_places[i] = bones.get_bone_pose_position(i)
	_left = TIME
	active = true


func _process_modification_with_delta(delta: float) -> void:
	# A ogni fotogramma si chiude una parte di quel che resta, svelta all'inizio e morbida alla fine: la posa di partenza è
	# sempre l'ultima mostrata.
	var rest := maxf(1.0 - delta / _left, 0.0)
	var share := 1.0 - rest * rest
	_left -= delta
	var bones := get_skeleton()
	for i in _turns.size():
		_turns[i] = _turns[i].slerp(bones.get_bone_pose_rotation(i), share)
		_places[i] = _places[i].lerp(bones.get_bone_pose_position(i), share)
		bones.set_bone_pose_rotation(i, _turns[i])
		bones.set_bone_pose_position(i, _places[i])


## Si spegne qui e non mentre lo scheletro si aggiorna: lì salterebbe un fotogramma.
func _process(_delta: float) -> void:
	if active and _left <= 0.0:
		active = false
