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
## Punti (secondi) da cui può partire il primo brano, scelto a caso a ogni ingresso: inizi di sezione,
## così chi resta poco non sente sempre lo stesso pezzo. Vuoto = dall'inizio.
@export var start_points: PackedFloat32Array = []

var _players: Array[AudioStreamPlayer] = []
var _gain: Array[float] = [0.0, 0.0]  # dissolvenza di ogni player (brano che entra o esce)
var _level := 1.0  # livello di tutta la musica: 0 = zitta e in pausa (set_silenced)
var _level_tween: Tween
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
		var from := 0.0
		if not start_points.is_empty():
			from = start_points[randi() % start_points.size()]
		_start(0, tracks[0], fade_in_time, from)


func _process(_delta: float) -> void:
	for i in 2:
		_players[i].volume_linear = _gain[i] * _level
	if _switching or tracks.is_empty():
		return
	var p := _players[_current]
	if p.playing and p.stream.get_length() - p.get_playback_position() <= crossfade_time:
		_next()


## Sfuma la musica fino al silenzio e la mette in pausa (on), o la riprende da dove era (off).
func set_silenced(on: bool, time := 2.0) -> void:
	if _level_tween:
		_level_tween.kill()
	if not on:
		for p in _players:
			p.stream_paused = false
	_level_tween = create_tween()
	_level_tween.tween_property(self, "_level", 0.0 if on else 1.0, time).set_trans(Tween.TRANS_SINE)
	if on:
		_level_tween.tween_callback(func() -> void:
			for p in _players:
				p.stream_paused = true)


## Sfuma e si toglie (il nodo va prima staccato dalla scena che sta per sparire).
func fade_away(time := 2.0) -> void:
	set_silenced(true, time)
	_level_tween.tween_callback(queue_free)


func _next() -> void:
	_switching = true
	var old := _current
	_current = 1 - _current
	_track = (_track + 1) % tracks.size()
	_start(_current, tracks[_track], crossfade_time)
	var t := create_tween()
	t.tween_method(func(v: float) -> void: _gain[old] = v, _gain[old], 0.0, crossfade_time).set_trans(Tween.TRANS_SINE)
	t.tween_callback(_players[old].stop)
	t.tween_callback(func() -> void: _switching = false)


func _start(i: int, stream: AudioStream, fade: float, from := 0.0) -> void:
	_players[i].stream = stream
	_gain[i] = 0.0
	_players[i].play(from)
	create_tween().tween_method(func(v: float) -> void: _gain[i] = v, 0.0, 1.0, fade).set_trans(Tween.TRANS_SINE)
