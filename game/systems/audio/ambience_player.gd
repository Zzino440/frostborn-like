class_name AmbiencePlayer
extends Node
## Suoni d'ambiente di una mappa, a strati: un letto in loop (vento), raffiche ogni tanto
## e canti di uccelli in punti casuali attorno alla camera. Ogni mappa mette i suoi suoni;
## uno strato lasciato vuoto non suona (es. niente uccelli in un dungeon).
## Il volume generale si regola sul bus "Ambience" (default_bus_layout.tres).
## Le raffiche passano dal bus "Gust": il nodo Wind ne misura il volume e muove alberi e particelle.

const GROUP := &"ambience_player"
const Keeper := preload("res://game/systems/audio/sound_keeper.gd")
## La pioggia, uguale in ogni terra: parte solo dove piove (`set_rain`). Volume a pioggia piena, e quanti dB in meno se è appena.
const RAIN := "res://assets/third_party/darkworld/rain/amb_rain_loop.ogg"
const RAIN_DB := Vector2(-1.0, 16.0)
const SHELTER := 0.8                   ## da tanta pioggia in su gli uccelli stanno al riparo; con meno cantano più di rado

@export_group("Letto")
@export var bed: AudioStream
@export var bed_volume_db := -4.0
## Il letto sale e scende piano di questi dB, per non restare piatto.
@export var bed_drift_db := 2.0

@export_group("Raffiche")
@export var gusts: Array[AudioStream] = []
## Secondi di pausa tra una raffica e l'altra (minimo, massimo).
@export var gust_pause := Vector2(15.0, 40.0)

@export_group("Uccelli")
@export var birds: Array[AudioStream] = []
## Secondi di silenzio tra un uccello e l'altro (minimo, massimo).
@export var bird_pause := Vector2(8.0, 24.0)
## Distanza dalla camera in metri (minimo, massimo): più lontano = più piano e ovattato.
@export var bird_distance := Vector2(6.0, 24.0)
## Probabilità che lo stesso uccello canti di nuovo subito dopo, dallo stesso punto.
@export_range(0.0, 1.0) var bird_repeat_chance := 0.2

@export_group("Nemici")
## Secondi di silenzio tra il verso da fermo di un nemico e quello di un altro, in tutta la mappa (minimo, massimo): uno alla volta,
## quanti che siano. Ringhi d'avviso, colpi e morti non aspettano.
@export var call_pause := Vector2(25.0, 50.0)

var _bed: AudioStreamPlayer
var _gust: AudioStreamPlayer
var _bird: AudioStreamPlayer3D
var _gust_timer: Timer
var _bird_timer: Timer
var _last_gust := -1
var _last_bird := -1
var _gust_bag: Array[int] = []
var _bird_bag: Array[int] = []
var _calls_from := 0                   ## tick di fisica da cui un nemico può di nuovo farsi sentire
var _quiet := false
var _bed_tween: Tween
var _rain: AudioStreamPlayer
var _rain_tween: Tween
var _raining := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_hush(randf_range(call_pause.x * 0.3, call_pause.x))
	if bed:
		if bed is AudioStreamOggVorbis:
			bed.loop = true
		_bed = AudioStreamPlayer.new()
		_bed.bus = &"Ambience"
		_bed.stream = bed
		_bed.volume_db = -40.0
		add_child(_bed)
		_bed.play(randf() * bed.get_length())
		_drift(4.0)
	if not gusts.is_empty():
		_gust = AudioStreamPlayer.new()
		_gust.bus = &"Gust"   # bus che manda su Ambience; il suo analizzatore fa vedere la raffica (Wind)
		add_child(_gust)
		_gust_timer = _timer(_play_gust, randf_range(8.0, gust_pause.x))
	if not birds.is_empty():
		_bird = AudioStreamPlayer3D.new()
		_bird.bus = &"Ambience"
		_bird.unit_size = 8.0
		_bird.max_db = 0.0
		add_child(_bird)
		_bird_timer = _timer(_play_bird, randf_range(2.0, 5.0))


func _timer(callback: Callable, first_wait: float) -> Timer:
	var t := Timer.new()
	t.one_shot = true
	t.timeout.connect(callback)
	add_child(t)
	t.start(first_wait)
	return t


func _drift(time: float) -> void:
	var target := -60.0 if _quiet else bed_volume_db + randf_range(-bed_drift_db, bed_drift_db)
	_bed_tween = create_tween()
	_bed_tween.tween_method(Keeper.slide.bind(_bed, target), _bed.volume_db, target, time).set_trans(Tween.TRANS_SINE)
	if not _quiet:
		_bed_tween.tween_callback(_drift.bind(randf_range(8.0, 18.0)))


