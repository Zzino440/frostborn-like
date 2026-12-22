class_name RaidData
extends Resource
## Un assalto alla base (docs/gameplay.md → «Assalto»): chi viene nelle tre ondate, quanta Forza ci vuole e cosa si vince.
## Un .tres per livello in data/raids/. I nemici sono quelli delle terre: cambiano solo quanti sono e quanta vita hanno (Raid).

@export var level := 1                                 ## serve il focolare almeno a questo gradino
@export var title := ""
@export_multiline var text := ""                       ## chi viene, in una riga
@export var power := 10                                ## Forza consigliata
@export_group("Ondate")
@export var first_wave: Array[PackedScene] = []
@export var second_wave: Array[PackedScene] = []
@export var last_wave: Array[PackedScene] = []
@export var leader: PackedScene                        ## arriva per ultimo nell'ultima ondata, e il fuoco lo colpisce più forte
@export_group("Premi")
@export var first_prize: Dictionary[ItemData, int] = {}   ## la prima vittoria: lo stendardo, dal terzo livello anche argento dei tumuli
@export var spoils: Dictionary[ItemData, int] = {}        ## le altre: nel baule accanto al fuoco, con tre fiamme ancora accese


## Chi viene nell'ondata `number` (da 1), nell'ordine in cui arriva.
func wave(number: int) -> Array[PackedScene]:
	var out: Array[PackedScene] = [first_wave, second_wave, last_wave][number - 1].duplicate()
	if number == 3 and leader:
		out.append(leader)
	return out


## Quanti nemici in tutto.
func size() -> int:
	return wave(1).size() + wave(2).size() + wave(3).size()
