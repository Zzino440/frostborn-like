extends CharacterBody3D
## Personaggio giocante: si muove sul piano rispetto alla camera e si gira verso la direzione di marcia.
## Input: azioni move_left/right/up/down (WASD/frecce su PC, VirtualJoystick su touch).

@export var speed := 4.5               ## metri al secondo
@export var acceleration := 30.0
@export var turn_speed := 12.0         ## quanto in fretta si gira verso la direzione di marcia

signal held_changed(item: ItemData)

@onready var visual: Node3D = $Visual  ## tutto ciò che si vede (ruota da solo, la collisione resta ferma)
@onready var model: CharacterModel = $Visual/CharacterModel
@onready var inventory: Inventory = $Inventory

var held: ItemData                     ## oggetto in mano (null = mani vuote)
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


## Mette in mano un oggetto dello zaino (null = mani vuote). Non a metà colpo.
func hold_item(item: ItemData) -> void:
	if model.is_striking() or (item and not item.can_hold()):
		return
	held = item
	if item and item.strike:
		model.set_strike_animation(item.strike)
	model.hold(item.held_scene.instantiate() if item else null)
	held_changed.emit(held)


## Pulsante Attacco: colpisce solo con un'arma in mano. Gli attrezzi colpiscono dal pulsante contestuale (da fare).
func can_attack() -> bool:
	return held != null and held.kind == ItemData.Kind.WEAPON and held.strike != null


func attack() -> void:
	if can_attack():
		model.strike()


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
