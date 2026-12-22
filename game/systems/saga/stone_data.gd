class_name StoneData
extends Resource
## Una pietra runica di Ásta (docs/progression.md → «La storia»): due o tre righe da leggere una volta, che poi restano nel
## pannello Saga. Un .tres per pietra in data/stones/. Si leggono in qualunque ordine.

@export var id: StringName
@export var order := 0                        ## posto nell'elenco del pannello Saga
@export var title := ""
@export_multiline var text := ""
@export var place: StringName                 ## dove si trova (PlaceData.id); vuoto = in una terra qualunque
@export var kings_needed := 0                 ## compare solo dopo tanti re abbattuti
