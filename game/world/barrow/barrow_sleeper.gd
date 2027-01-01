class_name BarrowSleeper
extends Node
## Un morto in piedi nella sua nicchia: fermo e fuori dalla vista (niente nome, niente minimappa) finché qualcuno non gli passa
## vicino, lo colpisce o un vicino di nicchia si sveglia. Allora esce, e da lì è un nemico come gli altri. Figlio del nemico.
## Chi ha giurato (`bound`, nella sala di mezzo) aspetta altro: si alza quando il PG torna con un segno della porta (Barrow).

signal woke

const NEAR := 2.9                      ## metri a cui sente chi corre
const QUIET := 1.5                     ## metri a cui sente chi va piano (joystick a metà)
const QUIET_SPEED := 2.0
const STEP_OUT := 1.45                 ## metri dalla nicchia alla stanza
const RISE := 1.0

var awake := false
var bound := false                     ## non sente chi gli passa davanti: solo un colpo, o `Barrow`
var out := Vector3.BACK                ## verso la stanza
var hears := NEAR                      ## metri a cui sente correre questo: di più lungo un corridoio (Barrow)

var _enemy: CharacterBody3D
var _player: Node3D


func _ready() -> void:
	_enemy = get_parent()
	process_mode = Node.PROCESS_MODE_PAUSABLE   # il nemico dorme, lui no
	_enemy.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE   # addormentato si può comunque colpire
	_enemy.set_physics_process(false)
	var health := Health.of(_enemy)
	health.damaged.connect(func(_amount: float, _from: Vector3) -> void: wake())
	_sleep()                               # subito: la stanza spenta si ricorda chi era bersaglio


func _sleep() -> void:
	_enemy.remove_from_group(Targeting.GROUP)
	var marker := _enemy.get_node_or_null(^"MapMarker")
	if marker:
		marker.remove_from_group(MapMarker.GROUP)
	_enemy.process_mode = Node.PROCESS_MODE_DISABLED


func _physics_process(_delta: float) -> void:
	if awake or bound or not _enemy.get_parent().can_process():       # oltre una porta chiusa non sente niente
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player")
		return
	var near := QUIET if _player.velocity.length_squared() < QUIET_SPEED * QUIET_SPEED else hears
	if _enemy.global_position.distance_squared_to(_player.global_position) < near * near:
		wake()


func wake() -> void:
	if awake:
		return
	awake = true
	woke.emit()
	_enemy.process_mode = Node.PROCESS_MODE_INHERIT
	_enemy.add_to_group(Targeting.GROUP)
	var marker := _enemy.get_node_or_null(^"MapMarker")
	if marker:
		marker.add_to_group(MapMarker.GROUP)
	BarrowKit.dust(_enemy.global_position + Vector3.UP * 1.1 + out * 0.4, Vector3(0.4, 0.7, 0.3), 16)
	BarrowKit.sound(_enemy.get_parent(), BarrowKit.WAKE, _enemy.global_position + Vector3.UP, -2.0)
	for player: AnimationPlayer in _enemy.find_children("*", "AnimationPlayer", true, false):
		if player.has_animation(_enemy.clip_walk):
			player.play(_enemy.clip_walk, 0.3)
	var tween := _enemy.create_tween()
	tween.tween_property(_enemy, ^"global_position", _enemy.global_position + out * STEP_OUT, RISE) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_join)


func _join() -> void:
	if Health.of(_enemy).is_alive():
		_enemy.home = _enemy.global_position
		_enemy.set_physics_process(true)
	queue_free()
