class_name BarrowTrials
## Le prove di un tumulo già vinto (docs/dungeon.md → «Prove»): davanti alla porta si accendono da zero a tre bracieri, ognuno
## aggiunge una regola alla discesa e argento ai bauli. Valgono per una discesa sola.

const MAX := 3
const SILVER := 0.35                   ## argento in più per ogni braciere acceso
const STRONGER := 1.4
const HALF_LIGHT := 0.42
const ALL: Dictionary[StringName, Array] = {     ## id → [nome, regola]
	&"blood": ["Sangue", "I morti sono più forti del 40%"],
	&"again": ["Ritorno", "Chi cade si rialza una volta"],
	&"fast": ["Digiuno", "Cibo, bende e unguenti non curano"],
	&"dark": ["Buio", "Le torce fanno metà luce"],
}

static var lit: Array[StringName] = []


static func toggle(id: StringName, on: bool) -> bool:
	if on and not id in lit and lit.size() < MAX:
		lit.append(id)
	elif not on:
		lit.erase(id)
	return id in lit


static func silver_factor() -> float:
	return 1.0 + SILVER * lit.size()
