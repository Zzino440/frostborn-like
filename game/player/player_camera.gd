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

var _focus := Vector3.ZERO


func _ready() -> void:
	if target:
		_focus = target.global_position


func _process(delta: float) -> void:
	if target:
		_focus = _focus.lerp(target.global_position, 1.0 - exp(-follow_speed * delta))
	var look := _focus + Vector3.UP * look_height
	var back := Vector3(0.0, sin(deg_to_rad(pitch_deg)), cos(deg_to_rad(pitch_deg)))
	global_position = look + back * distance
	look_at(look)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance * 0.9, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance * 1.1, min_distance, max_distance)
