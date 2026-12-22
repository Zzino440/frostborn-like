extends "res://game/systems/building/pieces/build_wall.gd"
## Muro con porta: l'anta (`DoorLeaf` del modello, origine sul cardine) si apre da sola quando il PG è nel varco
## o lì davanti, verso il lato opposto al PG, e si richiude quando si allontana. Il fantasma della Costruzione
## (collision_layer 0) non si apre.

@export var open_deg := 100.0
@export var open_time := 0.35
@export var reach := Vector2(0.9, 1.5)      ## mezza larghezza e profondità dell'area davanti e dietro la porta
@export var open_sound: AudioStream
@export var close_sound: AudioStream
@export var sound_volume_db := -4.0

var _leaf: Node3D
var _open := false
var _tween: Tween


func _ready() -> void:
	super()
	_leaf = model.get_node_or_null(^"DoorLeaf")
	set_physics_process(_leaf != null and collision_layer != 0)


## Aperta davanti al PG: da qui passa chiunque (assalto alla base, RaidWalls).
func is_open() -> bool:
	return _open


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var l := to_local(player.global_position)
	var near := absf(l.x) < reach.x and absf(l.z) < reach.y
	if near == _open:
		return
	_open = near
	_play(open_sound if near else close_sound)
	if _tween:
		_tween.kill()
	var target := 0.0
	if near:
		target = deg_to_rad(open_deg) * (1.0 if l.z >= 0.0 else -1.0)   # si apre lontano dal PG
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_leaf, ^"rotation:y", target, open_time)


func _play(stream: AudioStream) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = sound_volume_db
	p.unit_size = 6.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.position = Vector3(-0.5, 1.0, 0.0)
	p.play()
