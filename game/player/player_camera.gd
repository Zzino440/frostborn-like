extends Camera3D
## Camera di gioco: guarda il bersaglio dall'alto con angolo fisso e lo segue con un leggero ritardo.
## Nodo separato dal personaggio, così non ruota quando lui si gira.

@export var target: Node3D
@export var pitch_deg := 50.0          ## inclinazione verso il basso
@export var distance := 12.5           ## inquadratura tarata sul riferimento dell'utente (2026-12-18): PG alto ~15% dello schermo
@export var min_distance := 5.0
@export var max_distance := 30.0
@export var follow_speed := 8.0        ## più alto = segue più stretto
@export var look_height := 1.0         ## punto guardato sopra i piedi del bersaglio

const GLANCE := Vector2(0.55, 3.9)     ## sporgendosi verso un punto: parte della distanza, e metri al più
const GLANCE_IN := 0.16                ## …e di quanto si avvicina intanto (parte della distanza)
const GLANCE_EASE := 1.1               ## secondi per andare e per tornare
const NUDGE := 0.3                     ## metri della spinta più forte
const NUDGE_SPEED := 32.0              ## quanto in fretta va e torna (radianti al secondo)
const NUDGE_DAMP := 11.0               ## quanto in fretta si spegne: finita in ~0,3 s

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
var _nudge := Vector3.ZERO             ## spinta in corso (metri nel mondo), si smorza oscillando
var _nudge_time := 0.0
var _glance_at := Vector3.ZERO         ## punto verso cui si sporge (`glance`)…
var _glance := 0.0                     ## …e quanto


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


## Spinta breve lungo `direction` (sul piano): un colpo pesante, uno subito. `strength` 1 = la più forte (NUDGE metri).
func nudge(direction: Vector3, strength: float) -> void:
	if strength <= 0.05 or not Haptics.wanted(&"camera_shake"):
		return
	direction.y = 0.0
	_nudge = direction.normalized() * NUDGE * minf(strength, 1.0)
	_nudge_time = 0.0


## Per `seconds` si sporge verso `at` (un re che si alza dal sarcofago, più in su di quanto si vede), poi torna. Il PG resta inquadrato.
func glance(at: Vector3, seconds: float) -> void:
	_glance_at = at
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, ^"_glance", 1.0, GLANCE_EASE)
	tween.tween_interval(maxf(seconds - GLANCE_EASE, 0.0))
	tween.tween_property(self, ^"_glance", 0.0, GLANCE_EASE)


func _process(delta: float) -> void:
	var goal := _build_focus if _building else (target.global_position if target else _focus)
	if _glance > 0.0 and not _building:
		goal += ((_glance_at - goal) * Vector3(1, 0, 1) * GLANCE.x).limit_length(GLANCE.y) * _glance
	_focus = _focus.lerp(goal, 1.0 - exp(-follow_speed * delta))
	var look := _focus + Vector3.UP * look_height
	var back := Vector3(0.0, sin(deg_to_rad(pitch_deg)), cos(deg_to_rad(pitch_deg)))
	global_position = look + back * distance * (1.0 - GLANCE_IN * (0.0 if _building else _glance))
	look_at(look)
	if _nudge != Vector3.ZERO:
		_nudge_time += delta
		var left := exp(-NUDGE_DAMP * _nudge_time)
		global_position += _nudge * sin(_nudge_time * NUDGE_SPEED) * left
		if left < 0.02:
			_nudge = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _building:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance * 0.9, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance * 1.1, min_distance, max_distance)
