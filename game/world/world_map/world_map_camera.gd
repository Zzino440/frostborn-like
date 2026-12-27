class_name WorldMapCamera
extends Camera3D
## Camera della mappa del mondo: guarda il plastico dall'alto con inclinazione fissa, si sposta trascinando, lo zoom è
## la distanza. Il punto guardato resta dentro `bounds`; durante il viaggio segue `follow` (il segnalino).
## Coordinate locali alla mappa del mondo (il plastico sta lontano dal centro del mondo).

const THRESHOLD := 0.7           ## m dalla porta a cui finisce `dive`

@export var pitch_deg := 52.0
@export var distance := 30.0
@export var min_distance := 14.0
@export var max_distance := 42.0
@export var bounds := Rect2(-16, -14, 32, 28)   ## XZ dove può stare il punto guardato
@export var smooth := 10.0

var focus := Vector3.ZERO
var follow: Node3D
var _move: Tween                 ## una mossa da sola (`pull_back`, `dive`)


func _ready() -> void:
	_place(1.0)


## Spostamento di `screen_delta` pixel: il plastico segue il dito.
func pan(screen_delta: Vector2) -> void:
	var per_pixel := 2.0 * distance * tan(deg_to_rad(fov) * 0.5) / get_viewport().get_visible_rect().size.y
	focus -= Vector3(screen_delta.x, 0, screen_delta.y / sin(deg_to_rad(pitch_deg))) * per_pixel
	_clamp()


func zoom_by(factor: float) -> void:
	if _move:
		_move.kill()                 # chi zooma comanda
	distance = clampf(distance * factor, min_distance, max_distance)


## Uscendo da un tumulo: parte vicina a quel che guarda e si allontana fino a dove sta di solito.
func pull_back(from: float, time: float) -> void:
	var usual := distance
	distance = from
	_place(1.0)
	_move = create_tween()
	_move.tween_property(self, ^"distance", usual, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.4)


## Entrando in un tumulo: scende verso `door`, prima dall'alto e solo alla fine rasoterra. Si avvicina a passi in proporzione (ogni istante
## una parte di quel che manca), così la porta cresce sempre più svelta e non arriva tutta nell'ultimo fotogramma.
func dive(door: Vector3, time: float) -> void:
	if _move:
		_move.kill()
	follow = null
	smooth = 40.0
	var from := distance
	_move = create_tween().set_parallel().set_ease(Tween.EASE_IN)
	_move.tween_property(self, ^"focus", door, time * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move.tween_method(func(t: float) -> void: distance = from * pow(THRESHOLD / from, t), 0.0, 1.0, time).set_trans(Tween.TRANS_QUAD)
	_move.tween_property(self, ^"pitch_deg", 12.0, time).set_trans(Tween.TRANS_CUBIC)
	await _move.finished


func _process(delta: float) -> void:
	if follow:
		focus = follow.position
		_clamp()
	_place(1.0 - exp(-smooth * delta))


func _place(weight: float) -> void:
	var p := deg_to_rad(pitch_deg)
	var want := focus + Vector3(0, sin(p), cos(p)) * distance
	position = position.lerp(want, weight)
	rotation = Vector3(-p, 0, 0)


func _clamp() -> void:
	focus.x = clampf(focus.x, bounds.position.x, bounds.end.x)
	focus.z = clampf(focus.z, bounds.position.y, bounds.end.y)
