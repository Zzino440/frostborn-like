class_name Person
extends Node3D
## Una persona nella base (docs/folk.md): sta al suo posto e fa la sua cosa, gira la testa verso chi si avvicina, col pulsante
## contestuale apre la sua scheda. Non ha collisione: non blocca mai né il PG né una stazione. Dove stare lo decide FolkCamp;
## se lì si costruisce, si sposta a piedi. Lontano dal PG si muove a scatti, più lontano ancora sta ferma.

signal settled

const PACE := 1.7                            ## m/s, a passeggio
const NOTICE := 4.5                          ## da qui si accorge del PG
const TURN := 4.0
const HEAD_MOST := 1.15                      ## radianti: oltre, la testa non si gira
const NEAR := 13.0                           ## da qui in là la clip va a scatti di SLOW secondi
const FAR := 24.0                            ## e da qui sta ferma: è fuori dallo schermo
const SLOW := 0.12
const SAY_TIME := 5.5
const TALK_ICON := preload("res://assets/third_party/game_icons/discussion.svg")
const ON_MAP := preload("res://data/map_icons/map_icon_person.tres")

@export var model: FolkModel
@export var things: Node3D                   ## le sue cose: compaiono quando si ferma
@export var head := 2.1                      ## altezza della scritta sopra la testa quando è al suo posto (m)

var data: PersonData                         ## chi è: lo dice FolkCamp prima di metterla nella base
var cell := Vector2i(-1, -1)                 ## la casella del recinto dove sta
var ground: Callable                         ## func(Vector3) -> float: la quota del terreno in quel punto (FolkCamp)
var _goal := Vector3.INF                     ## dove sta andando (INF = è arrivata)
var _facing := 0.0
var _player: Node3D
var _late := 0.0
var _line := Label3D.new()
var _mark := Sprite3D.new()
var _words: Tween
var _time := 0.0


func _ready() -> void:
	model.clips.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var use := Interactable.new()
	use.icon = TALK_ICON
	use.map_icon = ON_MAP
	use.direct = true
	add_child(use)
	use.used.connect(_on_used)
	_line.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_line.no_depth_test = true
	_line.fixed_size = true
	_line.pixel_size = 0.0011
	_line.font = preload("res://assets/fonts/barlow/Barlow-Bold.ttf")
	_line.font_size = 24
	_line.outline_size = 8
	_line.modulate = Color(0.97, 0.94, 0.86)
	_line.outline_modulate = Color(0.06, 0.05, 0.05, 0.9)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.width = 330.0
	_line.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_line.render_priority = 6
	_line.outline_render_priority = 5
	_line.position.y = head + 0.12
	_line.hide()
	add_child(_line)
	_mark.texture = data.service_icon
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.fixed_size = true
	_mark.pixel_size = 0.0011
	_mark.modulate = Color(0.95, 0.72, 0.36)
	_mark.render_priority = 4
	add_child(_mark)
	Folk.changed.connect(_show_mark)
	_show_mark()


## È già lì (la base appena caricata).
func stand_at(at: Vector3, facing: float) -> void:
	global_position = at
	_goal = Vector3.INF
	_facing = facing
	rotation.y = facing
	things.show()
	_settle()


## Ci va a piedi; le sue cose le tira fuori quando è arrivata.
func walk_to(at: Vector3, facing: float) -> void:
	_goal = at
	_facing = facing
	things.hide()
	model.walk(PACE)


func say(text: String) -> void:
	if _words:
		_words.kill()
	_line.text = text
	_line.modulate.a = 0.0
	_line.outline_modulate.a = 0.0
	_line.show()
	_mark.hide()
	_words = create_tween()
	_words.tween_property(_line, ^"modulate:a", 1.0, 0.3)
	_words.parallel().tween_property(_line, ^"outline_modulate:a", 0.9, 0.3)
	_words.tween_interval(SAY_TIME)
	_words.tween_property(_line, ^"modulate:a", 0.0, 0.5)
	_words.parallel().tween_property(_line, ^"outline_modulate:a", 0.0, 0.5)
	_words.tween_callback(func() -> void:
		_line.hide()
		_show_mark())


## È al suo posto: cosa fa da fermo.
func _settle() -> void:
	model.settle()


## Ogni mezzo secondo (FolkCamp): chi cambia mestiere secondo come va la casa lo scopre qui (WoodcutterPerson).
func look_around() -> void:
	pass


func is_walking() -> bool:
	return _goal != Vector3.INF


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	var away := _player.global_position - global_position if _player else Vector3(FAR, 0.0, 0.0)
	away.y = 0.0
	var distance := away.length()
	if is_walking():
		_step(delta)
	elif distance > FAR:
		return
	_late += delta
	if distance < NEAR or _late >= SLOW:
		model.clips.advance(_late)
		_late = 0.0
	if _mark.visible:
		_mark.position.y = head + 0.3 + 0.05 * sin(_time * 2.4)
	var yaw := 0.0
	if distance < NOTICE and distance > 0.05 and not is_walking():
		yaw = wrapf(atan2(-away.x, -away.z) - rotation.y, -PI, PI)
		yaw = clampf(yaw, -HEAD_MOST, HEAD_MOST) if absf(yaw) < 2.4 else 0.0   # alle spalle: non si torce il collo
	model.look.yaw = lerpf(model.look.yaw, yaw, 1.0 - exp(-TURN * delta))


func _step(delta: float) -> void:
	var way := _goal - global_position
	way.y = 0.0
	var left := way.length()
	if left < 0.04:
		_goal = Vector3.INF
		_settle()
		var turn := create_tween()
		turn.tween_property(self, ^"rotation:y", rotation.y + wrapf(_facing - rotation.y, -PI, PI), 0.4)
		turn.tween_callback(func() -> void:
			things.show()
			settled.emit())
		return
	global_position += way / left * minf(PACE * delta, left)
	global_position.y = ground.call(global_position)
	rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-8.0 * delta))


func _show_mark() -> void:
	_mark.visible = Folk.has_news(data.id) and not _line.visible


func _on_used(_by: Node3D) -> void:
	var hud := get_tree().current_scene.get_node_or_null(^"Hud")
	if hud:
		var panel: Control = hud.open_panel(&"TraderPanel" if data.id == Folk.TRADER else &"FolkPanel")
		panel.tell(data)
