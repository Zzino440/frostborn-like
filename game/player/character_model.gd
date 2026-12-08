class_name CharacterModel
extends Node3D
## Monta corpo, capelli e barba su un solo scheletro e ne guida le animazioni.
## I modelli sono importati col retarget sul profilo umanoide di Godot: scheletro %GeneralSkeleton, ossa con nomi standard
## (docs/character.md), quindi corpo e animazioni si sostituiscono senza toccare questo script.

const ANIMATIONS := preload("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb")
## Mano sinistra sul manico = specchio della destra: MIRROR_X nello spazio dell'osso (profilo umanoide: le mani sono simmetriche
## in X) e MIRROR_Z nello spazio del Grip (palmo dall'altro lato del manico). Presa da ascia: polsi dallo stesso lato, pollici verso la testa.
const MIRROR_X := Transform3D(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3.ZERO)
const MIRROR_Z := Transform3D(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3.ZERO)

@export var appearance: CharacterAppearance
@export var walk_speed := 1.5          ## m/s a cui la camminata non scivola
@export var jog_speed := 4.5           ## m/s a cui la corsetta non scivola
## Punto di presa della mano destra, nello spazio dell'osso RightHand (+Y dita, +X dal mignolo all'indice, +Z palmo):
## centro del pugno chiuso, +Y verso la testa dell'attrezzo (lungo la linea mignolo→indice, inclinata di 13° verso le dita),
## +X verso il lato che colpisce (la direzione delle dita). Si tara una volta per corpo, misurando le dita nella posa di presa;
## gli oggetti portano il loro punto "Grip" (tools/blender/finish_model.py --grip) e vi si allineano.
@export var hand_socket := Transform3D(
	Basis(Vector3.BACK, deg_to_rad(13.0)) * Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)),
	Vector3(0.0, 0.095, 0.025))
@export var grip_closed_diameter := 0.04   ## manico (m) che il pugno chiuso stringe esattamente
@export var grip_open_diameter := 0.10     ## manico (m) per cui la mano resta del tutto aperta
## Oggetti a due mani (con punto "Grip2"), finché mancano animazioni apposite: l'oggetto sta davanti alla pancia, di traverso
## (fondo in basso a sinistra, testa in alto a destra, come si porta un'ascia) e le due braccia lo prendono con l'IK.
## È dove va il punto Grip (mano destra), nello spazio del personaggio (+X destra, +Y su, -Z avanti); segue l'osso Chest.
@export var two_hand_carry := grip_pose(Vector3(0.1, 1.25, -0.32), Vector3(0.75, 0.6, -0.1), Vector3.FORWARD)
## Verso dove si piegano i gomiti con l'IK: punto per il braccio sinistro nello spazio del personaggio (fuori, in basso,
## dietro); il destro è il suo specchio.
@export var elbow_pole_l := Vector3(-0.6, 0.6, 0.5)

var skeleton: Skeleton3D
var hand_r: BoneAttachment3D           ## qui si agganciano attrezzi e armi tenuti in una mano

var _tree: AnimationTree
var _held: Node3D
var _carry: Node3D                     ## qui si agganciano gli oggetti a due mani (posa two_hand_carry)
var _hand_targets := {}                ## "Right"/"Left" → dove va il polso, nello spazio di _carry
var _arm_modifiers: Array[SkeletonModifier3D] = []


func _ready() -> void:
	var body := appearance.body.instantiate() as Node3D
	body.rotation.y = PI               # i modelli glTF guardano verso +Z, il gioco verso -Z
	add_child(body)
	skeleton = body.get_node("%GeneralSkeleton")

	for piece: PackedScene in [appearance.hair, appearance.beard]:
		if piece:
			_attach(piece)

	hand_r = BoneAttachment3D.new()
	hand_r.name = "HandR"
	hand_r.bone_name = "RightHand"
	skeleton.add_child(hand_r)

	_setup_two_hands()
	_setup_animations(body)


