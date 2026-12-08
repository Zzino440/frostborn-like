class_name CharacterAppearance
extends Resource
## Aspetto del personaggio: ciò che si sceglie nella creazione e finisce nel salvataggio (docs/character.md).
## Ogni pezzo è un modello importato col retarget sul profilo umanoide di Godot; il corpo porta con sé la sua taratura.

@export var body: BodyProfile
@export var hair: PackedScene
@export var beard: PackedScene
