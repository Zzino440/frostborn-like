extends Camera3D
## Camera di gioco: guarda il bersaglio dall'alto con angolo fisso e lo segue con un leggero ritardo.
## Nodo separato dal personaggio, così non ruota quando lui si gira.

@export var target: Node3D
@export var pitch_deg := 55.0          ## inclinazione verso il basso
@export var distance := 14.5           ## inquadratura tarata sul riferimento dell'utente: PG alto ~1/9 dello schermo
@export var min_distance := 5.0
@export var max_distance := 30.0
@export var follow_speed := 8.0        ## più alto = segue più stretto
@export var look_height := 1.0         ## punto guardato sopra i piedi del bersaglio

@export_group("Costruzione")
@export var build_distance := 26.0     ## vista allargata sul recinto
@export var build_pitch_deg := 65.0
@export var build_tween := 0.4

var _focus := Vector3.ZERO
var _building := false
var _build_focus := Vector3.ZERO       ## in costruzione segue questo punto (si sposta col dito) invece del PG
var _build_area := AABB()
var _game_view := Vector2.ZERO         ## distanza e inclinazione di gioco, ripristinate all'uscita
var _tween: Tween
var _shake := 0.0                      ## scossone: ampiezza iniziale (m), durata e tempo che resta (shake)
var _shake_time := 0.0
var _shake_left := 0.0


func _ready() -> void:
	if target:
		_focus = target.global_position


## Subito sul bersaglio, senza inseguirlo (il PG messo in un punto nuovo della mappa).
func snap() -> void:
	_focus = target.global_position


## Entra o esce dalla vista di costruzione: si allarga e si alza in `build_tween` s; `area` limita lo spostamento.
func set_build_view(on: bool, area := AABB()) -> void:
	if on == _building:
		return
	_building = on
	var leaving := _tween != null and _tween.is_running()   # riaperto mentre tornava: la vista di gioco è già salvata
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if on:
		if not leaving:
			_game_view = Vector2(distance, pitch_deg)
		_build_area = area
		_build_focus = _focus
		_tween.tween_property(self, ^"distance", build_distance, build_tween)
		_tween.tween_property(self, ^"pitch_deg", build_pitch_deg, build_tween)
	else:
		_tween.tween_property(self, ^"distance", _game_view.x, build_tween)
		_tween.tween_property(self, ^"pitch_deg", _game_view.y, build_tween)


## Sposta la vista di costruzione trascinando un dito: `screen_delta` in pixel, il terreno segue il dito.
func pan(screen_delta: Vector2) -> void:
	var per_px := 2.0 * distance * tan(deg_to_rad(fov) * 0.5) / get_viewport().get_visible_rect().size.y
	_build_focus -= Vector3(screen_delta.x, 0, screen_delta.y / sin(deg_to_rad(pitch_deg))) * per_px
	_build_focus.x = clampf(_build_focus.x, _build_area.position.x, _build_area.end.x)
	_build_focus.z = clampf(_build_focus.z, _build_area.position.z, _build_area.end.z)


func _process(delta: float) -> void:
	var goal := _build_focus if _building else (target.global_position if target else _focus)
	_focus = _focus.lerp(goal, 1.0 - exp(-follow_speed * delta))
	var look := _focus + Vector3.UP * look_height
	var back := Vector3(0.0, sin(deg_to_rad(pitch_deg)), cos(deg_to_rad(pitch_deg)))
	global_position = look + back * distance
	look_at(look)
	if _shake_left > 0.0:
		_shake_left = maxf(_shake_left - delta, 0.0)
		var amp := _shake * _shake_left / _shake_time
		var t := _shake_time - _shake_left
		h_offset = sin(t * 71.0) * amp
		v_offset = sin(t * 53.0 + 1.3) * amp


## Scossone breve che si smorza (ultimo colpo, albero che tocca terra): `strength` in metri, `duration` in secondi.
## Sposta l'inquadratura (h_offset/v_offset), non la camera: il calcolo della posizione resta quello di sempre.
func shake(strength: float, duration: float) -> void:
	_shake = strength
	_shake_time = duration
	_shake_left = duration


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _building:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance * 0.9, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance * 1.1, min_distance, max_distance)
