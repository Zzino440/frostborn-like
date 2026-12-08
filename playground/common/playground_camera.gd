extends Camera3D
## Camera di prova per il playground: guarda dall'alto con un angolo fisso (come la camera di gioco prevista)
## e si sposta sul terreno. Non è la camera del gioco (quella andrà in game/player/).
## PC: WASD/frecce o trascina col mouse per spostarti, rotella per lo zoom.
## Touch: trascina con un dito, pizzica con due per lo zoom.

@export var pitch_deg := 55.0          ## inclinazione verso il basso
@export var distance := 14.0           ## distanza dal punto guardato (zoom)
@export var min_distance := 6.0
@export var max_distance := 40.0
@export var pan_speed := 12.0          ## metri al secondo con la tastiera

var focus := Vector3.ZERO              ## punto del terreno al centro dello schermo
var _touches := {}


func _process(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	dir += Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	focus += Vector3(dir.x, 0.0, dir.y).limit_length(1.0) * pan_speed * delta * distance / 14.0
	var back := Vector3(0.0, sin(deg_to_rad(pitch_deg)), cos(deg_to_rad(pitch_deg)))
	global_position = focus + back * distance
	look_at(focus)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.1)
	elif event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_drag(event.relative)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		if _touches.size() >= 2:
			var other: Vector2 = _touches[_touches.keys().filter(func(k): return k != event.index)[0]]
			var before := other.distance_to(_touches[event.index])
			var after := other.distance_to(event.position)
			if after > 1.0:
				_zoom(before / after)
		else:
			_drag(event.relative)
		_touches[event.index] = event.position
	elif event is InputEventMagnifyGesture:
		_zoom(1.0 / event.factor)


func _zoom(f: float) -> void:
	distance = clampf(distance * f, min_distance, max_distance)


func _drag(rel: Vector2) -> void:
	# Metri per pixel circa costanti a schermo: il terreno segue il dito.
	var m := distance * 0.0018
	focus -= Vector3(rel.x, 0.0, rel.y / sin(deg_to_rad(pitch_deg))) * m
