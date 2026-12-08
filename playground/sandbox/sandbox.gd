extends Node3D
## Sandbox: mette in mano al personaggio l'oggetto scelto nell'Inspector.
## La presa viene dal punto "Grip" dell'oggetto e dal punto di presa della mano (CharacterModel.hand_socket).

@export var held_item: PackedScene


func _ready() -> void:
	if held_item:
		$Player/Visual/CharacterModel.hold(held_item.instantiate())
