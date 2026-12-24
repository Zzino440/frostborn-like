class_name FeatData
extends Resource
## Un'impresa (docs/progression.md → «Imprese»): qualcosa che si fa tante volte, con tre gradini, bronzo, argento e oro. Un file
## per impresa in data/feats/, letti tutti da Feats. Conta i fatti di Saga.tally, che esistono dalla prima ora di gioco.

@export var id: StringName
@export var title := ""                  ## com'è detta («Branco dopo branco»)
@export var text := ""                   ## cosa si conta («Lupi abbattuti»)
@export var icon: Texture2D
@export var event: StringName            ## fatto di Saga.tally
@export var targets: Array[StringName] = []   ## i suoi bersagli, sommati (vuoto = tutti)
@export var different := false           ## conta quanti bersagli diversi, non quante volte (luoghi, pietre)
@export var goals: Array[int] = [10, 40, 120]
@export var rune := false                ## l'oro dà una runa da incidere
@export var trophy: ItemData             ## l'oro dà questo per la casa
@export var gives := ""                  ## l'oro lascia questo, detto al giocatore: chi lo fa valere chiede Saga.feats.golden(id)


## Cosa c'è in cima, oltre alla Fama.
func prize() -> String:
	return "Una runa da incidere" if rune else trophy.display_name if trophy else gives
