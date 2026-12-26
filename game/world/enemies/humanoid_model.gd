class_name HumanoidModel
extends CharacterModel
## Il corpo del PG come `Model` di un nemico umano o non morto: vestiti, arma e seconda mano, più l'AnimationPlayer che
## Enemy si aspetta al posto dell'AnimationTree. Pesa quanto il PG vestito: al massimo 4 per zona (docs/optimization.md).

@export var wear: Array[ItemData] = []
@export var weapon: ItemData                 ## modello in mano e gesto del colpo (`enemy/attack`)
@export var attack_action: ActionData        ## un altro gesto al posto di quello dell'arma
@export var off_hand: PackedScene            ## arco o scudo nella mano sinistra
@export var off_hand_at := Transform3D.IDENTITY   ## come sta nella mano (spazio dell'osso LeftHand: +Y dita)
@export var left_arm_pose: Animation         ## posa del braccio sinistro da fermo e in movimento (scudo tenuto davanti)
@export var mirrors_player := false          ## in mano ha l'arma del PG (il Senza Nome); `weapon` = se il PG è a mani vuote
@export var wear_tint := Color.WHITE         ## moltiplica la texture dei vestiti
@export var eye_glow := Color(0, 0, 0, 0)    ## alfa > 0 = occhi accesi (non morti)

const HELD_CLIPS := [&"idle", &"walk", &"run"]   ## qui le mani seguono le pose, non la clip

var _second: Node3D                          ## quello che ha nella sinistra
var _in_front := false                       ## la sua arma si porta davanti al corpo con tutte e due le mani (_carry_in_front)
var _carrying := true                        ## sta suonando una di HELD_CLIPS


func _ready() -> void:
	super()                                  # corpo, capelli, mani, AnimationTree
	set_process(false)                       # niente variazioni del fermo
	for item in wear:
		set_wear(item.slot, item)
		if wear_tint != Color.WHITE:
			_tint(_wear.get(item.slot, []), wear_tint, "wear")
	var player_body := get_tree().get_first_node_in_group(&"player") if mirrors_player else null
	if player_body and player_body.held and player_body.held.action and not player_body.held.bow:
		weapon = player_body.held
	equip(weapon)                            # serve _tree: prima di spegnerlo
	_in_front = _heavy != null
	if off_hand:
		_second = off_hand.instantiate() as Node3D
		hand_l.add_child(_second)
		_second.transform = off_hand_at
	if eye_glow.a > 0.0:
		_light_eyes()
	_tree.active = false
	var player := AnimationPlayer.new()
	add_child(player)
	player.root_node = player.get_path_to(model)   # le tracce sono `%GeneralSkeleton:Osso`, unico dentro `model`
	var library := AnimationLibrary.new()
	for id: StringName in [&"idle", &"walk", &"run", &"hit", &"death"]:
		var held := id in HELD_CLIPS
		library.add_animation(id, _held_clip(body.get("weapon_" + id if held and _in_front else id), held))
	player.add_animation_library(&"", library)
	if _in_front:
		player.current_animation_changed.connect(_on_clip)
	var action := _blow()
	if action:
		var attack := AnimationLibrary.new()
		attack.add_animation(&"attack", fit_clip(action.clip))
		player.add_animation_library(&"enemy", attack)


## Perde quello che ha nella sinistra (lo scudo): chi chiama lo fa cadere. Null se non aveva niente.
func drop_off_hand() -> Node3D:
	var lost := _second
	_second = null
	return lost


## L'albero dei gesti qui è spento: il colpo è la clip `enemy/attack`. Niente copie delle clip della catena.
func set_action(_gesture: ActionData) -> void:
	pass


func _blow() -> ActionData:
	return attack_action if attack_action else (weapon.action if weapon else null)


## Secondi di `enemy/attack` all'impatto: li sa l'arma che ha in mano.
func impact_time() -> float:
	return _blow().impact_time


## Un gesto (EnemyMoveData.clip) per questo corpo: misure della mano e dita chiuse sull'arma.
func fit_clip(clip: Animation) -> Animation:
	return _held_clip(clip, false)


## Con l'arma portata davanti, entrando in un gesto o uscendone busto e braccia li raccorda HaftBlend, come nel PG.
func _on_clip(clip: StringName) -> void:
	var carrying := clip in HELD_CLIPS
	if _heavy and not (carrying and _carrying):
		_haft.catch_pose(HAFT_IN.y)
	_carrying = carrying


## Copia della clip (Enemy ne cambia il loop) con sopra le pose delle mani: dita destre chiuse sull'arma, e nelle clip di
## fermo e passo attrezzo a due mani in spalla e braccio sinistro nella sua posa.
func _held_clip(source: Animation, moving: bool) -> Animation:
	var clip := for_body(source).duplicate() as Animation
	if weapon:
		_lay_pose(clip, body.grip_hands, "Right")
		if _in_front:
			_rest_weapon(clip)
		elif moving and body.carry_two_handed and _held.has_node(^"Grip2"):
			_lay_pose(clip, body.carry_two_handed, "Right")
	if moving and left_arm_pose:
		_lay_pose(clip, left_arm_pose, "Left")
	return clip


## Mette nella clip le rotazioni ferme della posa, solo per le ossa di braccio e mano di quel lato.
static func _lay_pose(clip: Animation, pose: Animation, side: String) -> void:
	for t in pose.get_track_count():
		var bone := str(pose.track_get_path(t)).get_slice(":", 1)
		if not bone.begins_with(side) or "Leg" in bone or "Foot" in bone or "Toe" in bone \
				or pose.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var path := pose.track_get_path(t)
		var old := clip.find_track(path, Animation.TYPE_ROTATION_3D)
		if old >= 0:
			clip.remove_track(old)
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, path)
		clip.rotation_track_insert_key(track, 0.0, pose.track_get_key_value(t, 0))


## I gesti non muovono l'osso dell'arma: qui lo si mette a riposo, con la destra su `Grip`. L'AnimationPlayer lo lascerebbe dove
## l'ha messo il fermo, più su lungo il manico.
func _rest_weapon(clip: Animation) -> void:
	var path := NodePath("%GeneralSkeleton:" + body.hand_bone)
	if clip.find_track(path, Animation.TYPE_POSITION_3D) >= 0:
		return
	var rest := skeleton.get_bone_rest(skeleton.find_bone(body.hand_bone))
	var place := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(place, path)
	clip.position_track_insert_key(place, 0.0, rest.origin / skeleton.motion_scale)
	var turn := clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(turn, path)
	clip.rotation_track_insert_key(turn, 0.0, rest.basis.get_rotation_quaternion())


func _light_eyes() -> void:
	var head := model.find_child("body_head", true, false) as MeshInstance3D
	for s in head.get_surface_override_material_count():
		var eyes := head.get_active_material(s).duplicate() as BaseMaterial3D
		if eyes.resource_name.begins_with("char_eyes"):
			eyes.albedo_color = Color.BLACK
			eyes.emission_enabled = true
			eyes.emission = eye_glow
			eyes.emission_energy_multiplier = 1.6
			head.set_surface_override_material(s, eyes)


## Niente sagoma dietro gli ostacoli per i nemici (e niente copie dei materiali tenute vive per ognuno).
func _add_xray(_root: Node) -> void:
	pass
