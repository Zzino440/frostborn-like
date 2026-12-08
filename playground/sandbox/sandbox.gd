extends Node3D
## Sandbox: mette in mano al personaggio l'oggetto scelto nell'Inspector.
## La presa è provvisoria (ogni .glb ha l'origine al centro della base): sposta/ruota qui finché non avremo un punto di presa per oggetto.

@export var held_item: PackedScene
@export var grip_offset := Vector3(0.0, -0.2, 0.0)  ## l'oggetto scende di 20 cm: la mano lo tiene sopra la base
@export var grip_rotation_deg := Vector3(0.0, 90.0, 0.0)


func _ready() -> void:
	if held_item:
		var item := held_item.instantiate() as Node3D
		item.position = grip_offset
		item.rotation_degrees = grip_rotation_deg
		$Player/Visual/HandR.add_child(item)
