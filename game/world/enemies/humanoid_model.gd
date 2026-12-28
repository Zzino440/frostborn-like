class_name HumanoidModel
extends CharacterModel
## Il corpo del PG come `Model` di un nemico umano o non morto: vestiti, arma e seconda mano, più l'AnimationPlayer che
## Enemy si aspetta al posto dell'AnimationTree. Pesa quanto il PG vestito: al massimo 4 per zona (docs/optimization.md).

@export var wear: Array[ItemData] = []
@export var weapon: ItemData                 ## modello in mano e gesto del colpo (`enemy/attack`)
@export var attack_action: ActionData        ## un altro gesto al posto di quello dell'arma
@export var off_hand: PackedScene            ## arco o scudo nella mano sinistra
@export var off_hand_at := Transform3D.IDENTITY   ## come sta nella mano (spazio dell'osso LeftHand: +Y dita)
@export var arms_pose: Animation             ## posa delle braccia finché non colpisce (scudo davanti e spada di fianco; l'arco nel pugno)
@export var mirrors_player := false          ## in mano ha l'arma del PG (il Senza Nome); `weapon` = se il PG è a mani vuote
@export var wear_tint := Color.WHITE         ## moltiplica la texture dei vestiti
@export var eye_glow := Color(0, 0, 0, 0)    ## alfa > 0 = occhi accesi (non morti)

const HELD_CLIPS := [&"idle", &"walk", &"run"]   ## qui le mani seguono le pose, non la clip
const LEAP := preload("res://data/actions/action_move_leap.tres")
const LEAPS_AT := 0.07                       ## secondo in cui il Balzo stacca da terra: prima è accucciato, l'arma alta
const ROLL := preload("res://data/actions/action_dodge.tres")
const SHOUT := preload("res://data/actions/action_galdr_cast_3.tres")   ## la terza parola: la più forte

var _in_front := false                       ## la sua arma si porta davanti al corpo con tutte e due le mani (CharacterModel._stand)
var _carrying := true                        ## sta suonando una di HELD_CLIPS
var _fitted: Dictionary[Animation, Animation] = {}   ## `fit_clip`: clip → la sua per questo corpo


func _ready() -> void:
	super()                                  # corpo, capelli, mani, AnimationTree
	set_process(false)                       # niente variazioni del fermo
	for item in wear:
		set_wear(item.slot, item)
		if wear_tint != Color.WHITE:
			_tint(_wear.get(item.slot, []), wear_tint, "wear")
	var player_body := get_tree().get_first_node_in_group(&"player") if mirrors_player else null
	if player_body and player_body.held and player_body.held.action and not player_body.held.from_afar():
		weapon = player_body.held
	equip(weapon)                            # serve _tree: prima di spegnerlo
	_in_front = _heavy != null
	if off_hand:
		var second := off_hand.instantiate() as Node3D
		hand_l.add_child(second)
		second.transform = off_hand_at
	if eye_glow.a > 0.0:
		_light_eyes()
	_tree.active = false
	var player := AnimationPlayer.new()
	add_child(player)
	player.root_node = player.get_path_to(model)   # le tracce sono `%GeneralSkeleton:Osso`, unico dentro `model`
	var library := AnimationLibrary.new()
	for id: StringName in [&"idle", &"walk", &"run", &"hit", &"death"]:
		var held := id in HELD_CLIPS
		library.add_animation(id, _held_clip(body.get("weapon_" + id if held and _in_front else id), held, id != &"death"))
	player.add_animation_library(&"", library)
	if _in_front:
		player.current_animation_changed.connect(_on_clip)
	var action := _blow()
	if action:
		var attack := AnimationLibrary.new()
		attack.add_animation(&"attack", fit_clip(action.clip))
		player.add_animation_library(&"enemy", attack)


## L'albero dei gesti qui è spento: il colpo è la clip `enemy/attack`. Niente copie delle clip della catena.
func set_action(_gesture: ActionData) -> void:
	pass


func _blow() -> ActionData:
	return attack_action if attack_action else (weapon.action if weapon else null)


## Secondi di `enemy/attack` all'impatto: li sa l'arma che ha in mano.
func impact_time() -> float:
	return _blow().impact_time


## I gesti di una mossa (EnemyMoveData.blow) con l'arma che ha in mano, da fare a turno: [clip, secondo dell'impatto, quanti secondi
## prima di quello la clip va com'è] (un salto non si può rallentare in aria).
func blows(which: EnemyMoveData.Blow) -> Array[Array]:
	var links := _blow().links()
	var steps: Array[ActionData] = []
	match which:
		EnemyMoveData.Blow.FIRST, EnemyMoveData.Blow.SECOND, EnemyMoveData.Blow.THIRD:
			steps = [links[mini(which - EnemyMoveData.Blow.FIRST, links.size() - 1)]]
		EnemyMoveData.Blow.CHAIN:
			steps = links
		EnemyMoveData.Blow.LEAP:
			steps = [LEAP]
		EnemyMoveData.Blow.ROLL:
			steps = [ROLL]
		EnemyMoveData.Blow.SHOUT:
			steps = [SHOUT]
	var out: Array[Array] = []
	for step in steps:
		out.append([step.two_handed if _in_front and step.two_handed else step.clip, step.impact_time,
				step.impact_time - LEAPS_AT if step == LEAP else Enemy.SNAP])
	return out


## Un gesto (EnemyMoveData.clip) per questo corpo: misure della mano e dita chiuse sull'arma. Lo stesso per più mosse è uno solo.
func fit_clip(clip: Animation) -> Animation:
	if not _fitted.has(clip):
		_fitted[clip] = _held_clip(clip, false)
	return _fitted[clip]


## Con l'arma portata davanti, entrando in un gesto o uscendone busto e braccia li raccorda HaftBlend, come nel PG.
func _on_clip(clip: StringName) -> void:
	var carrying := clip in HELD_CLIPS
	if _heavy and not (carrying and _carrying):
		_haft.catch_pose(HAFT_IN.y)
	_carrying = carrying


## Copia della clip (Enemy ne cambia il loop) con sopra le pose delle mani: dita destre chiuse sull'arma, nelle clip di fermo e
## passo l'attrezzo a due mani in spalla, e le braccia nella loro posa finché regge quello che porta (`ready`).
func _held_clip(source: Animation, moving: bool, ready := false) -> Animation:
	var clip := for_body(source).duplicate() as Animation
	if weapon:
		_lay_pose(clip, body.grip_hands, "Right")
		if _in_front:
			_rest_weapon(clip)
		elif moving and body.carry_two_handed and _held.has_node(^"Grip2"):
			_lay_pose(clip, body.carry_two_handed, "Right")
	if ready and arms_pose:
		_lay_pose(clip, arms_pose, "Left")
		_lay_pose(clip, arms_pose, "Right")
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
		clip.rotation_track_insert_key(track, 0.0, (pose.track_get_key_value(t, 0) as Quaternion).normalized())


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
