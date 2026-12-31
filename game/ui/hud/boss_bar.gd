extends Control
## Barra di un re o di un nemico col nome (GameEvents.boss_started / boss_ended): nome sopra, vita larga al centro in alto con una
## losanga dove cambia fase (accesa finché ci deve ancora arrivare), e la parte appena persa che si svuota in ritardo. Mentre c'è, sopra la sua testa non compare
## quella piccola (`BAR_META` sulla sua Health, TargetBar).

const BAR_META := &"boss_bar"
const FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const FONT_SIZE := 28
const LINE := 11.0
const SLANT := 6.0
const PAST := Color(0.35, 0.4, 0.44)   ## losanga di una fase già passata
const OPEN_TIME := 0.45
const LOST_WAIT := 0.35

var _health: Health
var _marks: Array[float] = []
var _open := 0.0                       ## 0 → 1: la barra si apre dal centro
var _shown := 1.0                      ## quota disegnata piena
var _ghost := 1.0                      ## quota che si svuota in ritardo
var _name := ""
var _tween: Tween
var _ink := Ink.new()


func _ready() -> void:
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
	_name = health.display_name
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
	var width := (size.x - SLANT) * _open
	var line := Rect2((size.x - SLANT - width) * 0.5, size.y - LINE - 4.0, width, LINE)
	frame(_ink, size)
	_ink.life(line, SLANT, _shown, _ghost)
	for mark in _marks:
		_ink.gem(line.position + Vector2(width * mark + SLANT * 0.5, LINE * 0.5), 8.5, Color(Ink.NIGHT, 0.8))
		_ink.gem(line.position + Vector2(width * mark + SLANT * 0.5, LINE * 0.5), 6.0, Ink.TEXT if _shown > mark else PAST)
	_ink.draw(self)
	Ink.write(self, FONT, Vector2(0.0, 27.0), _name, FONT_SIZE, Ink.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x)


## L'ombra morbida dietro nome e linea: si leggono sulla neve. Anche per la barra del fuoco (RaidBar).
static func frame(ink: Ink, area: Vector2) -> void:
	ink.picture(preload("res://assets/ui/kit/kit_glow.tres"), Rect2(-70.0, -36.0, area.x + 140.0, area.y + 72.0), Color(Ink.NIGHT, 0.5))
