class_name BuildPieceData
extends Resource
## Un pezzo da costruire nel recinto della base (docs/gameplay.md → "Costruzione della base"): pavimento sulle
## caselle, muro sui bordi di un pavimento, baule su una casella con pavimento. Un pezzo nuovo = un .tres in data/build/
## più la sua scena.

enum Kind { FLOOR, WALL, CHEST }

@export var id := &""                  ## es. build_floor_wood: è anche la chiave nel salvataggio
@export var display_name := ""
@export var icon: Texture2D
@export var kind := Kind.FLOOR
@export var scene: PackedScene         ## StaticBody3D; muro lungo l'asse X, centrato sul bordo, poggiato a y 0
@export var cost: Dictionary[ItemData, int] = {}   ## smantellando torna tutto
