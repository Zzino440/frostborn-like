class_name MusicPlayer
extends Node
## Musica di sottofondo di una mappa: suona i brani in ordine, all'infinito, e passa
## dall'uno all'altro sfumando (il nuovo entra mentre il vecchio esce).
## Il volume di sottofondo si regola sul bus "Music" (default_bus_layout.tres), non qui.

const Keeper := preload("res://game/systems/audio/sound_keeper.gd")   ## non per nome: questa classe la compilano prima degli autoload

@export var tracks: Array[AudioStream] = []
## Secondi di dissolvenza incrociata tra un brano e il successivo.
@export var crossfade_time := 8.0
## Secondi di entrata del primo brano.
@export var fade_in_time := 4.0
## Punti (secondi) da cui può partire ogni brano, uno per brano nell'ordine di tracks: inizi di sezione.
## Se c'è, a ogni ingresso si sceglie a caso brano e punto (mai la stessa coppia della volta prima),
## così chi resta poco non sente sempre lo stesso pezzo; poi i brani proseguono in ordine dall'inizio.
## Vuoto = primo brano dall'inizio.
@export var start_points: Array[PackedFloat32Array] = []
## Con start_points: probabilità di partire dall'inizio (primo brano da 0) invece che da un altro punto.
## Le partenze si alternano: dopo una a metà si riparte dall'inizio, dopo due dall'inizio una a metà.
## 0 = sempre a caso tra tutti i punti (mappa del mondo).
@export_range(0.0, 1.0) var from_top_chance := 0.0

## Ultima partenza scelta per ogni scaletta (chiave: primo brano), per non ripeterla all'ingresso dopo.
static var _last_start := {}
## Partenze dall'inizio di fila per ogni scaletta (chiave: primo brano).
static var _tops := {}

var _players: Array[AudioStreamPlayer] = []
var _gain: Array[float] = [0.0, 0.0]  # dissolvenza di ogni player (brano che entra o esce)
var _level := 1.0  # livello di tutta la musica: 0 = zitta e in pausa (set_silenced)
var _level_tween: Tween
var _quiet_for := {}  # chi la vuole zitta (set_silenced): finché ne resta uno, tace
var _current := 0  # indice in _players
var _track := 0  # indice in tracks
var _switching := false


func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		add_child(p)
		_players.append(p)
	if tracks.is_empty():
		return
	var from := 0.0
	if not start_points.is_empty():
		var starts: Array[Vector2] = []  # (brano, secondi)
		for i in tracks.size():
			for s in (start_points[i] if i < start_points.size() else PackedFloat32Array([0.0])):
				starts.append(Vector2(i, s))
		var last: Variant = _last_start.get(tracks[0])
		var top := false
		if from_top_chance > 0.0:
			var tops: int = _tops.get(tracks[0], 0)
			top = tops < 2 and ((last != null and tops == 0) or randf() < from_top_chance)
			_tops[tracks[0]] = tops + 1 if top else 0
			starts.erase(Vector2.ZERO)
		if starts.size() > 1 and last != null:
			starts.erase(last)
		var pick: Vector2 = Vector2.ZERO if top else starts.pick_random()
		if not top:  # con le partenze alternate _last_start è l'ultima a metà
			_last_start[tracks[0]] = pick
		_track = int(pick.x)
		from = pick.y
	_start(0, tracks[_track], fade_in_time, from)


func _process(_delta: float) -> void:
	for i in 2:
		Keeper.slide(linear_to_db(_gain[i] * _level), _players[i], linear_to_db(_level))   # a volume fermo non scrive niente
	if _switching or tracks.is_empty():
		return
	var p := _players[_current]
	if p.playing and p.stream.get_length() - p.get_playback_position() <= crossfade_time:
		_next()


## Sfuma la musica fino al silenzio e la mette in pausa (on), o la riprende da dove era (off). `who` = chi lo chiede: riprende solo
## quando nessuno la vuole più zitta (finito uno scontro dentro una cripta, la musica della terra lì sopra deve restare ferma).
func set_silenced(on: bool, time := 2.0, who := &"map") -> void:
	var was := not _quiet_for.is_empty()
	if on:
		_quiet_for[who] = true
	else:
		_quiet_for.erase(who)
		if not _quiet_for.is_empty() or not was:
			return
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
