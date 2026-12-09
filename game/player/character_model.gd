class_name CharacterModel
extends Node3D
## Monta corpo, capelli e barba su un solo scheletro e ne guida le animazioni.
## I modelli sono importati col retarget sul profilo umanoide di Godot: scheletro %GeneralSkeleton, ossa con nomi standard
## (docs/character.md), quindi corpo e animazioni si sostituiscono senza toccare questo script.

const ANIMATIONS := preload("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb")
## Fermo, camminata e corsa da "Human Basic Motions" (tools/godot/bake_locomotion.gd)
const LOCOMOTION := {
	&"idle": preload("res://assets/third_party/human_pack/locomotion_idle01.tres"),
	&"walk": preload("res://assets/third_party/human_pack/locomotion_walk01.tres"),
	&"run": preload("res://assets/third_party/human_pack/locomotion_run01.tres"),
}
## Dita chiuse sul manico: posa "ObjectGripHands01" dei pacchetti Human (tools/godot/bake_pose.gd)
const GRIP_HANDS := preload("res://assets/third_party/human_pack/pose_grip_hands.tres")
## Picconata e taglio a due mani dalle clip di lavoro dei pacchetti Human (tools/godot/bake_work_clip.gd)
const PICKAXE_STRIKE := preload("res://assets/third_party/human_pack/strike_mining.tres")
const SPEAR_THRUST := preload("res://game/player/spear_thrust.tres")
const AXE_CHOP := preload("res://assets/third_party/human_pack/strike_chop02.tres")
const XRAY := preload("res://game/player/xray_silhouette.tres")
@export var appearance: CharacterAppearance

var body: BodyProfile                  ## il corpo scelto nell'aspetto, con la sua taratura
var skeleton: Skeleton3D
var hand_r: BoneAttachment3D           ## qui si agganciano attrezzi e armi tenuti in una mano

var _tree: AnimationTree
var _held: Node3D
var _fading := false                   ## colpo interrotto che sta sfumando: non conta più come colpo in corso
var _chain_input := 0                  ## quale delle due copie della clip del colpo sta suonando

const CHAIN_XFADE := 0.2

