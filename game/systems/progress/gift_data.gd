class_name GiftData
extends Resource
## Un dono di Jól: dopo la prova di fine inverno se ne sceglie uno, resta per sempre (docs/winter.md → «La sera di Jól»).

@export var id: StringName
@export var title := ""
@export_multiline var text := ""
@export var icon: Texture2D
@export var modifiers: Array[StatModifier] = []
