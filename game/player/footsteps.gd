class_name Footsteps
extends Node3D
## Suono dei passi: parte quando un piede del modello tocca terra (funziona con qualunque animazione e con le fusioni
## camminata/corsa) e sceglie il suono dal materiale sotto il piede (docs/gameplay.md → "Passi").
## Materiale: prima il meta "surface" del collider sotto il piede (rocce, pavimenti, ponti…), poi la neve se copre il
## terreno, poi la texture di Terrain3D.

const SNOW_FROM := 0.45                  ## neve mostrata (`snow_shown` di Seasons) da cui il passo affonda: sotto è una spolverata

@export var model: CharacterModel
@export var sounds: Dictionary[StringName, AudioStream] = {}   ## materiale → suoni (AudioStreamRandomizer)
@export var terrain_surfaces: Array[StringName] = [&"grass", &"dirt", &"forest", &"gravel", &"rock"]  ## id della texture di Terrain3D → materiale
@export var default_surface := &"grass"  ## materiale senza suoni suoi o non riconosciuto
@export var volume_db := -18.0
## Altezza della caviglia sull'origine del personaggio (tarate sul corpo base, docs/gameplay.md → "Passi"):
## il passo parte quando il piede scende sotto contact_height, e si riarma quando risale sopra lift_height.
@export var contact_height := 0.175
@export var lift_height := 0.22
@export var min_speed := 0.3             ## m/s: da fermo (o mentre colpisce sul posto) niente passi

var _feet: Array[int] = []
var _armed: Array[bool] = [false, false]
var _last_pos: Vector3
var _terrain: Terrain3D
var _player: AudioStreamPlayer3D


func _ready() -> void:
	_player = AudioStreamPlayer3D.new()
	_player.bus = &"SFX"
	_player.volume_db = volume_db
	_player.unit_size = 6.0              # come i colpi: la camera sta a ~14 m
	_player.max_polyphony = 2
	add_child(_player)
	_last_pos = global_position


func _physics_process(delta: float) -> void:
	var skeleton := model.skeleton
	if _feet.is_empty():
		_feet = [skeleton.find_bone(&"LeftFoot"), skeleton.find_bone(&"RightFoot")]
	var pos := global_position
	var speed := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length() / delta
	_last_pos = pos
	for i in 2:
		var foot := skeleton.global_transform * skeleton.get_bone_global_pose(_feet[i]).origin
		var height := foot.y - pos.y
		if height > lift_height:
			_armed[i] = true
		elif height < contact_height and _armed[i]:
			_armed[i] = false
			if speed > min_speed:
				_step(foot)


func _step(foot: Vector3) -> void:
	var stream := ground_sound(foot)
	if stream == null:
		return
	_player.global_position = foot
	_player.stream = stream
	_player.play()


## Suoni del materiale sotto un punto: i passi, ma anche la mano che raccoglie da terra (Player._pick_up).
## Così una mappa nuova coi suoi materiali dà il suono giusto anche alla raccolta, senza altro lavoro.
func ground_sound(at: Vector3) -> AudioStream:
	return sounds.get(_surface_at(at), sounds.get(default_surface))


func _surface_at(foot: Vector3) -> StringName:
	var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.3, foot + Vector3.DOWN * 0.5)
	ray.exclude = [owner.get_rid()] if owner is CollisionObject3D else []
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and hit.collider and hit.collider.has_meta(&"surface"):
		return hit.collider.get_meta(&"surface")
	if not is_instance_valid(_terrain):
		var found := get_tree().root.find_children("*", "Terrain3D", true, false)
		_terrain = found[0] if found else null
	if _terrain == null:
		return default_surface
	var tex: Vector3 = _terrain.data.get_texture_id(foot)  # (base, overlay, quanto si vede l'overlay)
	# fuori dalle regioni del terreno (sandbox: piano infinito) Terrain3D dà NaN, e int(NaN) è negativo
	if is_nan(tex.x):
		return default_surface
	if sounds.has(&"snow") and get_node(^"/root/Seasons").snow_shown >= SNOW_FROM:
		return &"snow"
	var id := int(tex.y if tex.z > 0.5 else tex.x)
	return terrain_surfaces[id] if id >= 0 and id < terrain_surfaces.size() else default_surface
