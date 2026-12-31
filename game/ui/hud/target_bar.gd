class_name TargetBar
extends Control
## Barra della vita del bersaglio agganciato, sopra la sua testa: nome a sinistra, «vita / massimo» a destra, sotto la linea inclinata
## della vita del PG (Vitals), più piccola, con la parte appena persa che si svuota in ritardo. Una sola per tutto il gioco: segue
## il bersaglio del Player (`enemy_target_changed`) e si aggiorna con `Health.health_changed`.

const FONT := preload("res://assets/fonts/barlow/BarlowCondensed-Medium.ttf")
const FONT_SIZE := 19
const WIDTH := 144.0                   ## al minimo: con un nome lungo («Guardiano caduto») la linea si allarga
const HEIGHT := 31.0
const LINE := 6.0
const SLANT := 3.0
const NAMED := Ink.ICE                 ## un draugr che si ricorda come si chiama (Fifty): il colore di Ásta
const TWEEN_TIME := 0.12               ## la linea scende…
const LOST_WAIT := 0.25                ## …e dopo un attimo la segue quello che si è perso

var _target: Health
var _name := ""
var _tint := Color.WHITE
var _shown := 1.0
var _ghost := 1.0
var _tween: Tween
var _ink := Ink.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func show_target(health: Health) -> void:
	if is_instance_valid(_target):
		_target.health_changed.disconnect(_on_health_changed)
	_target = health
	if not health:
		hide()
		return
	health.health_changed.connect(_on_health_changed)
	_name = health.display_name
	_tint = NAMED if Saga.fifty.has_name(health.get_parent()) else Ink.TEXT
	if _tween:
		_tween.kill()
	_shown = health.health / health.max_health
	_ghost = _shown
	_measure()
	_process(0.0)


func _on_health_changed(health: float, max_health: float) -> void:
	var now := health / max_health
	_ghost = maxf(_ghost, now) if now < _shown else now
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(value: float) -> void:
		_shown = value
		queue_redraw(), _shown, now, TWEEN_TIME)
	_tween.tween_interval(LOST_WAIT)
	_tween.tween_method(func(value: float) -> void:
		_ghost = value
		queue_redraw(), _ghost, now, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_measure()


func _numbers() -> String:
	return "%d / %d" % [ceili(_target.health), ceili(_target.max_health)]


func _measure() -> void:
	size = Vector2(maxf(_wide(_name) + _wide(_numbers()) + 14.0, WIDTH), HEIGHT)
	queue_redraw()


static func _wide(text: String) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x


func _draw() -> void:
	if not is_instance_valid(_target):
		return
	_ink.life(Rect2(0.0, HEIGHT - LINE, size.x - SLANT, LINE), SLANT, _shown, _ghost)
	_ink.draw(self)
	Ink.write(self, FONT, Vector2(0.0, 18.0), _name, FONT_SIZE, _tint)
	Ink.write(self, FONT, Vector2(0.0, 18.0), _numbers(), FONT_SIZE, Ink.DIM, HORIZONTAL_ALIGNMENT_RIGHT, size.x)


## Segue la testa del bersaglio sullo schermo; sparisce se è dietro la camera.
func _process(_delta: float) -> void:
	if not is_instance_valid(_target):
		if visible:
			show_target(null)
		return
	var camera := get_viewport().get_camera_3d()
	var head := (_target.get_parent() as Node3D).global_position + Vector3.UP * _target.bar_height
	visible = camera != null and not camera.is_position_behind(head) and not _target.has_meta(&"boss_bar")   # un re ha la sua barra in alto
	if visible:
		position = (camera.unproject_position(head) - Vector2(size.x * 0.5, size.y)).round()
