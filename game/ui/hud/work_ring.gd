class_name WorkRing
extends Control
## Quanto manca perché si apra: un segno piccolo di fianco alla cosa su cui il PG sta lavorando (Player.work_started: un baule chiuso,
## un sacco, una porta, la scala di una cripta), la losanga di ghiaccio con l'anello bianco che si chiude attorno. Sta dalla parte
## opposta a lui, che ci si china sopra: lì gli coprirebbe la testa. Pieno, si allarga e svanisce; lasciato a metà diventa rosso.

const SIDE := 48.0
const RADIUS := 20.0
const LIFT := 0.55                     ## metri: il centro di un baule
const BESIDE := 52.0                   ## px di fianco
const BACK := Color(0.035, 0.055, 0.075, 0.62)
const LEFT_OFF := Color(0.878, 0.439, 0.353)     ## #e0705a, il rosso di ciò che manca

var _player: Node3D
var _body: Node3D
var _seconds := 1.0
var _spent := 0.0
var _aside := BESIDE
var _color := SkillButton.LIGHT
var _tween: Tween
var _ink := Ink.new()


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
	_seconds = seconds
	_spent = 0.0
	_color = SkillButton.LIGHT
	var camera := get_viewport().get_camera_3d()
	_aside = -BESIDE if camera and camera.global_basis.x.dot(_body.global_position - _player.global_position) < 0.0 else BESIDE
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
	_tween.tween_property(self, ^"scale", Vector2.ONE * (1.5 if done else 0.85), 0.22)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.22 if done else 0.4)
	_tween.chain().tween_callback(hide)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(_body) or not camera:
		hide()
		set_process(false)
		return
	_spent += delta
	position = camera.unproject_position(_body.global_position + Vector3.UP * LIFT) + Vector2(_aside, 0.0) - size * 0.5
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	_ink.arc(center, RADIUS * 0.5, RADIUS, 0.0, 1.0, BACK)
	_ink.arc(center, RADIUS, 3.5, 0.0, 1.0, Color(1.0, 1.0, 1.0, 0.24))
	_ink.arc(center, RADIUS, 3.5, 0.0, clampf(_spent / _seconds, 0.0, 1.0), _color)
	_ink.gem(center, 7.0, Ink.ICE if _color != LEFT_OFF else LEFT_OFF)
	_ink.draw(self)
