class_name BuildSeat
extends StaticBody3D
## Sgabello su cui ci si siede davvero (pulsante contestuale): il PG prende il suo posto, guarda il focolare se è vicino e
## resta lì finché non tocca il joystick, attacca o viene colpito. Vicino al fuoco acceso ci si riposa, anche un po' più
## lontano di chi sta in piedi (base_hearth.gd). La posa sta nel posto del colpo dell'albero di animazione: da seduti
## CharacterModel.is_striking() è vero, quindi non si cammina e non si combatte.

const SIT: ActionData = preload("res://data/actions/action_sit.tres")
const FIRE_RADIUS := 8.0                   ## entro questa distanza dal focolare ci si gira verso il fuoco e ci si riposa
const SETTLE := 0.3                        ## secondi per prendere posto
const CLEAR := 0.75                        ## alzandosi, lo sgabello torna solido quando il PG è a questa distanza (m)

@export var loot: Interactable
@export var shape: CollisionShape3D

var _who: CharacterBody3D                  ## chi è seduto (player.gd)
var _leaving := 0.0                        ## secondi che mancano a riprendere l'arma, dopo essersi alzato
var _health := 0.0
var _seated := 0.0
var _by_fire := false


func _ready() -> void:
	set_physics_process(false)
	loot.used.connect(_sit)


func _exit_tree() -> void:
	if _who and is_instance_valid(_who):   # tolto o smantellato con qualcuno sopra
		_stand_up()
		_who.model.equip(_who.held)
		_who = null


func _sit(player: Node3D) -> void:
	_who = player
	_health = _who.health.health
	_seated = 0.0
	_leaving = 0.0
	loot.active = false
	shape.disabled = true
	var hearth := get_tree().get_first_node_in_group(&"hearth") as Node3D
	_by_fire = hearth != null and hearth.global_position.distance_to(global_position) <= FIRE_RADIUS
	var look: Vector3 = (hearth if _by_fire else player).global_position - global_position
	var yaw := atan2(-look.x, -look.z)
	var move := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	move.tween_property(_who, ^"global_position", Vector3(global_position.x, _who.global_position.y, global_position.z), SETTLE)
	move.tween_property(_who.visual, ^"rotation:y", _who.visual.rotation.y + wrapf(yaw - _who.visual.rotation.y, -PI, PI), SETTLE)
	_who.model.equip(null)
	_who.model.set_action(SIT)
	_who.model.strike()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if loot.active:                            # già in piedi: arma di nuovo in mano, poi lo sgabello torna solido
		_leaving -= delta
		if _who and (_leaving <= 0.0 or _who.attacking) and not _who.model.is_striking():
			_who.model.equip(_who.held)
			_who = null
		if not _who and _is_clear():
			shape.disabled = false
			set_physics_process(false)
		return
	_seated += delta
	if _by_fire and _seated >= BaseHearth.REST_AFTER and Hearth.is_lit():
		Hearth.rest(_who)
	var hurt: bool = _who.health.health < _health
	_health = _who.health.health
	if hurt or _who.attacking or _who.dead or not _who.model.is_striking() \
			or Input.get_vector("move_left", "move_right", "move_up", "move_down").length_squared() > 0.01:
		_stand_up()


func _stand_up() -> void:
	if _who.model.is_striking():
		_who.model.stop_strike()
	_leaving = SIT.fade_out
	loot.active = true


func _is_clear() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return not player or Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() > CLEAR
