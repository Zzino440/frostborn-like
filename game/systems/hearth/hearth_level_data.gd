class_name HearthLevelData
extends Resource
## Un gradino del focolare (docs/progression.md → «Il focolare»): cosa costa, cosa apre, cosa si vede. Un .tres a gradino
## in data/hearth/.

@export var level := 1
@export var title := ""                       ## «Brace», «Fuoco vivo»…
@export var cost: Dictionary[ItemData, int] = {}
@export var king: StringName                  ## re da abbattere prima (Progress.kings); vuoto = nessuno
@export var opens: PackedStringArray = []     ## cosa apre, una riga l'una, come si legge nel pannello
@export var chests := 0                       ## bauli in più nella base da questo gradino
