class_name WoodcutterPerson
extends Person
## Bersi (docs/folk.md): al capanno, finché c'è posto sulla catasta, spacca ciocchi con l'ascia a due mani; a catasta piena, senza
## capanno o durante un assalto si siede. I colpi sono solo da vedere: quanta legna fa lo conta il capanno (Woodcutter).

const PAUSE := Vector2(2.2, 4.2)            ## da un colpo all'altro (s), a passo pieno
const HUNGRY := 1.5                         ## senza cibo le pause sono più lunghe, come il passo
const FALL := 0.45                          ## secondi in cui le due metà cadono
const SIT_HEAD := 1.6                       ## altezza della scritta da seduto

@export var block: Node3D                   ## il ceppo su cui spacca, con le schegge
@export var seat: Node3D                    ## il ceppo su cui siede
@export var log_up: Node3D                  ## il ciocco in piedi
@export var halves: Array[Node3D] = []      ## le due metà, che partono dal posto del ciocco
@export var chop: AudioStreamPlayer3D

var busy := false
var _beat := 0.0                            ## secondi al prossimo colpo
var _blow := false                          ## l'ascia sta scendendo e non ha ancora toccato


func _settle() -> void:
	var state := Homestead.state()
	busy = _should_work(state)
	block.visible = state in [&"full", &"slow", &"working"]
	seat.visible = not busy
	model.show_held(busy)
	_line.position.y = (head if busy else SIT_HEAD) + 0.12
	_blow = false
	if busy:
		model.wait_for_blow()
		_beat = randf_range(0.6, PAUSE.y)
		_new_log()
	else:
		model.settle()


func look_around() -> void:
	if not is_walking() and _should_work(Homestead.state()) != busy:
		_settle()
	elif not is_walking() and not busy:
		block.visible = Homestead.hut() != null


func _should_work(state: StringName) -> bool:
	return state in [&"slow", &"working"] and not Raid.running(get_tree())


func _process(delta: float) -> void:
	super(delta)
	if not busy or is_walking() or not is_instance_valid(_player) or _player.global_position.distance_to(global_position) > FAR:
		return
	_beat -= delta
	if _beat <= 0.0:
		model.strike_blow()
		_blow = true
		_beat = model.blow_length() + randf_range(PAUSE.x, PAUSE.y) * (HUNGRY if Homestead.fed <= 0 else 1.0)
	elif _blow and model.blow_landed():
		_blow = false
		_split()
	elif not _blow and model.blow_over():
		model.wait_for_blow()
		get_tree().create_timer(0.9).timeout.connect(_new_log)


## L'ascia tocca: il ciocco si apre e le due metà cadono ai lati.
func _split() -> void:
	chop.play()
	log_up.hide()
	for i in halves.size():
		var half := halves[i]
		var side := -1.0 if i == 0 else 1.0
		half.show()
		half.transform = Transform3D(Basis(Vector3.UP, PI if i == 0 else 0.0), log_up.position)
		var fall := create_tween().set_parallel()
		fall.tween_property(half, ^"position", Vector3(side * 0.52, 0.09, log_up.position.z + side * 0.07), FALL).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fall.tween_property(half, ^"rotation:z", -side * 1.45, FALL)


## Porta via le metà e ne mette su un altro.
func _new_log() -> void:
	for half in halves:
		half.hide()
	if log_up.visible:
		return
	log_up.show()
	log_up.scale = Vector3.ONE * 0.05
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(log_up, ^"scale", Vector3.ONE, 0.3)
