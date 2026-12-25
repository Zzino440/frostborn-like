class_name CharacterAppearance
extends Resource
## Aspetto del personaggio: ciò che si sceglie nella creazione e finisce nel salvataggio (docs/character.md).
## Ogni pezzo è un modello importato col retarget sul profilo umanoide di Godot; il corpo porta con sé la sua taratura.

@export var body: BodyProfile
@export var hair: PackedScene
@export var beard: PackedScene
## Colore di capelli e barba: moltiplica la loro texture, grigia e chiara (tools/hair_atlas.py); un anello resta com'è.
@export var hair_color := Color(0.33, 0.23, 0.17)
## Tinta della pelle: moltiplica la texture del corpo, dipinta chiara (bianco = una statua sotto il cielo coperto).
@export var skin_color := Color(0.94, 0.84, 0.77)
