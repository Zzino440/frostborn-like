extends SceneTree
## Cuoce la posa con cui un corpo porta gli oggetti a due mani mentre si muove (BodyProfile.carry_two_handed): in spalla,
## mano destra sul manico, testa dell'attrezzo dietro la spalla. Mette l'attrezzo di riferimento nella posa qui sotto, porta
## il polso destro sul suo punto Grip con l'IK sopra l'animazione da fermo e salva le rotazioni di spalla, braccio e mano destri
## come animazione, accanto al profilo. In gioco si sovrappone alla locomozione solo su queste ossa (CharacterModel):
## il braccio sinistro continua a oscillare con la corsa.
## Scelta dall'utente tra quattro pose viste dalla camera di gioco (docs/character.md → "A due mani").
##
## Da rilanciare per ogni corpo nuovo, o se cambiano la taratura della presa o i valori qui sotto:
##   Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_carry_two_handed.gd -- <profilo.tres> [attrezzo.glb]

## Posa dell'attrezzo nello spazio del personaggio (+X destra, +Y su, -Z avanti), relativa al petto a riposo: punto Grip
## della mano destra, direzione del manico verso la testa (su e indietro, oltre la spalla) e lato che colpisce.
const CARRY_GRIP := Vector3(0.2, 1.3, -0.2)
const CARRY_HANDLE := Vector3(0.05, 0.7, 0.7)
const CARRY_STRIKE := Vector3.UP
const ELBOW_POLE := Vector3(0.5, 0.3, 0.3)     ## verso dove si piega il gomito: fuori, in basso, dietro
const DEFAULT_ITEM := "res://assets/items/tools/pickaxe/tool_pickaxe_base_model_v03.glb"
const BONES := ["RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]

var _model: CharacterModel
var _rotations := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Uso: ... --script tools/godot/bake_carry_two_handed.gd -- <profilo.tres> [attrezzo.glb]")
		quit(1)
		return
	var profile_path := args[0]
	var profile := load(profile_path) as BodyProfile
	var item: Node3D = load(args[1] if args.size() > 1 else DEFAULT_ITEM).instantiate()
	var grip := item.get_node("Grip") as Node3D

	var body := profile.duplicate() as BodyProfile
	body.carry_two_handed = null               # si cuoce sopra la sola animazione da fermo
	_model = CharacterModel.new()
	_model.appearance = CharacterAppearance.new()
	_model.appearance.body = body
	root.add_child(_model)
	await process_frame                        # _ready del personaggio parte col primo frame
	var skeleton := _model.skeleton

	# Attrezzo agganciato al petto (ModifierBoneTarget3D: aggiornato dentro i modificatori): la posa resta relativa al busto
	var chest := ModifierBoneTarget3D.new()
	chest.bone_name = "Chest"
	skeleton.add_child(chest)
	var carry := Node3D.new()
	chest.add_child(carry)
	var chest_rest := skeleton.get_bone_global_rest(skeleton.find_bone("Chest"))
	var handle := CARRY_HANDLE.normalized()
	var strike := (CARRY_STRIKE - handle * CARRY_STRIKE.dot(handle)).normalized()
	carry.transform = chest_rest.affine_inverse() * skeleton.global_transform.affine_inverse() * _model.global_transform \
		* Transform3D(strike, handle, strike.cross(handle), CARRY_GRIP)
	var target := Node3D.new()
	carry.add_child(target)
	# Dove va il polso perché Grip stia nel pugno. L'attrezzo è agganciato a hand_bone (sui corpi Human B-handProp.R,
	# figlio della mano): il punto di presa va portato dallo spazio di quell'osso a quello di RightHand.
	var hand := skeleton.find_bone("RightHand")
	var prop := skeleton.find_bone(body.hand_bone)
	var hand_to_prop := skeleton.get_bone_global_pose(hand).affine_inverse() * skeleton.get_bone_global_pose(prop)
	target.transform = (hand_to_prop * _model._socket(body.hand_socket(), grip)).affine_inverse()
	print("PRESA %s → RightHand: %s" % [body.hand_bone, hand_to_prop])
	var pole := Node3D.new()
	_model.add_child(pole)
	pole.position = ELBOW_POLE
	item.free()

	# Modificatori, dopo l'animazione e in quest'ordine: IK spalla-gomito-polso, poi la mano ruota come il bersaglio
	var ik := TwoBoneIK3D.new()
	skeleton.add_child(ik)
	ik.setting_count = 1
	ik.set_root_bone_name(0, "RightUpperArm")
	ik.set_middle_bone_name(0, "RightLowerArm")
	ik.set_end_bone_name(0, "RightHand")
	ik.set_target_node(0, ik.get_path_to(target))
	ik.set_pole_node(0, ik.get_path_to(pole))
	var turn := CopyTransformModifier3D.new()
	skeleton.add_child(turn)
	turn.setting_count = 1
	turn.set_apply_bone_name(0, "RightHand")
	turn.set_reference_type(0, BoneConstraint3D.REFERENCE_TYPE_NODE)
	turn.set_reference_node(0, turn.get_path_to(target))
	turn.set_copy_position(0, false)
	turn.set_copy_scale(0, false)
	turn.set_relative(0, false)

	turn.modification_processed.connect(_capture)
	for i in 10:
		await process_frame

	var anim := Animation.new()
	anim.length = 1.0
	anim.loop_mode = Animation.LOOP_LINEAR
	for bone: String in BONES:
		var track := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track, NodePath("%GeneralSkeleton:" + bone))
		anim.rotation_track_insert_key(track, 0.0, _rotations[bone])
	var anim_path := profile_path.get_basename().trim_suffix("_profile") + "_carry_two_handed.tres"
	ResourceSaver.save(anim, anim_path)
	profile.carry_two_handed = load(anim_path)
	ResourceSaver.save(profile, profile_path)
	print("POSA ", anim_path, " → ", profile_path)
	quit()


## Pose modificate dall'IK: si leggono solo qui dentro (fuori dal ciclo dei modificatori lo scheletro torna all'animazione).
func _capture() -> void:
	var skeleton := _model.skeleton
	for bone: String in BONES:
		_rotations[bone] = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
