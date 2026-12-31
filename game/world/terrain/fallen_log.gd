extends StaticBody3D
## Tronco a terra fatto da script (tools/trees/logs.py): la forma e il lato li dà il posto in cui sta, sempre gli stessi. Poggia sul
## terreno come un corpo rigido (Ground.rest); la lettiera ammucchiata ai lati il suolo lo segue da sola, nello shader del legno.

const TreeNode := preload("res://game/systems/harvest/tree_node.gd")

@export var looks: Array[PackedScene]  ## le forme, un .glb con una mesh sola ciascuna
@export var under := PackedVector2Array([Vector2(-1.1, 0), Vector2(1.1, 0)])   ## dove tocca terra: x lungo il tronco, y quanto lì sta su da solo


func _ready() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(global_position.snapped(Vector3(0.01, 0.01, 0.01)))
	var trunk: MeshInstance3D = $Model.find_children("*", "MeshInstance3D", true, false)[0]
	trunk.mesh = TreeNode.mesh_of(looks[dice.randi() % looks.size()])
	trunk.set_instance_shader_parameter(&"wind_weight", 0.0)
	($Model as Node3D).scale.z = -1.0 if dice.randf() < 0.5 else 1.0
