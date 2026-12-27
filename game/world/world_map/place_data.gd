class_name PlaceData
extends Resource
## Un luogo della mappa del mondo (la base o una zona): cosa mostra la modale e quale mappa si carica entrando.
## La posizione sul plastico e il modellino stanno nella scena della mappa del mondo (luoghi fissi, messi a mano).

enum Difficulty { NONE, EASY, MEDIUM, HARD }   ## NONE = la base; poi verde, arancione, rossa
enum Kind { BASE, FOREST, ROCKY, BARROW }   ## in coda: i .tres salvano il numero

const DIFFICULTY_NAMES := ["", "Facile", "Impegnativa", "Pericolosa"]
const DIFFICULTY_COLORS := [Color(0.95, 0.93, 0.89), Color("7fae5a"), Color("e3a24a"), Color("d45a4a")]
const KIND_NAMES := ["Base", "Bosco", "Roccioso", "Tumulo"]

@export var id: StringName
@export var title := ""
@export_multiline var description := ""
@export_file("*.tscn") var map_path := ""   ## quale mappa si carica entrando. Un percorso e non la scena: la mappa del mondo tiene tutti i luoghi, e al primo avvio si caricherebbero tutte le mappe
@export var preview: Texture2D            ## anteprima nella modale (null = niente immagine)
@export var resources: Array[ItemData] = []   ## cosa ci si trova, come icone nella modale
@export var chests: Array[ItemData] = []   ## cosa c'è nei suoi bauli, a parole nella modale: le stesse cose di `ZoneProps` (lo controlla test_zones); in un tumulo i pezzi del re, `BarrowData.uniques` (test_progression)
@export var difficulty := Difficulty.NONE
@export var kind := Kind.BASE
@export var unlock := ""                  ## cosa serve per arrivarci, scritto nella scheda del plastico (vuota = niente)
@export var kings_needed := 0             ## re dei tumuli da abbattere prima di poterci andare (Progress.is_open)
@export var hearth_needed := 0            ## tumuli: gradino del focolare che la porta vuole la prima volta (Progress.hearth_missing)
@export var power := 0                    ## Forza consigliata (Player.power), scritta nella scheda; non chiude niente
@export var king: StringName              ## tumuli: chi ci sta in fondo…
@export var king_loot: Array[ItemData] = []   ## …e i materiali del suo baule, come icone nella modale: gli stessi di `BarrowData`, che si porta dietro tutto il tumulo (lo controlla test_progression)
@export_range(0.0, 1.0) var cold := 0.0   ## freddo di suo, sempre (vette): neve e gelo (Seasons.snow_at, frost_at)
@export_group("Tacche")                   ## docs/progression.md → «Le terre conosciute» (Notches); vuoto = casa e tumuli
@export var landmark := ""                ## il suo luogo unico, com'è detto: «Il pino caduto»
@export_file("*.tscn") var landmark_path := ""   ## e la sua scena, una di `ZoneProps.landmarks`
@export var harvest: ItemData             ## il materiale che fa conoscere quella terra…
@export var harvest_count := 0            ## …e quanto prenderne lì


## La mappa: si carica la prima volta che serve (sotto la schermata: `LoadingScreen.raise`), poi resta qui per quando ci si torna.
var map_scene: PackedScene:
	get:
		if map_scene == null and map_path:
			map_scene = load(map_path)
		return map_scene


## Il luogo scritto in un salvataggio: solo fra quelli di data/places/, altrimenti null.
static func of_save(data: Dictionary) -> PlaceData:
	var path := str(data.get("player", {}).get("place", "")).simplify_path()
	return load(path) as PlaceData if path.begins_with("res://data/places/") and ResourceLoader.exists(path) else null


## Si può entrare: la mappa esiste (le zone non ancora costruite non ce l'hanno).
func is_open() -> bool:
	return map_path != ""


func color() -> Color:
	return DIFFICULTY_COLORS[difficulty]


## Colore del confronto tra la Forza che si ha e quella consigliata: verde, ambra (sotto fino a un quarto), rosso.
static func power_color(have: int, wanted: int) -> Color:
	return DIFFICULTY_COLORS[1 if have >= wanted else 2 if have >= wanted * 0.75 else 3]


## «Facile · Bosco» (la base: solo «Base»).
func summary() -> String:
	if difficulty == Difficulty.NONE:
		return KIND_NAMES[kind]
	return "%s · %s" % [DIFFICULTY_NAMES[difficulty], KIND_NAMES[kind]]
