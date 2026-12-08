class_name CharacterModel
extends Node3D
## Monta corpo, capelli e barba su un solo scheletro e ne guida le animazioni.
## I modelli sono importati col retarget sul profilo umanoide di Godot: scheletro %GeneralSkeleton, ossa con nomi standard
## (docs/character.md), quindi corpo e animazioni si sostituiscono senza toccare questo script.

const ANIMATIONS := preload("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb")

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

var skeleton: Skeleton3D
var hand_r: BoneAttachment3D           ## qui si agganciano attrezzi e armi tenuti in mano

var _tree: AnimationTree
var _held: Node3D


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

	_setup_animations(body)


## Velocità orizzontale in m/s: sceglie e fonde fermo, camminata e corsetta.
func set_move_speed(speed: float) -> void:
	_tree["parameters/locomotion/blend_position"] = speed


## Mette in mano destra un oggetto (null = mano vuota): il suo punto "Grip" va sul punto di presa e le dita si chiudono.
func hold(item: Node3D) -> void:
	if _held:
		_held.queue_free()
	_held = item
	_tree["parameters/grip/blend_amount"] = 1.0 if item else 0.0
	if not item:
		return
	hand_r.add_child(item)
	var grip := item.get_node_or_null("Grip") as Node3D
	item.transform = hand_socket * (grip.transform.affine_inverse() if grip else Transform3D.IDENTITY)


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

	# Dita della mano destra chiuse sul manico: posa presa da Sword_Idle, solo sulle ossa delle dita
	var grip_pose := AnimationNodeAnimation.new()
	grip_pose.animation = &"ual/Sword_Idle"
	var grip := AnimationNodeBlend2.new()
	grip.filter_enabled = true
	for bone in [&"RightThumbMetacarpal", &"RightThumbProximal", &"RightThumbDistal"]:
		grip.set_filter_path(NodePath("%GeneralSkeleton:" + bone), true)
	for finger in ["Index", "Middle", "Ring", "Little"]:
		for joint in ["Proximal", "Intermediate", "Distal"]:
			grip.set_filter_path(NodePath("%GeneralSkeleton:Right" + finger + joint), true)

	var root := AnimationNodeBlendTree.new()
	root.add_node(&"locomotion", locomotion)
	root.add_node(&"grip_pose", grip_pose)
	root.add_node(&"grip", grip)
	root.connect_node(&"grip", 0, &"locomotion")
	root.connect_node(&"grip", 1, &"grip_pose")
	root.connect_node(&"output", 0, &"grip")

	_tree = AnimationTree.new()
	_tree.add_animation_library(&"ual", ANIMATIONS)
	_tree.tree_root = root
	add_child(_tree)
	_tree.root_node = _tree.get_path_to(body)
	_tree.active = true
