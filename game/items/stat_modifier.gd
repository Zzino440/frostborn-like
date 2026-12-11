class_name StatModifier
extends Resource
## Una statistica che un oggetto indossato aggiunge al personaggio (Equipment.get_stat le somma).
## Effetti e poteri futuri: nuove sottoclassi nella stessa lista `ItemData.modifiers` (docs/gameplay.md → "Vestiti e statistiche").

enum Stat {
	DEFENSE,            ## punti tolti a ogni colpo
	DAMAGE_REDUCTION,   ## frazione del colpo tolta (0,05 = 5%), al massimo Health.MAX_REDUCTION in tutto
}

@export var stat := Stat.DEFENSE
@export var value := 0.0
