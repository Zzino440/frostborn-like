class_name FolkModel
extends HumanoidModel
## Il corpo di chi vive al focolare: quello del PG vestito, con i colori suoi, un attrezzo in mano se serve e una clip ferma
## (`rest`) al posto dei colpi. La testa si gira verso chi arriva (`look`), sopra la clip.

@export var rest: Animation                  ## cosa fa quando è al suo posto
@export var rest_speed := 1.0
@export var build := Vector3.ONE             ## corporatura: larghezza, altezza, profondità
@export var tints: Dictionary[ItemData.Slot, Color] = {}   ## colore dei singoli vestiti
@export var tool: PackedScene                ## in mano, col suo punto Grip
@export var skin: Texture2D                  ## un'altra pelle al posto di quella del corpo (senza l'ombra della barba)

const BLEND := 0.35
const NECK := 0.4                            ## quanta parte del giro fa il collo; il resto la testa


## Gira collo e testa di `yaw` attorno alla verticale, dopo la clip.
class Look extends SkeletonModifier3D:
	var yaw := 0.0

	func _process_modification() -> void:
		var bones := get_skeleton()
		for turn: Array in [[&"Neck", NECK], [&"Head", 1.0 - NECK]]:
			var bone := bones.find_bone(turn[0])
			var pose := bones.get_bone_global_pose(bone)
			pose.basis = Basis(Vector3.UP, yaw * turn[1]) * pose.basis
			bones.set_bone_global_pose(bone, pose)


var look := Look.new()
var clips: AnimationPlayer


func _ready() -> void:
	super()
	for slot in tints:
		_tint(_wear.get(slot, []), tints[slot], "wear")
	if skin:
		_change_skin()
	clips = find_children("*", "AnimationPlayer", false, false)[0]
	var calm := rest.duplicate() as Animation
	if tool:
		hold(tool.instantiate())
		_lay_pose(calm, body.grip_hands, "Right")
	calm.loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	library.add_animation(&"rest", calm)
	clips.add_animation_library(&"folk", library)
	for id: StringName in [&"idle", &"walk"]:
		clips.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	skeleton.add_child(look)
	scale = build


## Al suo posto: la clip ferma, da un punto a caso (in quattro non si muovono insieme).
func settle() -> void:
	clips.play(&"folk/rest", BLEND, rest_speed)
	clips.seek(randf() * rest.length)


## Chi lavora con un attrezzo a due mani (Bersi): `weapon` in mano e `attack_action` come colpo. Fra un colpo e l'altro lo tiene
## in spalla; da seduto non ce l'ha.
func wait_for_blow() -> void:
	clips.play(&"idle", BLEND)


func strike_blow() -> void:
	clips.play(&"enemy/attack", _blow().fade_in)


func blow_length() -> float:
	return clips.get_animation(&"enemy/attack").length


func blow_landed() -> bool:
	return clips.current_animation == &"enemy/attack" and clips.current_animation_position >= impact_time()


func blow_over() -> bool:
	return clips.assigned_animation == &"enemy/attack" and not clips.is_playing()


func show_held(on: bool) -> void:
	if _held:
		_held.visible = on


func walk(pace: float) -> void:
	clips.play(&"walk", BLEND, pace / body.walk_speed)


## `_tint` ha già dato a questo corpo le sue copie dei materiali della pelle.
func _change_skin() -> void:
	for mesh: MeshInstance3D in model.find_children("body_*", "MeshInstance3D", true, false):
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material and material.resource_name.begins_with("char_skin"):
				material.albedo_texture = skin
