class_name StatModifier
extends Resource
## Una statistica che qualcosa aggiunge al personaggio: vestiti (Equipment.get_stat), rune e livello (Progress), cibo e
## galdr (PlayerStats.add_buff). PlayerStats somma tutto (docs/gameplay.md → "Vestiti e statistiche").
## Una statistica nuova si aggiunge **in coda**: i .tres salvano il numero, non il nome.

enum Stat {
	DEFENSE,            ## punti tolti a ogni colpo
	DAMAGE_REDUCTION,   ## frazione del colpo tolta (0,05 = 5%), al massimo Health.MAX_REDUCTION in tutto
	MAX_HEALTH,         ## punti vita in più
	HEALING,            ## frazione in più della vita resa da cibo e cure (0,5 = +50%)
	WEAPON_DAMAGE,      ## frazione in più del danno delle armi
	MOVE_SPEED,         ## frazione in più della velocità
	WARMTH,             ## calore: punti che frenano il gelo d'inverno
	GATHER_BONUS,       ## probabilità (0–1) di un pezzo in più a ogni colpo di piccone o accetta
	WEAR_SAVING,        ## frazione in meno del consumo di attrezzi, armi e vestiti
	KILL_HEAL,          ## punti vita resi a ogni nemico ucciso
	FAME,               ## frazione in più di Fama guadagnata
	GALDR_HASTE,        ## frazione in meno del recupero degli urli (abilità attive)
}

## Nome e forma per l'interfaccia: [nome, true = percentuale].
const LABELS := {
	Stat.DEFENSE: ["Difesa", false],
	Stat.DAMAGE_REDUCTION: ["Riduzione danni", true],
	Stat.MAX_HEALTH: ["Vita massima", false],
	Stat.HEALING: ["Vita da cibo e cure", true],
	Stat.WEAPON_DAMAGE: ["Danno delle armi", true],
	Stat.MOVE_SPEED: ["Velocità", true],
	Stat.WARMTH: ["Calore", false],
	Stat.GATHER_BONUS: ["Pezzo in più a colpo", true],
	Stat.WEAR_SAVING: ["Consumo in meno", true],
	Stat.KILL_HEAL: ["Vita a uccisione", false],
	Stat.FAME: ["Fama", true],
	Stat.GALDR_HASTE: ["Recupero urli e mosse", true],
}

@export var stat := Stat.DEFENSE
@export var value := 0.0


## «+5 Difesa», «+10% Velocità»: come la scrive l'interfaccia.
static func describe(of_stat: Stat, amount: float) -> String:
	var label: Array = LABELS[of_stat]
	var number := "%d%%" % roundi(amount * 100.0) if label[1] else ("%d" % roundi(amount) if is_equal_approx(amount, roundf(amount)) else ("%.1f" % amount).replace(".", ","))
	return "%s%s %s" % ["+" if amount >= 0.0 else "", number, label[0]]


## Scorciatoia per crearne uno da codice (rune, livelli, cibo).
static func make(of_stat: Stat, amount: float) -> StatModifier:
	var out := StatModifier.new()
	out.stat = of_stat
	out.value = amount
	return out
