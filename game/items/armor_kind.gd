class_name ArmorKind
## I tipi di armatura e cosa danno a 3 e a 5 capi (docs/balance.md → «Armature per tipo»): nomi, soglie e parole per
## l'interfaccia. Gli effetti dei cinque capi stanno in ArmorSet. Niente autoload qui: lo leggono anche le schede degli oggetti.

const SOME := 3                        ## capi dello stesso tipo per il numero in più
const FULL := 5                        ## …e per l'abilità
const NAMES := {ItemData.Armor.HUNTER: "Cacciatore", ItemData.Armor.WARRIOR: "Guerriero", ItemData.Armor.SEER: "Veggente"}
const GIVES := {                       ## con SOME capi: statistica e quanto
	ItemData.Armor.HUNTER: [StatModifier.Stat.WEAPON_DAMAGE, 0.05],
	ItemData.Armor.WARRIOR: [StatModifier.Stat.MAX_HEALTH, 15.0],
	ItemData.Armor.SEER: [StatModifier.Stat.GALDR_HASTE, 0.1],
}
const SKILLS := {                      ## con FULL capi: nome e cosa fa
	ItemData.Armor.HUNTER: ["Passo di lupo", "schivato un colpo, la schivata torna subito pronta e corri più veloce per 3 secondi"],
	ItemData.Armor.WARRIOR: ["Muro di ferro", "ogni 12 secondi dimezza un colpo, e chi l'ha dato barcolla (i re no)"],
	ItemData.Armor.SEER: ["Vede prima", "ogni 12 secondi, quando un colpo sta per prenderti, il tempo rallenta per un attimo"],
}


## Quanti capi di quel tipo ha addosso.
static func count(equipment: Equipment, kind: ItemData.Armor) -> int:
	return equipment.worn.values().filter(func(item: ItemData) -> bool: return item.armor == kind).size()


## «Guerriero 3/5».
static func tally(equipment: Equipment, kind: ItemData.Armor) -> String:
	return "%s %d/%d" % [NAMES[kind], count(equipment, kind), FULL]


## Le due righe della scheda: cosa dà il tipo a 3 e a 5 capi.
static func words(kind: ItemData.Armor) -> PackedStringArray:
	return ["%d capi: %s" % [SOME, StatModifier.describe(GIVES[kind][0], GIVES[kind][1])],
			"%d capi: %s, %s" % [FULL, SKILLS[kind][0], SKILLS[kind][1]]]
