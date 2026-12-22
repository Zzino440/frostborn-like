extends Control
## Barra «Il fuoco» durante un assalto (Raid), nello stile di quella dei re: quanto ne resta, le tre fiamme che contano per il
## premio, l'ondata o i secondi che mancano. Sul bordo dello schermo una freccia verso da dove arrivano, finché non si vedono.
## Chi vuole lasciare la base nel mezzo risponde qui (AskDialog).

const BossBar := preload("res://game/ui/hud/boss_bar.gd")
const FLAME := preload("res://assets/third_party/game_icons/campfire.svg")
const FILL := Color(0.93, 0.56, 0.2)
const LOW := Color(0.86, 0.27, 0.16)
const LIT := Color(1.0, 0.74, 0.36)
const OUT := Color(0.3, 0.33, 0.36, 0.9)
const LOST_WAIT := 0.35
const FLAME_PX := 30.0
const ARROW_IN := 86.0                 ## distanza della freccia dal bordo dello schermo
const LOOK := 0.2                      ## ogni quanto guarda se si vede qualcuno (s)

@export var ask: AskDialog

var _raid: Raid
var _shown := 1.0
var _ghost := 1.0
var _name := Label.new()
var _state := Label.new()
var _tween: Tween
var _pointing: Array[Vector3] = []     ## dove puntano le frecce
var _look_in := 0.0
var _time := 0.0


func _ready() -> void:
	add_to_group(&"raid_bar")
	for label: Label in [_name, _state]:
		label.add_theme_font_override(&"font", preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf"))
		label.add_theme_font_size_override(&"font_size", 26)
		label.add_theme_color_override(&"font_outline_color", Color(0.04, 0.05, 0.07, 0.85))
		label.add_theme_constant_override(&"outline_size", 7)
		label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		add_child(label)
	_name.text = "Il fuoco"
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ask.confirmed.connect(func() -> void:
		if is_instance_valid(_raid):
			_raid.call_off())
	set_process(false)
	hide()


## Comincia un assalto: lo segue finché dura.
func follow(raid: Raid) -> void:
	if _raid != raid:
		_raid = raid
		raid.changed.connect(_on_changed)
		raid.fire_changed.connect(_on_fire_changed)
	if _tween:
		_tween.kill()
	_shown = 1.0
	_ghost = 1.0
	modulate.a = 0.0
	show()
	set_process(true)
	create_tween().tween_property(self, ^"modulate:a", 1.0, 0.4)
	_on_changed()


func ask_to_leave(_from: Raid) -> void:
	ask.ask("Lasci il fuoco da solo?", "Se esci adesso l'assalto finisce qui, senza premio. La casa resta com'è.", "Vado via")


func _on_changed() -> void:
	if not _raid.is_running():
		if visible and is_processing():
			set_process(false)
			_pointing.clear()
			var tween := create_tween()
			tween.tween_interval(1.6)
			tween.tween_property(self, ^"modulate:a", 0.0, 0.5)
			tween.tween_callback(func() -> void: visible = _raid != null and is_instance_valid(_raid) and _raid.is_running())
		queue_redraw()
		return
	_say()
	queue_redraw()


func _say() -> void:
	match _raid.phase:
		Raid.Phase.READY:
			_state.text = "Arrivano fra %d" % _raid.seconds_left()
		Raid.Phase.PAUSE:
			_state.text = "Ondata %d fra %d" % [_raid.wave + 1, _raid.seconds_left()]
		Raid.Phase.WAVE:
			_state.text = "Ondata %d di %d · ne restano %d" % [_raid.wave, Raid.WAVES, _raid.enemies_left()]


func _on_fire_changed(left: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(value: float) -> void:
		_shown = value
		queue_redraw(), _shown, left, 0.12)
	_tween.tween_interval(LOST_WAIT)
	_tween.tween_method(func(value: float) -> void:
		_ghost = value
		queue_redraw(), _ghost, left, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _process(delta: float) -> void:
	if not is_instance_valid(_raid):       # la base non c'è più
		_raid = null
		set_process(false)
		hide()
		return
	_time += delta
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK
		_say()
		_aim()
	if not _pointing.is_empty():
		queue_redraw()


## Le frecce: prima verso da dove sbucheranno, poi verso i più vicini al fuoco se sullo schermo non c'è nessuno.
func _aim() -> void:
	var before := _pointing.size()
	_pointing.clear()
	if _raid.phase != Raid.Phase.WAVE or _raid.enemies_left() > 0 and _raid.alive().is_empty():
		_pointing.append_array(_raid.entrances())
	else:
		var near: Enemy = null
		for enemy in _raid.alive():
			if _seen(enemy.global_position):
				near = null
				break
			if not near or _far(enemy) < _far(near):
				near = enemy
		if near:
			_pointing.append(near.global_position)
	if before != _pointing.size():
		queue_redraw()


func _far(enemy: Enemy) -> float:
	return enemy.global_position.distance_squared_to(_raid.plot.hearth.global_position)


func _seen(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and not camera.is_position_behind(at) \
			and get_viewport().get_visible_rect().grow(-30.0).has_point(camera.unproject_position(at + Vector3.UP))


func _draw() -> void:
	var bar := Rect2(0.0, size.y - BossBar.BAR_HEIGHT, size.x, BossBar.BAR_HEIGHT)
	draw_rect(bar.grow(2.0), BossBar.BACK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _ghost, bar.size.y)), BossBar.LOST)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _shown, bar.size.y)), FILL if _shown > Raid.FLAMES[1] else LOW)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _shown, bar.size.y * 0.36)), Color(1, 1, 1, 0.14))
	draw_rect(bar.grow(2.0), BossBar.EDGE, false, 1.5)
	for i in Raid.FLAMES.size():             # ognuna sta sulla tacca sotto cui si spegne
		var x: float = bar.position.x + bar.size.x * Raid.FLAMES[i]
		if i > 0:
			draw_line(Vector2(x, bar.position.y - 2.0), Vector2(x, bar.end.y + 2.0), BossBar.EDGE, 2.5)
		draw_texture_rect(FLAME, Rect2(x + 6.0, bar.end.y + 5.0, FLAME_PX, FLAME_PX), false, LIT if _shown > Raid.FLAMES[i] else OUT)
	_draw_arrows()


func _draw_arrows() -> void:
	var camera := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if _pointing.is_empty() or not camera or not player:
		return
	var screen := get_viewport().get_visible_rect().size
	var middle := screen * 0.5
	var pulse := 0.75 + 0.25 * sin(_time * 5.0)
	for at in _pointing:
		var to := at - player.global_position
		var way := Vector2(to.dot(camera.global_basis.x), -to.dot(camera.global_basis.y)).normalized()   # come si vede dall'alto
		var room := (middle - Vector2.ONE * ARROW_IN) / way.abs().max(Vector2.ONE * 0.001)
		var tip := middle + way * minf(room.x, room.y) - global_position
		var side := way.orthogonal()
		var points := PackedVector2Array([tip + way * 26.0, tip - way * 16.0 + side * 30.0, tip - way * 5.0, tip - way * 16.0 - side * 30.0])
		draw_colored_polygon(points, Color(0.93, 0.36, 0.2, 0.95 * pulse))
		points.append(points[0])
		draw_polyline(points, Color(0.1, 0.02, 0.02, 0.8 * pulse), 2.5, true)
