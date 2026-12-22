extends Control
## Barra di un re o di un nemico col nome (GameEvents.boss_started / boss_ended): nome sopra, vita larga al centro in alto con una
## tacca dove cambia fase, e dietro la parte appena persa che si svuota in ritardo. Mentre c'è, sopra la sua testa non compare
## quella piccola (`BAR_META` sulla sua Health, TargetBar).

const BAR_META := &"boss_bar"
const BAR_HEIGHT := 18.0
const FILL := Color(0.75, 0.24, 0.2)
const LOST := Color(0.95, 0.86, 0.72, 0.85)
const BACK := Color(0.07, 0.09, 0.11, 0.86)
const EDGE := Color(0.85, 0.75, 0.52, 0.75)
const OPEN_TIME := 0.45
const LOST_WAIT := 0.35

var _health: Health
var _marks: Array[float] = []
var _open := 0.0                       ## 0 → 1: la barra si apre dal centro
var _shown := 1.0                      ## quota disegnata piena
var _ghost := 1.0                      ## quota che si svuota in ritardo
var _name := Label.new()
var _tween: Tween


func _ready() -> void:
	_name.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_override(&"font", preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf"))
	_name.add_theme_font_size_override(&"font_size", 26)
	_name.add_theme_color_override(&"font_outline_color", Color(0.04, 0.05, 0.07, 0.85))
	_name.add_theme_constant_override(&"outline_size", 7)
	add_child(_name)
	GameEvents.boss_started.connect(_on_started)
	GameEvents.boss_ended.connect(_on_ended)
	GameEvents.place_entered.connect(func(_place: Resource) -> void: _drop())
	hide()


func _on_started(enemy: Node3D) -> void:
	var health := Health.of(enemy)
	if not health or health == _health:
		return
	_drop()
	_health = health
	health.set_meta(BAR_META, true)
	health.health_changed.connect(_on_health_changed)
	_name.text = health.display_name
	var data: EnemyData = enemy.data
	_marks.assign(data.phases if &"phases" in data else ([0.5] if data.rank == EnemyData.Rank.BOSS else []))
	_shown = health.health / health.max_health
	_ghost = _shown
	_open = 0.0
	modulate.a = 0.0
	show()
	_restart()
	_tween.set_parallel().tween_property(self, ^"modulate:a", 1.0, OPEN_TIME * 0.6)
	_tween.tween_method(func(value: float) -> void:
		_open = value
		queue_redraw(), 0.0, 1.0, OPEN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_health_changed(health: float, max_health: float) -> void:
	var now := health / max_health
	_restart()
	_open = 1.0
	modulate.a = 1.0
	if now > _shown:                       # è tornato al suo posto e si è ripreso
		_ghost = now
	_tween.tween_method(_fill, _shown, now, 0.12)
	_tween.tween_interval(LOST_WAIT)
	_tween.tween_method(func(value: float) -> void:
		_ghost = value
		queue_redraw(), _ghost, now, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _fill(value: float) -> void:
	_shown = value
	queue_redraw()


func _on_ended(enemy: Node3D, _won: bool) -> void:
	if not is_instance_valid(_health) or _health.get_parent() != enemy:
		return
	_release()
	_restart()
	_tween.tween_interval(0.8)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.5)
	_tween.tween_callback(hide)


## Cambiata mappa, o un altro nemico al suo posto: via subito.
func _drop() -> void:
	_release()
	if _tween:
		_tween.kill()
	hide()


func _release() -> void:
	if is_instance_valid(_health):
		_health.health_changed.disconnect(_on_health_changed)
		_health.remove_meta(BAR_META)
	_health = null


func _restart() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


func _draw() -> void:
	var width := size.x * _open
	var bar := Rect2((size.x - width) * 0.5, size.y - BAR_HEIGHT, width, BAR_HEIGHT)
	draw_rect(bar.grow(2.0), BACK)
	draw_rect(Rect2(bar.position, Vector2(width * _ghost, BAR_HEIGHT)), LOST)
	draw_rect(Rect2(bar.position, Vector2(width * _shown, BAR_HEIGHT)), FILL)
	draw_rect(Rect2(bar.position, Vector2(width * _shown, BAR_HEIGHT * 0.36)), Color(1, 1, 1, 0.12))
	for mark in _marks:
		var x := bar.position.x + width * mark
		draw_line(Vector2(x, bar.position.y - 3.0), Vector2(x, bar.end.y + 3.0), EDGE, 3.0)
	draw_rect(bar.grow(2.0), EDGE, false, 1.5)
