class_name Lightning
extends Node
## I lampi del temporale (docs/world.md → «Pioggia»): ogni tanto il cielo si accende due volte di fila, il tuono arriva dopo, più tardi
## e più basso se è lontano. Solo luce: la scrive Ambience (`flash`). La crea lei dove `AtmosphereData.thunder` lo chiede.

const PAUSE := Vector2(13.0, 32.0)     ## secondi da un lampo all'altro, a temporale pieno
const AWAY := Vector2(0.5, 3.2)        ## …e dal lampo al tuono
## Per esteso, non col nome composto: l'APK tiene solo i suoni che trova citati (tools/godot/export_android.sh).
const THUNDER: Array[AudioStream] = [
	preload("res://assets/third_party/darkworld/rain/amb_thunder_01.ogg"),
	preload("res://assets/third_party/darkworld/rain/amb_thunder_02.ogg"),
	preload("res://assets/third_party/darkworld/rain/amb_thunder_03.ogg"),
]

var power := 0.0:                      ## 0–1
	set(value):
		if power <= 0.0 and value > 0.0:
			_left = randf_range(3.0, 7.0)
		power = value
		set_process(value > 0.05)

var _left := 0.0
var _last := 0
var _sky: Node3D


func _init(sky: Node3D) -> void:
	_sky = sky


func _process(delta: float) -> void:
	_left -= delta * power
	if _left <= 0.0:
		_left = randf_range(PAUSE.x, PAUSE.y)
		strike(randf())


## Un lampo adesso: `far` 0 = sopra la testa, 1 = oltre i monti.
func strike(far: float) -> void:
	var bright := lerpf(1.0, 0.45, far)
	var light := create_tween()
	for step: Array in [[bright, 0.04], [bright * 0.25, 0.07], [bright * 0.8, 0.04], [0.0, 0.45]]:
		light.tween_property(_sky, ^"flash", step[0], step[1])
	_last = (_last + randi_range(1, 2)) % 3
	var clap := AudioStreamPlayer.new()
	clap.stream = THUNDER[_last]
	clap.bus = &"Ambience"
	clap.volume_db = lerpf(5.0, -5.0, far)
	clap.pitch_scale = randf_range(0.92, 1.06)
	clap.finished.connect(clap.queue_free)
	add_child(clap)
	get_tree().create_timer(lerpf(AWAY.x, AWAY.y, far), false).timeout.connect(clap.play)
