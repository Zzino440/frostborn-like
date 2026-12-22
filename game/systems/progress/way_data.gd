class_name WayData
extends Resource
## La via di una famiglia di rune (docs/progression.md → «Vie»): tre passi, a 3, 5 e 8 rune incise. Un file per via in
## `data/ways/`, letti tutti da Progress. Cosa fa un passo lo sa chi lo chiede con `Progress.has_step`: BattleRunes negli
## scontri, RuneEffects nel resto.

@export var id: StringName
@export var aett := RuneData.Aett.FREYR
@export var title := ""                  ## «Via di Týr»: anche sotto il nome, nella schermata Eroe
@export var line := ""                   ## di chi è («di chi combatte»)
@export var steps: Array[WayStepData] = []


## Il primo passo che chiede più di `carved` rune (null = la via è finita).
func next_step(carved: int) -> WayStepData:
	for step in steps:
		if step.runes > carved:
			return step
	return null