func strike() -> void:
	if not is_striking():
		_fading = false
		_strike_clip(_chain_input).use_custom_timeline = false
		_tree["parameters/strike/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


## Interrompe il colpo sfumando verso la locomozione (fadeout del OneShot).
func stop_strike() -> void:
	_fading = true
	_tree["parameters/strike/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT


## Colpi di fila (player.gd → _strike_loop): a colpo in corso fa ripartire la clip dal secondo `from`
## con una dissolvenza incrociata (CHAIN_XFADE) dalla posa attuale, senza ripassare dalla posa di partenza.
## Due copie della clip in un AnimationNodeTransition: una sfuma via mentre l'altra riparte.
## La partenza a metà clip usa la timeline personalizzata del nodo: un TimeSeek farebbe chiudere il OneShot.
func chain_strike(from: float) -> void:
	_chain_input = 1 - _chain_input
	var clip := _strike_clip(_chain_input)
	clip.use_custom_timeline = from > 0.0
	clip.start_offset = from
	clip.timeline_length = _tree.get_animation(clip.animation).length - from
	clip.stretch_time_scale = false
	_tree["parameters/chain/transition_request"] = str(_chain_input)


func _strike_clip(index: int) -> AnimationNodeAnimation:
	return (_tree.tree_root as AnimationNodeBlendTree).get_node(StringName("strike_clip_%d" % index))


## Dissolvenza d'uscita del colpo attuale: per ripartire prima che il corpo torni in posa.
func strike_fadeout() -> float:
	return ((_tree.tree_root as AnimationNodeBlendTree).get_node(&"strike") as AnimationNodeOneShot).fadeout_time

func is_striking() -> bool:
	if _fading:
		return false
	return _tree["parameters/strike/active"] or _tree["parameters/strike/request"] == AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE


## Seleziona il colpo dell'oggetto equipaggiato. Il colpo agisce solo sulle ossa
## che l'animazione contiene: quelle che mancano (es. le dita nelle animazioni di HY-Motion) restano della presa.
## Ogni variante ha un nome suo nella libreria: sostituendo la clip sotto lo stesso nome l'AnimationTree ne terrebbe la durata vecchia.
func set_strike_animation(clip: Animation) -> void:
	var library := _tree.get_animation_library(&"body")
	var tree := _tree.tree_root as AnimationNodeBlendTree
	var strike := tree.get_node(&"strike")
	strike.fadein_time = 0.06 if clip == SPEAR_THRUST else 0.25
	strike.fadeout_time = 0.10 if clip == SPEAR_THRUST else 0.23
	var old := _tree.get_animation((tree.get_node(&"strike_clip_0") as AnimationNodeAnimation).animation)
	for track in old.get_track_count():
		strike.set_filter_path(old.track_get_path(track), false)
	var clip_name := &""
	for name in library.get_animation_list():
		if library.get_animation(name) == clip:
			clip_name = name
			break
	if clip_name.is_empty():
		clip_name = StringName("strike_%d" % library.get_animation_list().size())
		library.add_animation(clip_name, clip)
	for i in 2:
		(tree.get_node(StringName("strike_clip_%d" % i)) as AnimationNodeAnimation).animation = StringName("body/" + clip_name)
	for track in clip.get_track_count():
		strike.set_filter_path(clip.track_get_path(track), true)
	strike.filter_enabled = true


func _ready() -> void:
	body = appearance.body
	var model := body.scene.instantiate() as Node3D
	model.rotation.y = PI              # i modelli glTF guardano verso +Z, il gioco verso -Z
	add_child(model)
	skeleton = model.get_node("%GeneralSkeleton")

	for piece: PackedScene in [appearance.hair, appearance.beard]:
		if piece:
			_attach(piece)

	hand_r = BoneAttachment3D.new()
	hand_r.name = "HandR"
	hand_r.bone_name = body.hand_bone
	skeleton.add_child(hand_r)

	_setup_animations(model)
	_add_xray(model)


## Velocità orizzontale in m/s: sceglie e fonde fermo, camminata e corsa.
func set_move_speed(speed: float) -> void:
	_tree["parameters/locomotion/blend_position"] = speed


## Mette in mano un oggetto (null = mani vuote): il suo punto "Grip" va sul punto di presa della mano destra.
## Se ha anche "Grip2" è a due mani: mentre si muove lo porta in spalla con la destra (BodyProfile.carry_two_handed);
## la sinistra lo prende solo nelle animazioni d'azione (docs/character.md → "A due mani").
## Le dita si chiudono quanto permette lo spessore del manico ("handle_diameter" nel Grip, da finish_model.py).
func hold(item: Node3D) -> void:
	if _held:
		_held.queue_free()
	_held = item
	var grip := item.get_node_or_null("Grip") as Node3D if item else null
	_tree["parameters/grip/blend_amount"] = 1.0 if item else 0.0
	if body.carry_two_handed:
		_tree["parameters/carry/blend_amount"] = 1.0 if item and item.has_node("Grip2") else 0.0
	if not item:
		return
	hand_r.add_child(item)
	_add_xray(item)
	item.transform = _socket(body.hand_socket(), grip) * (grip.transform.affine_inverse() if grip else Transform3D.IDENTITY)


## Punto di presa della mano per il manico di questo Grip: chiude le dita
## e allontana l'asse dal palmo se il manico è più spesso del pugno chiuso.
func _socket(socket: Transform3D, grip: Node3D) -> Transform3D:
	var diameter: float = grip.get_meta("extras", {}).get("handle_diameter", body.grip_closed_diameter) if grip else body.grip_closed_diameter
	_tree["parameters/curl/blend_amount"] = clampf(inverse_lerp(body.grip_open_diameter, body.grip_closed_diameter, diameter), 0.0, 1.0)
	socket.origin.z += (diameter - body.grip_closed_diameter) / 2.0
	return socket


## Sagoma visibile quando il personaggio è coperto (xray_silhouette.gdshader).
## I pixel dove il personaggio si vede scrivono 1 nello stencil: lì la sagoma non si disegna, così non copre sé stesso.
func _add_xray(root: Node) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = XRAY
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material:
				material = material.duplicate()
				material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
				material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
				material.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
				material.stencil_reference = 1
				mesh.set_surface_override_material(surface, material)


## Sposta le mesh di un pezzo (capelli, barba…) sullo scheletro del corpo: si legano alle ossa per nome.
func _attach(scene: PackedScene) -> void:
	var source := scene.instantiate()
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		mesh.get_parent().remove_child(mesh)
		mesh.owner = null
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
	source.free()


func _setup_animations(model: Node3D) -> void:
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.max_space = body.jog_speed
	locomotion.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE  # passi a tempo mentre fonde camminata e corsa
	for point: Array in [[&"idle", 0.0], [&"walk", body.walk_speed], [&"run", body.jog_speed]]:
		var clip := AnimationNodeAnimation.new()
		clip.animation = "locomotion/" + point[0]
		locomotion.add_blend_point(clip, point[1], -1, point[0])

	var root := AnimationNodeBlendTree.new()
	root.add_node(&"locomotion", locomotion)
	var previous := &"locomotion"
	# Oggetti a due mani: la posa di trasporto del corpo sopra la locomozione, solo sulle ossa che la posa muove
	# (spalla e braccio destro); gambe, busto e braccio sinistro restano della locomozione.
	if body.carry_two_handed:
		var pose := AnimationNodeAnimation.new()
		pose.animation = &"body/carry_two_handed"
		var carry := AnimationNodeBlend2.new()
		carry.filter_enabled = true
		for track in body.carry_two_handed.get_track_count():
			carry.set_filter_path(body.carry_two_handed.track_get_path(track), true)
		root.add_node(&"carry_pose", pose)
		root.add_node(&"carry", carry)
		root.connect_node(&"carry", 0, previous)
		root.connect_node(&"carry", 1, &"carry_pose")
		previous = &"carry"
	# Dita sul manico: tra mano rilassata (quella del fermo) e chiusa in presa secondo lo spessore, solo sulle ossa delle dita destre.
	for pose: Array in [[&"curl_open", &"locomotion/idle"], [&"curl_closed", &"body/grip_hands"]]:
		var clip := AnimationNodeAnimation.new()
		clip.animation = pose[1]
		root.add_node(pose[0], clip)
	var curl := AnimationNodeBlend2.new()
	var grip := AnimationNodeBlend2.new()
	grip.filter_enabled = true
	for bone in ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]:
		grip.set_filter_path(NodePath("%GeneralSkeleton:Right" + bone), true)
	for finger in ["Index", "Middle", "Ring", "Little"]:
		for joint in ["Proximal", "Intermediate", "Distal"]:
			grip.set_filter_path(NodePath("%GeneralSkeleton:Right" + finger + joint), true)
	root.add_node(&"curl", curl)
	root.add_node(&"grip", grip)
	root.connect_node(&"curl", 0, &"curl_open")
	root.connect_node(&"curl", 1, &"curl_closed")
	root.connect_node(&"grip", 0, previous)
	root.connect_node(&"grip", 1, &"curl")
	previous = &"grip"
	# Colpo: due copie della stessa clip in un Transition, per i colpi di fila (chain_strike).
	var chain := AnimationNodeTransition.new()
	chain.xfade_time = CHAIN_XFADE
	root.add_node(&"chain", chain)
	for i in 2:
		var strike_clip := AnimationNodeAnimation.new()
		strike_clip.animation = &"body/pickaxe_strike"
		root.add_node(StringName("strike_clip_%d" % i), strike_clip)
		chain.add_input(str(i))
		root.connect_node(&"chain", i, StringName("strike_clip_%d" % i))
	var strike := AnimationNodeOneShot.new()
	strike.fadein_time = 0.18
	strike.fadeout_time = 0.23
	root.add_node(&"strike", strike)
	root.connect_node(&"strike", 0, previous)
	root.connect_node(&"strike", 1, &"chain")
	root.connect_node(&"output", 0, &"strike")

	_tree = AnimationTree.new()
	var locomotion_library := AnimationLibrary.new()
	for clip_name: StringName in LOCOMOTION:
		locomotion_library.add_animation(clip_name, LOCOMOTION[clip_name])
	_tree.add_animation_library(&"locomotion", locomotion_library)
	var body_library := AnimationLibrary.new()
	body_library.add_animation(&"pickaxe_strike", PICKAXE_STRIKE)
	body_library.add_animation(&"grip_hands", GRIP_HANDS)
	if body.carry_two_handed:
		body_library.add_animation(&"carry_two_handed", body.carry_two_handed)
	_tree.add_animation_library(&"body", body_library)
	_tree.tree_root = root
	add_child(_tree)
	_tree.root_node = _tree.get_path_to(model)
	_tree.active = true
	_tree["parameters/chain/transition_request"] = "0"  # il Transition parte senza stato: senza questo il colpo non suona
