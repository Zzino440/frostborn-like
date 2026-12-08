extends CharacterBody3D
## Personaggio giocante: si muove sul piano rispetto alla camera e si gira verso la direzione di marcia.
## Input: azioni move_left/right/up/down (WASD/frecce su PC, VirtualJoystick su touch).

@export var speed := 4.5               ## metri al secondo
@export var acceleration := 30.0
@export var turn_speed := 12.0         ## quanto in fretta si gira verso la direzione di marcia

@onready var visual: Node3D = $Visual  ## tutto ciò che si vede (ruota da solo, la collisione resta ferma)
@onready var model: CharacterModel = $Visual/CharacterModel

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0.0, input.y)
	if model.is_striking():
		dir = Vector3.ZERO
		velocity.x = 0
		velocity.z = 0
	var cam := get_viewport().get_camera_3d()
	if cam:
		dir = dir.rotated(Vector3.UP, cam.global_rotation.y)

	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()
	model.set_move_speed(Vector2(velocity.x, velocity.z).length())

	if dir.length_squared() > 0.01:
		var yaw := atan2(-dir.x, -dir.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-turn_speed * delta))
