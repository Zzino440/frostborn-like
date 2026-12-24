class_name RuneData
extends Resource
## Una delle 24 rune da incidere (docs/progression.md → «Rune»). Le tre famiglie (ættir) da otto sono i rami; dentro una
## famiglia si incidono in ordine. L'effetto è in `modifiers` (sommati da PlayerStats) oppure in un gesto che lo chiede a
## `Progress.has(id)`.

enum Aett { FREYR, HAGALL, TYR }   ## terra, inverno, guerra

@export var id: StringName
@export var title := ""                    ## «Tiwaz»
@export var aett := Aett.FREYR
@export_range(1, 8) var order := 1
@export var glyph: Texture2D               ## il segno, bianco (il carattere del gioco non ha le rune)
@export var strokes: PackedVector2Array    ## i suoi tratti nell'ordine in cui si incidono: inizio e fine, fra 0 e 1 (tools/rune_strokes.py)
@export var meaning := ""                  ## «Týr, il dio che tenne la parola»
@export_multiline var text := ""           ## cosa cambia, in una riga
@export var modifiers: Array[StatModifier] = []