## Velocità orizzontale in m/s: sceglie e fonde fermo, camminata e corsetta.
func set_move_speed(speed: float) -> void:
	_tree["parameters/locomotion/blend_position"] = speed


## Mette in mano un oggetto (null = mani vuote). A una mano: il suo punto "Grip" va sul punto di presa della mano destra.
## Se ha anche "Grip2" è a due mani: sta nella posa two_hand_carry e le braccia raggiungono Grip (destra) e Grip2 (sinistra).
## Le dita si chiudono quanto permette lo spessore del manico ("handle_diameter" nei Grip, da finish_model.py).
func hold(item: Node3D) -> void:
	if _held:
		_held.queue_free()
	_held = item
	var grip := item.get_node_or_null("Grip") as Node3D if item else null
	var grip2 := item.get_node_or_null("Grip2") as Node3D if item else null
	_tree["parameters/grip/blend_amount"] = 1.0 if item else 0.0
	_tree["parameters/grip_l/blend_amount"] = 1.0 if grip2 else 0.0
	for modifier in _arm_modifiers:
		modifier.active = grip2 != null
	if not item:
		return
	var grip_inverse := grip.transform.affine_inverse() if grip else Transform3D.IDENTITY
	if not grip2:
		hand_r.add_child(item)
		item.transform = _socket(hand_socket, grip, &"curl") * grip_inverse
		return
	_carry.add_child(item)
	item.transform = grip_inverse
	_hand_targets["Right"].transform = _socket(hand_socket, grip, &"curl").affine_inverse()
	_hand_targets["Left"].transform = grip_inverse * grip2.transform * _socket(MIRROR_X * hand_socket * MIRROR_Z, grip2, &"curl_l").affine_inverse()


## Posa di un punto Grip: dove sta, verso dove va il manico (verso la testa) e il lato che colpisce (reso perpendicolare).
static func grip_pose(origin: Vector3, handle: Vector3, strike: Vector3) -> Transform3D:
	var y := handle.normalized()
	var x := (strike - y * strike.dot(y)).normalized()
	return Transform3D(x, y, x.cross(y), origin)


## Punto di presa di una mano per il manico di questo Grip: chiude le dita (parametro "curl" della mano)
## e allontana l'asse dal palmo se il manico è più spesso del pugno chiuso.
func _socket(socket: Transform3D, grip: Node3D, curl: StringName) -> Transform3D:
	var diameter: float = grip.get_meta("extras", {}).get("handle_diameter", grip_closed_diameter) if grip else grip_closed_diameter
	_tree["parameters/%s/blend_amount" % curl] = clampf(inverse_lerp(grip_open_diameter, grip_closed_diameter, diameter), 0.0, 1.0)
	socket.origin.z += (diameter - grip_closed_diameter) / 2.0
	return socket


## Posa a due mani, spenta finché non serve. I modificatori dello scheletro girano in ordine, dopo l'animazione:
## segue il petto di questo frame → per ogni braccio IK spalla-gomito-polso sul suo punto → gira la mano come il punto.
func _setup_two_hands() -> void:
	var chest := ModifierBoneTarget3D.new()   # come BoneAttachment3D, ma aggiornato dentro i modificatori: niente ritardo di un frame
	chest.bone_name = "Chest"
	skeleton.add_child(chest)
	_carry = Node3D.new()
	var to_skeleton := skeleton.global_transform.affine_inverse() * global_transform
	_carry.transform = skeleton.get_bone_global_rest(skeleton.find_bone("Chest")).affine_inverse() * to_skeleton * two_hand_carry
	chest.add_child(_carry)

	for side in ["Right", "Left"]:
		var target := Node3D.new()
		_carry.add_child(target)
		_hand_targets[side] = target
		var pole := Node3D.new()
		pole.position = elbow_pole_l * (Vector3(-1, 1, 1) if side == "Right" else Vector3.ONE)
		add_child(pole)

		var ik := TwoBoneIK3D.new()
		skeleton.add_child(ik)
		ik.setting_count = 1
		ik.set_root_bone_name(0, side + "UpperArm")
		ik.set_middle_bone_name(0, side + "LowerArm")
		ik.set_end_bone_name(0, side + "Hand")
		ik.set_target_node(0, ik.get_path_to(target))
		ik.set_pole_node(0, ik.get_path_to(pole))

		var turn := CopyTransformModifier3D.new()
		skeleton.add_child(turn)
		turn.setting_count = 1
		turn.set_apply_bone_name(0, side + "Hand")
		turn.set_reference_type(0, BoneConstraint3D.REFERENCE_TYPE_NODE)
		turn.set_reference_node(0, turn.get_path_to(target))
		turn.set_copy_position(0, false)
		turn.set_copy_scale(0, false)
		turn.set_relative(0, false)

		for modifier: SkeletonModifier3D in [ik, turn]:
			modifier.active = false
			_arm_modifiers.append(modifier)

