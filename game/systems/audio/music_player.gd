class_name MusicPlayer
extends Node
## Musica di sottofondo di una mappa: suona i brani in ordine, all'infinito, e passa
## dall'uno all'altro sfumando (il nuovo entra mentre il vecchio esce).
## Il volume di sottofondo si regola sul bus "Music" (default_bus_layout.tres), non qui.

@export var tracks: Array[AudioStream] = []
## Secondi di dissolvenza incrociata tra un brano e il successivo.
@export var crossfade_time := 8.0
## Secondi di entrata del primo brano.
@export var fade_in_time := 4.0

var _players: Array[AudioStreamPlayer] = []
var _current := 0  # indice in _players
var _track := 0  # indice in tracks
var _switching := false


func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		add_child(p)
		_players.append(p)
	if not tracks.is_empty():
		_start(_players[0], tracks[0], fade_in_time)


func _process(_delta: float) -> void:
	if _switching or tracks.is_empty():
		return
	var p := _players[_current]
	if p.playing and p.stream.get_length() - p.get_playback_position() <= crossfade_time:
		_next()


func _next() -> void:
	_switching = true
	var old := _players[_current]
	_current = 1 - _current
	_track = (_track + 1) % tracks.size()
	_start(_players[_current], tracks[_track], crossfade_time)
	var t := create_tween()
	t.tween_property(old, "volume_linear", 0.0, crossfade_time).set_trans(Tween.TRANS_SINE)
	t.tween_callback(old.stop)
	t.tween_callback(func() -> void: _switching = false)


func _start(p: AudioStreamPlayer, stream: AudioStream, fade: float) -> void:
	p.stream = stream
	p.volume_linear = 0.0
	p.play()
	create_tween().tween_property(p, "volume_linear", 1.0, fade).set_trans(Tween.TRANS_SINE)
