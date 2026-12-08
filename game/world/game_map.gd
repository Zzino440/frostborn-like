class_name GameMap
extends Node3D
## Radice di una mappa (base o zona): il terreno, gli oggetti e il bordo di nebbia.
## Non contiene il personaggio: lo porta main, che resta lo stesso da una mappa all'altra.

signal exit_reached

@onready var terrain: Terrain3D = $Terrain3D
@onready var spawn_point: Marker3D = $SpawnPoint


func _ready() -> void:
	$MapEdge.exit_reached.connect(func(_body: Node3D) -> void: exit_reached.emit())


## Mette il personaggio al punto di partenza e fa seguire a lui la collisione del terreno.
func enter(player: Node3D) -> void:
	terrain.collision_target = player
	var p := spawn_point.global_position
	player.global_position = Vector3(p.x, terrain.data.get_height(p) + 0.1, p.z)
