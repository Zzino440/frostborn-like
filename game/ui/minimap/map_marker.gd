class_name MapMarker
extends Node3D
## Segna il genitore sulla minimappa (docs/ui.md → «Minimappa»): un nodo figlio nella scena dell'oggetto (alberi, rocce,
## lupi; bauli ed edifici futuri). Esce dalla minimappa insieme all'oggetto (albero abbattuto, roccia rotta, cadavere
## svuotato). Va sulla radice della scena, mai sotto `Model`: il tronco che cade porta via solo il modello.

const GROUP := &"map_markers"

@export var icon: MapIconData

var grow := 1.0                    ## più grande delle altre con la stessa icona (nemici forti)
var alert := false                 ## nemico che ha visto il PG: un alone attorno


func _enter_tree() -> void:
	add_to_group(GROUP)
