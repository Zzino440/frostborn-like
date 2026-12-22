class_name MapIconData
extends Resource
## Come si vede una cosa sulla minimappa (docs/ui.md → «Minimappa»): un .tres in data/map_icons/ per categoria.
## Le sagome (assets/ui/map/) sono bianche col contorno scuro: `color` tinge il bianco, il contorno resta scuro.

@export var icon: Texture2D
@export var color := Color.WHITE
@export var size_px := 12.0      ## lato a zoom vicino; da lontano un po' più piccolo (Minimap.FAR_ICON_SCALE)
@export var layer := 0           ## più alto = sopra: risorse 0, edifici 1, contenitori 2, nemici 3
@export var always := false       ## fuori dal cerchio resta sul bordo, verso dov'è: cose da ritrovare (il proprio sacco)
