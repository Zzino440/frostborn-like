class_name WorldMapCamera
extends Camera3D
## Camera della mappa del mondo: guarda il plastico dall'alto con inclinazione fissa, si sposta trascinando, lo zoom è
## la distanza. Il punto guardato resta dentro `bounds`; durante il viaggio segue `follow` (il segnalino).
## Coordinate locali alla mappa del mondo (il plastico sta lontano dal centro del mondo).

@export var pitch_deg := 52.0
@export var distance := 30.0
@export var min_distance := 14.0
@export var max_distance := 42.0
@export var bounds := Rect2(-16, -14, 32, 28)   ## XZ dove può stare il punto guardato
@export var smooth := 10.0

var focus := Vector3.ZERO
var follow: Node3D


func _ready() -> void:
	_place(1.0)


## Spostamento di `screen_delta` pixel: il plastico segue il dito.
func pan(screen_delta: Vector2) -> void:
	var per_pixel := 2.0 * distance * tan(deg_to_rad(fov) * 0.5) / get_viewport().get_visible_rect().size.y
	focus -= Vector3(screen_delta.x, 0, screen_delta.y / sin(deg_to_rad(pitch_deg))) * per_pixel
	_clamp()


func zoom_by(factor: float) -> void:
	distance = clampf(distance * factor, min_distance, max_distance)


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
