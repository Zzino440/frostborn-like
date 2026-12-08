extends Node3D
## Scena di avvio: tiene il personaggio, la camera e l'interfaccia, e carica la mappa in cui si trova.
## Per ora c'è solo la base; uscendo nella nebbia si registra l'evento (la mappa del mondo non c'è ancora).

@export var start_map: PackedScene = preload("res://game/world/base/base.tscn")

var map: GameMap

@onready var _player: CharacterBody3D = $Player


func _ready() -> void:
	map = start_map.instantiate()
	$World.add_child(map)
	map.enter(_player)
	map.exit_reached.connect(_on_exit_reached)


func _on_exit_reached() -> void:
	print("Uscita dalla mappa: qui si aprirà la mappa del mondo")