## Sposta le mesh di un pezzo (capelli, barba…) sullo scheletro del corpo: si legano alle ossa per nome.
func _attach(scene: PackedScene) -> void:
	var source := scene.instantiate()
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		mesh.get_parent().remove_child(mesh)
		mesh.owner = null
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
	source.free()


func _setup_animations(body: Node3D) -> void:
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.max_space = jog_speed
	locomotion.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE  # passi a tempo mentre fonde camminata e corsetta
	for point: Array in [[&"Idle", 0.0], [&"Walk", walk_speed], [&"Jog_Fwd", jog_speed]]:
		var clip := AnimationNodeAnimation.new()
		clip.animation = "ual/" + point[0]
		locomotion.add_blend_point(clip, point[1], -1, point[0])

	# Dita sul manico, per mano: tra mano aperta (A_TPose) e pugno chiuso (Idle, pugni chiusi tutte e due) secondo lo spessore,
	# applicato solo alle ossa delle dita di quella mano. Catena: locomozione → grip (destra) → grip_l (sinistra) → output.
	# Nel BlendTree l'uscita di un nodo entra in un solo ingresso: ogni mano ha le sue pose aperta e chiusa.
	var root := AnimationNodeBlendTree.new()
	root.add_node(&"locomotion", locomotion)
	var previous := &"locomotion"
	for hand: Array in [[&"grip", &"curl", "Right"], [&"grip_l", &"curl_l", "Left"]]:
		for pose: Array in [[&"_open", &"ual/A_TPose"], [&"_closed", &"ual/Idle"]]:
			var clip := AnimationNodeAnimation.new()
			clip.animation = pose[1]
			root.add_node(hand[1] + pose[0], clip)
		var curl := AnimationNodeBlend2.new()
		var grip := AnimationNodeBlend2.new()
		grip.filter_enabled = true
		for bone in ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]:
			grip.set_filter_path(NodePath("%GeneralSkeleton:" + hand[2] + bone), true)
		for finger in ["Index", "Middle", "Ring", "Little"]:
			for joint in ["Proximal", "Intermediate", "Distal"]:
				grip.set_filter_path(NodePath("%GeneralSkeleton:" + hand[2] + finger + joint), true)
		root.add_node(hand[1], curl)
		root.add_node(hand[0], grip)
		root.connect_node(hand[1], 0, hand[1] + &"_open")
		root.connect_node(hand[1], 1, hand[1] + &"_closed")
		root.connect_node(hand[0], 0, previous)
		root.connect_node(hand[0], 1, hand[1])
		previous = hand[0]
	root.connect_node(&"output", 0, previous)

	_tree = AnimationTree.new()
	_tree.add_animation_library(&"ual", ANIMATIONS)
	_tree.tree_root = root
	add_child(_tree)
	_tree.root_node = _tree.get_path_to(body)
	_tree.active = true
