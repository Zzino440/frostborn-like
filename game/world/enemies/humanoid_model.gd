extends CharacterModel
## Player body as an enemy `Model`: wear + weapon + an AnimationPlayer (Enemy wants one) instead of the AnimationTree.
@export var wear: Array[ItemData] = []
@export var weapon: ItemData                 ## held model + attack clip (ActionData.clip) -> "enemy/attack"
@export var attack_action: ActionData        ## optional: another gesture than the weapon's
@export var wear_tint := Color.WHITE         ## multiplies the clothes' texture
@export var eye_glow := Color(0, 0, 0, 0)    ## alpha > 0 = glowing eyes (undead)

func _ready() -> void:
	super()                                  # body, hair, HandR/HandL, AnimationTree
	set_process(false)                       # no idle fidgets
	for item in wear:
		set_wear(item.slot, item)
		if wear_tint != Color.WHITE:
			_tint(_wear.get(item.slot, []), wear_tint, "wear")
	equip(weapon)                            # needs _tree: before switching it off
	var head := model.find_child("body_head", true, false) as MeshInstance3D
	for s in head.get_surface_override_material_count() if eye_glow.a > 0.0 else 0:
		var eyes := head.get_active_material(s).duplicate() as BaseMaterial3D
		if eyes.resource_name.begins_with("char_eyes"):
			eyes.albedo_color = Color.BLACK
			eyes.emission_enabled = true
			eyes.emission = eye_glow
			head.set_surface_override_material(s, eyes)
	_tree.active = false
	var player := AnimationPlayer.new()
	add_child(player)
	player.root_node = player.get_path_to(model)   # tracks are `%GeneralSkeleton:Bone`, unique inside `model`
	var two_handed := weapon != null and _held.has_node("Grip2")
	var library := AnimationLibrary.new()
	for id: StringName in [&"idle", &"walk", &"run", &"hit", &"death"]:
		library.add_animation(id, _clip(body.get(id), two_handed and id in [&"idle", &"walk", &"run"]))
	player.add_animation_library(&"", library)
	var action := attack_action if attack_action else (weapon.action if weapon else null)
	if action:
		var attack := AnimationLibrary.new()
		attack.add_animation(&"attack", _clip(action.clip, false))
		player.add_animation_library(&"enemy", attack)   # Enemy skips its `attack_clip` when this library exists

## No x-ray silhouette for enemies; the base version also keeps a copy of every new material forever (+11 per spawn).
func _add_xray(_root: Node) -> void:
	pass

## Private copy (Enemy changes loop_mode): right fingers closed on the weapon, two-handed weapons on the shoulder.
func _clip(source: Animation, carry: bool) -> Animation:
	var clip := for_body(source).duplicate() as Animation
	for pose: Animation in ([body.grip_hands] if weapon else []) + ([body.carry_two_handed] if carry else []):
		for t in pose.get_track_count():
			var path := pose.track_get_path(t)
			if not "Right" in str(path) or pose.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var old := clip.find_track(path, Animation.TYPE_ROTATION_3D)
			if old >= 0:
				clip.remove_track(old)
			var track := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, path)
			clip.rotation_track_insert_key(track, 0.0, pose.track_get_key_value(t, 0))
	return clip
