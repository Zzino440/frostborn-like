extends Control
## Barra «Il fuoco» durante un assalto (Raid), nello stile di quella dei re: quanto ne resta, le tre fiamme che contano per il
## premio, l'ondata o i secondi che mancano. Sul bordo dello schermo una freccia verso da dove arrivano, finché non si vedono.
## Chi vuole lasciare la base nel mezzo risponde qui (AskDialog).

const BossBar := preload("res://game/ui/hud/boss_bar.gd")
const FLAME := preload("res://assets/ui/icons/ui_fire.tres")
const FIRE: Array[Color] = [Color("b5541f"), Color("ee8f33"), Color("ffc46a")]
const LIT := Color("ffbd5c")
const OUT := Color(0.45, 0.5, 0.54, 0.8)
const PULSE := Color("ff6b3d")
const LOST_WAIT := 0.35
const FLAME_PX := 28.0
const ARROW_IN := 86.0                 ## distanza della freccia dal bordo dello schermo
const LOOK := 0.2                      ## ogni quanto guarda se si vede qualcuno (s)

@export var ask: AskDialog

var _raid: Raid
var _shown := 1.0
var _ghost := 1.0
var _state := ""
var _tween: Tween
var _ink := Ink.new()
var _pointing: Array[Vector3] = []     ## dove puntano le frecce
var _look_in := 0.0
var _time := 0.0


func _ready() -> void:
	add_to_group(&"raid_bar")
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
			_state = "Arrivano fra %d" % _raid.seconds_left()
		Raid.Phase.PAUSE:
			_state = "Ondata %d fra %d" % [_raid.wave + 1, _raid.seconds_left()]
		Raid.Phase.WAVE:
			_state = "Ondata %d di %d · ne restano %d" % [_raid.wave, Raid.WAVES, _raid.enemies_left()]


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
		var before := _state
		_say()
		_aim()
		if before != _state:
			queue_redraw()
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
	var line := Rect2(0.0, size.y - BossBar.LINE - 4.0, size.x - BossBar.SLANT, BossBar.LINE)
	BossBar.frame(_ink, size + Vector2(0.0, FLAME_PX))
	_ink.life(line, BossBar.SLANT, _shown, _ghost, FIRE if _shown > Raid.FLAMES[1] else Ink.LIFE)
	for i in Raid.FLAMES.size():             # ognuna sta sulla tacca sotto cui si spegne
		var x: float = line.position.x + line.size.x * Raid.FLAMES[i]
		if i > 0:
			_ink.line(Vector2(x + BossBar.SLANT + 1.0, line.position.y - 3.0), Vector2(x - 1.0, line.end.y + 3.0), 2.5, Ink.TEXT)
		_ink.picture(FLAME, Rect2(x + 6.0, line.end.y + 6.0, FLAME_PX, FLAME_PX), LIT if _shown > Raid.FLAMES[i] else OUT)
	_ink_arrows()
	_ink.draw(self)
	Ink.write(self, BossBar.FONT, Vector2(0.0, 27.0), "Il fuoco", BossBar.FONT_SIZE)
	Ink.write(self, BossBar.FONT, Vector2(0.0, 27.0), _state, BossBar.FONT_SIZE, Ink.DIM, HORIZONTAL_ALIGNMENT_RIGHT, size.x)


func _ink_arrows() -> void:
	var camera := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if _pointing.is_empty() or not camera or not player:
		return
	var middle := get_viewport().get_visible_rect().size * 0.5
	for at in _pointing:
		var to := at - player.global_position
		var way := Vector2(to.dot(camera.global_basis.x), -to.dot(camera.global_basis.y)).normalized()   # come si vede dall'alto
		var room := (middle - Vector2.ONE * ARROW_IN) / way.abs().max(Vector2.ONE * 0.001)
		_ink.arrow(middle + way * minf(room.x, room.y) - global_position, way, Color(PULSE, 0.75 + 0.25 * sin(_time * 5.0)))
