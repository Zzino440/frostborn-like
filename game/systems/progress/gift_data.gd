class_name GiftData
extends Resource
## La forza di un re dei tumuli: abbattuto lui se ne sceglie una fra le sue, resta per sempre (docs/progression.md → «I re»).

@export var id: StringName
@export var king: StringName              ## re che la offre (Progress.kings)
@export var title := ""
@export_multiline var text := ""
@export var icon: Texture2D
@export var modifiers: Array[StatModifier] = []