## Tace (davanti alla porta di un re), o riprende: il letto sfuma, raffiche e versi aspettano; quello che sta già suonando finisce da sé.
func set_silenced(on: bool, time := 2.0) -> void:
	_quiet = on
	for timer: Timer in [_gust_timer, _bird_timer]:
		if timer:
			timer.paused = on
	if _bed:
		_bed_tween.kill()
		_drift(time)


## Quanto piove, 0–1 (Ambience, anche a metà di una dissolvenza).
func set_rain(amount: float) -> void:
	if amount == _raining:
		return
	_raining = amount
	if not _rain:
		_rain = AudioStreamPlayer.new()
		_rain.bus = &"Ambience"
		_rain.stream = load(RAIN)
		(_rain.stream as AudioStreamOggVorbis).loop = true
		_rain.volume_db = -50.0
		add_child(_rain)
	if not _rain.playing:
		_rain.play(randf() * _rain.stream.get_length())
	if _rain_tween:
		_rain_tween.kill()
	var target := RAIN_DB.x - RAIN_DB.y * (1.0 - amount) if amount > 0.0 else -50.0
	_rain_tween = create_tween()
	_rain_tween.tween_method(Keeper.slide.bind(_rain, target), _rain.volume_db, target, 2.0)
	if amount <= 0.0:
		_rain_tween.tween_callback(_rain.stop)


## Altri versi e altre raffiche al posto dei soliti (un tumulo diverso dall'altro): valgono dal prossimo. Chi è vuoto resta com'è.
func dress(new_birds: Array[AudioStream], new_gusts: Array[AudioStream]) -> void:
	if not new_birds.is_empty():
		birds = new_birds
		_last_bird = -1
		_bird_bag.clear()
	if not new_gusts.is_empty():
		gusts = new_gusts
		_last_gust = -1
		_gust_bag.clear()


## Una raffica adesso (entrando nella nebbia ai bordi), se non ne sta già passando una.
func blow() -> void:
	if _gust and not _gust.playing:
		_play_gust()


func _play_gust() -> void:
	_last_gust = _pick(gusts.size(), _last_gust, _gust_bag)
	_gust.stream = gusts[_last_gust]
	_gust.volume_db = randf_range(-6.0, -1.0)
	_gust.play()
	_gust_timer.start(_gust.stream.get_length() + randf_range(gust_pause.x, gust_pause.y))


func _play_bird() -> void:
	if _raining > SHELTER:
		_bird_timer.start(bird_pause.y)
		return
	var same_bird := _last_bird >= 0 and randf() < bird_repeat_chance
	var camera := get_viewport().get_camera_3d()
	if camera and not same_bird:
		var angle := randf() * TAU
		var dist := randf_range(bird_distance.x, bird_distance.y)
		_bird.global_position = camera.global_position + Vector3(cos(angle), 0.0, sin(angle)) * dist
	_last_bird = _pick(birds.size(), _last_bird, _bird_bag)
	_bird.stream = birds[_last_bird]
	_bird.pitch_scale = randf_range(0.94, 1.07)
	_bird.play()
	var pause := randf_range(0.5, 1.5) if same_bird else randf_range(bird_pause.x, bird_pause.y)
	_bird_timer.start(_bird.stream.get_length() + pause * (1.0 + 2.0 * _raining))


## Gli uccelli tacciono, fino alla prossima mappa: c'è qualcosa in giro (Hunt).
func quiet_birds() -> void:
	if _bird_timer:
		_bird_timer.stop()


## Un nemico vuole fare il suo verso da fermo: sì se la mappa tace da abbastanza, e il turno è preso.
func take_call() -> bool:
	if Engine.get_physics_frames() < _calls_from:
		return false
	_hush(randf_range(call_pause.x, call_pause.y))
	return true


func _hush(seconds: float) -> void:
	_calls_from = Engine.get_physics_frames() + int(seconds * Engine.physics_ticks_per_second)


## Indice a caso: prima di risentirne uno passano tutti gli altri (`bag` = quelli che mancano al giro), mai due volte di fila.
func _pick(count: int, last: int, bag: Array[int]) -> int:
	if bag.is_empty():
		bag.assign(range(count))
		bag.shuffle()
		if count > 1 and bag.back() == last:
			bag.push_front(bag.pop_back())
	return bag.pop_back()
