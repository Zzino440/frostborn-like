@tool
class_name HunchModifier
extends SkeletonModifier3D
## Postura ingobbita sopra qualsiasi clip (i signori): dopo l'animazione piega in avanti le ossa elencate, attorno
## all'asse destra-sinistra dello scheletro. Per chi è solo e a due passi dalla camera: ai draugr, che sono tanti, la gobba
## è cotta nelle clip (tools/godot/bake_enemy_clips.gd). Gradi positivi = verso avanti per le ossa che salgono (schiena, collo);
## per quelle che scendono (braccia) avanti è negativo. Ossa del profilo umanoide di Godot (`Spine`, `Chest`…).

@export var bend_deg: Dictionary[StringName, float] = {
	&"Spine": 14.0,
	&"Chest": 12.0,
	&"UpperChest": 10.0,
	&"Neck": 14.0,
	&"Head": -28.0,
	&"LeftShoulder": 6.0,
	&"RightShoulder": 6.0,
	&"LeftUpperArm": -12.0,
	&"RightUpperArm": -12.0,
}

var _bones: Array[int] = []
var _angles: Array[float] = []


func _ready() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var order: Array = []
	for bone_name in bend_deg:
		var i := skeleton.find_bone(bone_name)
		if i >= 0:
			order.append([i, deg_to_rad(bend_deg[bone_name])])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])   # i genitori prima dei figli
	for o in order:
		_bones.append(o[0])
		_angles.append(o[1])


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for k in _bones.size():
		var bone := _bones[k]
		var axis := (skeleton.get_bone_global_pose(bone).basis.inverse() * Vector3.RIGHT).normalized()
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * Quaternion(axis, _angles[k]))   # `influence` lo applica già SkeletonModifier3D
