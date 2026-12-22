class_name RecipeData
extends Resource
## Ricetta di crafting: un .tres per ricetta in data/recipes/ (stesso id dell'oggetto che crea).
## Solo dati: controllo e creazione stanno in Crafting (crafting.gd).

## Linguette della schermata Crafting, nell'ordine in cui si vedono. Le nuove in coda: i .tres salvano il numero.
enum Category { TOOLS, WEAPONS, WEAR, HOME, MATERIALS, SUPPLIES }

const CATEGORY_NAMES := ["Attrezzi", "Armi", "Vestiti", "Casa", "Materiali", "Cibo e cure"]
## Le stazioni che una ricetta può chiedere (`station`): il pezzo della Costruzione, il nome nelle frasi («Serve la fucina») e
## quello corto sulle tessere. Che ci sia lo dice Hearth.has_station (il focolare c'è sempre: conta se è acceso).
const STATIONS := {
	&"hearth": {piece = "", name = "il focolare acceso", short = "Focolare"},
	&"workbench": {piece = "build_workbench", name = "il banco del falegname", short = "Banco"},
	&"forge": {piece = "build_forge", name = "la fucina", short = "Fucina"},
	&"tannery": {piece = "build_tannery", name = "la conceria", short = "Conceria"},
	&"loom": {piece = "build_loom", name = "il telaio", short = "Telaio"},
	&"cauldron": {piece = "build_cauldron", name = "il paiolo", short = "Paiolo"},
	&"anvil": {piece = "build_anvil", name = "l'incudine", short = "Incudine"},
	&"runes": {piece = "build_rune_altar", name = "la pietra delle rune", short = "Rune"},
}

@export var result: ItemData
@export var result_quantity := 1
@export var ingredients: Dictionary[ItemData, int] = {}   ## oggetto → quanti ne servono
@export_range(0.5, 600.0, 0.1, "suffix:s") var craft_time := 2.5   ## durata della barra «Creazione…» (docs/ui.md), o di un prodotto della stazione
## Stazione (docs/gameplay.md → «Stazioni e metallo»): &"" = nessuna; altrimenti una chiave di `STATIONS`. Senza `queued` la
## ricetta sta nel Crafting (tasto C) e si apre con quella stazione costruita nella base.
@export var station := &""
## Lavorata nelle caselle della stazione (materiale sopra, legna sotto): un prodotto ogni `craft_time` s, da sola,
## anche col giocatore fuori. false = Crafting col giocatore, barra «Creazione…».
@export var queued := false
## Livello di Fama che apre la ricetta (docs/progression.md → «I livelli»): prima si vede col lucchetto, così si sa cosa
## arriva. Mai sopra il livello a cui ci si arriva giocando (docs/balance.md).
@export var level := 1
@export var category := Category.MATERIALS
@export var order := 50                ## posto dentro la categoria: prima i numeri bassi (di 10 in 10, così ci si infila in mezzo)
