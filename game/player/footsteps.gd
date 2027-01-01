class_name Footsteps
extends Node3D
## Suono dei passi: parte quando un piede del modello tocca terra (funziona con qualunque animazione e con le fusioni
## camminata/corsa) e sceglie il suono dal materiale sotto il piede (docs/gameplay.md → "Passi").
## Materiale: prima il meta "surface" del collider sotto il piede (rocce, pavimenti, ponti…), poi la neve se copre il
## terreno, poi la texture di Terrain3D.
## Lo stesso istante lascia l'orma e alza un po' di neve (GroundMarks, Flurry); nella neve alta i piedi affondano.
## Nei tumuli `trod` fa alzare la polvere e schizzare le pozze (Barrow).

signal trod(sole: Vector3, yaw: float, force: float)     ## un piede si è posato, o un pezzo di capriola

const SNOW_FROM := 0.45                  ## neve mostrata (`snow_shown` di Seasons) da cui il passo affonda: sotto è una spolverata
const SINK := 0.075                      ## metri di stivale che spariscono nella neve alta
const SINK_SPEED := 0.3
const LOOK_EVERY := 0.35                 ## ogni quanto guarda che suolo ha sotto, per affondare
const ROLL_MARK := 0.3                   ## metri fra un pezzo di solco e l'altro mentre rotola

@export var model: CharacterModel
@export var sounds: Dictionary[StringName, AudioStream] = {}   ## materiale → suoni (AudioStreamRandomizer)
@export var terrain_surfaces: Array[StringName] = [&"grass", &"dirt", &"forest", &"gravel", &"rock"]  ## id della texture di Terrain3D → materiale
@export var default_surface := &"grass"  ## materiale senza suoni suoi o non riconosciuto
@export var volume_db := -18.0
## Il piede ha toccato terra quando smette di andare avanti rispetto al corpo ed è basso (tarato sul corpo base, docs/gameplay.md →
## "Passi"); il prossimo passo conta da quando resta dietro. L'altezza da sola non basta: camminando la caviglia sfiora terra anche a metà volo.
@export var contact_height := 0.125      ## metri della caviglia sull'origine del personaggio
@export var behind := 0.1                ## metri dietro il corpo
@export var min_speed := 0.3             ## m/s: da fermo (o mentre colpisce sul posto) niente passi

var _feet: Array[int] = []
var _toes: Array[int] = []
var _sink := 0.0
var _look_in := 0.0
var in_snow := false                      ## sotto i piedi c'è neve (guardato ogni LOOK_EVERY secondi)
var _roll_left := 0.0
var _roll_from := Vector3.ZERO
var _rolling_on := 0
var _armed: Array[bool] = [false, false]
var _ahead: Array[float] = [0.0, 0.0]    ## il punto più avanti di ogni piede in questo passo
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
	if owner and owner.has_signal(&"dodged"):
		owner.dodged.connect(func(_wait: float) -> void:
			_roll_left = owner.DODGE_TIME
			_roll_from = global_position
			_rolling_on = 0)


func _physics_process(delta: float) -> void:
	var skeleton := model.skeleton
	if _feet.is_empty():
		_feet = [skeleton.find_bone(&"LeftFoot"), skeleton.find_bone(&"RightFoot")]
		_toes = [skeleton.find_bone(&"LeftToes"), skeleton.find_bone(&"RightToes")]
	var pos := global_position
	_sink_in(pos, delta)
	var speed := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length() / delta
	_last_pos = pos
	for i in 2:
		var reach := skeleton.get_bone_global_pose(_feet[i]).origin
		var foot := skeleton.global_transform * reach
		if reach.z < -behind:
			_armed[i] = true
			_ahead[i] = reach.z
		_ahead[i] = maxf(_ahead[i], reach.z)
		if _armed[i] and reach.z < _ahead[i] - 0.01 and foot.y - pos.y + _sink < contact_height:
			_armed[i] = false
			if speed > min_speed:
				_step(foot)
				if _roll_left <= 0.0:
					_leave_print(foot, skeleton.global_transform * skeleton.get_bone_global_pose(_toes[i]).origin)
	if _roll_left > 0.0:
		_roll_left -= delta
		if _roll_from.distance_to(pos) > ROLL_MARK or (_roll_left <= 0.0 and _roll_from != pos):
			GroundMarks.drag(GroundMarks.Kind.FURROW, _roll_from, pos, _rolling_on == 0, _roll_left <= 0.0)
			trod.emit(pos, atan2(pos.x - _roll_from.x, pos.z - _roll_from.z), 2.5)
			if in_snow:
				Flurry.kick(pos, atan2(_roll_from.x - pos.x, _roll_from.z - pos.z), 2.5)
			_roll_from = pos
			_rolling_on += 1


func _step(foot: Vector3) -> void:
	var stream := ground_sound(foot)
	if stream == null:
		return
	_player.global_position = foot
	_player.stream = stream
	_player.play()


## L'orma sta sotto la pianta, girata come il piede.
func _leave_print(ankle: Vector3, toes: Vector3) -> void:
	var way := Vector2(toes.x - ankle.x, toes.z - ankle.z)
	var yaw := atan2(way.x, way.y)
	var sole := Vector3((ankle.x + toes.x) * 0.5, global_position.y, (ankle.z + toes.z) * 0.5)
	GroundMarks.leave(GroundMarks.Kind.BOOT, sole, yaw)
	trod.emit(sole, yaw, 1.0)
	if in_snow:
		Flurry.kick(sole, yaw)
	elif _raining():
		Flurry.puff(sole + Vector3.UP * 0.03, 6, {color = Flurry.WATER, speed = 0.9, lift = 1.2, size = 0.11, life = 0.3, fall = 9.0, drag = 0.2,
				spread = 0.08, bits = 1.0})


func _raining() -> bool:
	var sky := get_tree().get_first_node_in_group(&"ambience")
	return sky != null and sky.get_node(^"Wind").rainfall > 0.3


## Nella neve alta gli stivali spariscono sotto il manto: si abbassa il modello, il terreno copre il resto.
func _sink_in(pos: Vector3, delta: float) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_EVERY
		in_snow = _surface_at(pos) == &"snow"
	var deep: float = SINK * smoothstep(SNOW_FROM, 0.8, get_node(^"/root/Seasons").snow_shown) if in_snow else 0.0
	_sink = move_toward(_sink, deep, SINK_SPEED * delta)
	model.position.y = -_sink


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
