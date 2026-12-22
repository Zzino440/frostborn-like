class_name SongStone
extends StaticBody3D
## Pietra del canto: si legge una volta e insegna il suo galdr (docs/progression.md → «Galdr»). Una per terra, una in fondo a
## ogni tumulo. Già letta: resta lì, spenta.

@export var galdr: GaldrData

@onready var _use: Interactable = $Loot


func _ready() -> void:
	_use.used.connect(_on_used)
	_refresh()


func _refresh() -> void:
	_use.active = galdr != null and not get_node(^"/root/Progress").knows(galdr.id)


func _on_used(_player: Node3D) -> void:
	get_node(^"/root/Progress").learn(galdr.id)
	_refresh()
