extends CanvasLayer
## La porta ad anelli vista da vicino: una camera ferma davanti, si tocca un anello e gira. In basso i segni letti sulle lastre,
## da fuori a dentro; quelli non trovati restano vuoti. Si chiude col pulsante, col tasto Indietro o quando la porta si apre.

const DISTANCE := 4.6
const RING_NAMES: Array[String] = ["Anello di fuori", "Anello di mezzo", "Anello di dentro"]

var _door: RingDoor
var _player: Node3D
var _camera := Camera3D.new()
var _back: Camera3D
var _hud: CanvasLayer
var _closed := false

@onready var _slots: HBoxContainer = %Signs


func _ready() -> void:
	add_to_group(&"overlay")
	%Close.pressed.connect(close)


func open(door: RingDoor, player: Node3D) -> void:
	_door = door
	_player = player
	_player.frozen = true
	_back = get_viewport().get_camera_3d()
	door.add_child(_camera)
	_camera.fov = 40.0
	_camera.position = Vector3(0.0, RingDoor.R + 0.55, DISTANCE)
	_camera.look_at(door.to_global(Vector3(0.0, RingDoor.R + 0.2, 0.0)))
	_camera.current = true
	(_player.get(&"visual") as Node3D).visible = false
	_hud = get_tree().current_scene.get_node_or_null(^"Hud") if get_tree().current_scene else null
	if _hud:
		_hud.hide()
	door.opened.connect(close)
	Health.of(player).died.connect(close)
	for i in 3:
		var slot := _slots.get_child(i)
		slot.get_node(^"Name").text = RING_NAMES[i]
		slot.get_node(^"Sign").texture = BarrowKit.SIGNS[door.answer[i]] if door.known[i] else null
		slot.get_node(^"Unknown").visible = not door.known[i]


## La mappa se ne va mentre la si guarda (morte, ritorno a casa): il PG e l'HUD tornano comunque.
func _exit_tree() -> void:
	close()


## Tasto Indietro del telefono (main): come il pulsante di chiusura.
func go_back() -> void:
	close()


func close() -> void:
	if _closed or _player == null:
		return
	_closed = true
	if _back and is_instance_valid(_back):
		_back.current = true
	_camera.queue_free()
	(_player.get(&"visual") as Node3D).visible = true
	_player.frozen = false
	if _hud:
		_hud.show()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	var touch := event as InputEventScreenTouch
	var click := event as InputEventMouseButton
	var at := Vector2.INF
	if touch and touch.pressed:
		at = touch.position
	elif click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and click.device != InputEvent.DEVICE_ID_EMULATION:
		at = click.position
	if at == Vector2.INF:
		return
	get_viewport().set_input_as_handled()
	var origin := _camera.project_ray_origin(at)
	var plane := Plane(_door.global_basis.z, _door.to_global(Vector3(0.0, RingDoor.R, 0.22)))
	var hit: Variant = plane.intersects_ray(origin, _camera.project_ray_normal(at))
	if hit is Vector3:
		var p := _door.to_local(hit)
		var ring := RingDoor.ring_at(Vector2(p.x, p.y - RingDoor.R))
		if ring >= 0:
			_door.turn(ring)
