class_name WorkRing
extends Control
## Quanto manca perché si apra: anello che si riempie accanto alla cosa su cui il PG sta lavorando (Player.work_started: un baule
## chiuso, un sacco, una porta, la scala di una cripta), dalla parte opposta a lui, così non copre né l'uno né l'altra. Pieno, si
## allarga e svanisce; lasciato a metà diventa rosso.

const SIDE := 76.0
const WIDTH := 7.0
const AWAY := 84.0                     ## px dalla cosa
const LIFT := 0.5                      ## metri: il centro di un baule
const GLASS := Color(0.11, 0.141, 0.169, 0.86)   ## #1c242b, il vetro dei pulsanti tondi
const LEFT_OFF := Color(0.878, 0.439, 0.353)     ## #e0705a, il rosso di ciò che manca
const HAND := preload("res://assets/third_party/game_icons/hand_pinch.svg")

var _player: Node3D
var _body: Node3D
var _icon: Texture2D
var _seconds := 1.0
var _spent := 0.0
var _color := SkillButton.ICE
var _tween: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2.ONE * SIDE
	pivot_offset = size * 0.5
	hide()
	set_process(false)


func bind(player: Node) -> void:
	_player = player
	player.work_started.connect(_start)
	player.work_ended.connect(_end)


func _start(loot: LootContainer, seconds: float) -> void:
	if _tween:
		_tween.kill()
	_body = loot.get_parent()
	_icon = (loot as Interactable).icon if loot is Interactable and (loot as Interactable).icon else HAND
	_seconds = seconds
	_spent = 0.0
	_color = SkillButton.ICE
	modulate.a = 1.0
	scale = Vector2.ONE
	set_process(true)
	_process(0.0)
	show()


func _end(done: bool) -> void:
	set_process(false)
	if done:
		_spent = _seconds
	else:
		_color = LEFT_OFF
	queue_redraw()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", Vector2.ONE * (1.35 if done else 0.85), 0.22)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.22 if done else 0.4)
	_tween.chain().tween_callback(hide)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(_body) or not camera:
		hide()
		set_process(false)
		return
	_spent += delta
	var at := camera.unproject_position(_body.global_position + Vector3.UP * LIFT)
	var from := camera.unproject_position(_player.global_position + Vector3.UP * LIFT)
	var away := (at - from).normalized() if at.distance_squared_to(from) > 1.0 else Vector2.UP
	position = at + away * AWAY - size * 0.5
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := SIDE * 0.5 - WIDTH * 0.5 - 2.0
	draw_circle(center, SIDE * 0.5, GLASS, true, -1.0, true)
	draw_texture_rect(_icon, Rect2(center - Vector2.ONE * 18.0, Vector2.ONE * 36.0), false)
	draw_arc(center, radius, 0.0, TAU, 48, SkillButton.TRACK, WIDTH, true)
	draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * clampf(_spent / _seconds, 0.0, 1.0), 48, _color, WIDTH, true)
