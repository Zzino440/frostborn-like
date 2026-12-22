class_name WayStepData
extends Resource
## Un passo di una via (WayData): si apre con `runes` rune incise della sua famiglia, si richiude se si rincidono altrove.

@export var id: StringName               ## &"tyr_fury": chi ne fa l'effetto chiede `Progress.has_step(id)`
@export_range(1, 8) var runes := 3
@export var title := ""                  ## corto: sta sotto il nome di una runa («Fra 2 rune: Furia»)
@export_multiline var text := ""         ## cosa fa, in una riga
@export var icon: Texture2D              ## nella scheda, fra gli effetti a tempo e negli avvisi
@export var modifiers: Array[StatModifier] = []   ## statistiche che dà sempre (docs/balance.md: contano nei tetti)
