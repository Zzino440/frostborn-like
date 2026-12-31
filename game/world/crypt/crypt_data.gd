class_name CryptData
extends BarrowData
## Le cripte di un anello (data/crypts/crypt_<anello>.tres, docs/dungeon.md → «Cripte»): stanze e pietra come un tumulo, più quanto
## vale il morto col nome che sta in fondo. Il suo baule è `silver` e `king_loot`: materiali dell'anello dopo.

@export_group("Stanze")
@export var fights: Array[PackedScene] = []    ## una di queste c'è sempre: lì ci si batte. Le altre vengono dal `deck`
@export var niches := 3                        ## nicchie occupate per stanza, al massimo
@export var scenes: Array[StringName] = []     ## che cosa è successo sotto questa terra (BarrowTale): dove nei tumuli si racconta il re (`king_*`)
@export_group("Il morto col nome")
@export var bodies: Array[PackedScene] = []    ## per CryptDeadData.build: a mani nude, con l'arma, con la porta (Gatekeeper), a quattro zampe (Gaunt)
@export var look := CryptFigure.Look.MOSS      ## che cosa gli è cresciuto addosso in questa terra
@export var called: PackedScene                ## chi si alza quando chiama
@export var dead_health := 380.0
@export var dead_damage := 26.0                ## il suo colpo normale; le mosse pesanti ne sono una quota
@export var dead_fame := 120
@export var homely: Array[ItemData] = []       ## cose per la casa: una ogni tanto nel suo baule (HOMELY_ODDS)
@export_range(0.0, 1.0, 0.05) var gear_odds := 0.0    ## e un'arma, un attrezzo o un capo già pronto, come nei bauli buoni (ChestLoot.find_gear)

var tomb := ""                                 ## come combatte chi c'è in fondo: sceglie le scene `tomb_*` e `trace_*` (lo dice Crypt)


func scenes_for(option: String) -> Array[StringName]:
	if option == "king_*":
		return scenes
	return [StringName(option.replace("*", tomb))]
