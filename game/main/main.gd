extends Node3D
## Scena di avvio: tiene il personaggio, la camera e l'interfaccia, e carica la mappa in cui si trova.
## Per ora c'è solo la base; uscendo nella nebbia si registra l'evento (la mappa del mondo non c'è ancora).

@export var start_map: PackedScene = preload("res://game/world/base/base.tscn")
## Zaino iniziale finché non c'è la raccolta (TODO.md → "Verso il giocabile").
@export var starter_items: Dictionary[ItemData, int] = {
	preload("res://data/items/tools/tool_pickaxe_base.tres"): 1,
	preload("res://data/items/tools/tool_axe_base.tres"): 1,
	preload("res://data/items/weapons/weapon_spear_base.tres"): 1,
	preload("res://data/items/resources/res_wood_base.tres"): 140,
	preload("res://data/items/resources/res_stone_base.tres"): 45,
}

var map: GameMap

@onready var _player: CharacterBody3D = $Player


func _ready() -> void:
	for item in starter_items:
		_player.inventory.add_item(item, starter_items[item])
	$Hud.bind(_player)
	map = start_map.instantiate()
	$World.add_child(map)
	map.enter(_player)
	map.exit_reached.connect(_on_exit_reached)


func _on_exit_reached() -> void:
	print("Uscita dalla mappa: qui si aprirà la mappa del mondo")
