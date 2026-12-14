class_name PlaceData
extends Resource
## Un luogo della mappa del mondo (la base o una zona): cosa mostra la modale e quale mappa si carica entrando.
## La posizione sul plastico e il modellino stanno nella scena della mappa del mondo (luoghi fissi, messi a mano).

enum Difficulty { NONE, EASY, MEDIUM, HARD }   ## NONE = la base; poi verde, arancione, rossa
enum Kind { BASE, FOREST, ROCKY }

const DIFFICULTY_NAMES := ["", "Facile", "Impegnativa", "Pericolosa"]
const DIFFICULTY_COLORS := [Color(0.95, 0.93, 0.89), Color("7fae5a"), Color("e3a24a"), Color("d45a4a")]
const KIND_NAMES := ["Base", "Bosco", "Roccioso"]

@export var id: StringName
@export var title := ""
@export_multiline var description := ""
@export var map_scene: PackedScene
@export var preview: Texture2D            ## anteprima nella modale (null = niente immagine)
@export var resources: Array[ItemData] = []   ## cosa ci si trova, come icone nella modale
@export var difficulty := Difficulty.NONE
@export var kind := Kind.BASE
@export var unlock := ""                  ## condizione di sblocco futura (vuota = nessuna)


## Si può entrare: la mappa esiste (le zone non ancora costruite non ce l'hanno).
func is_open() -> bool:
	return map_scene != null


func color() -> Color:
	return DIFFICULTY_COLORS[difficulty]


## «Facile · Bosco» (la base: solo «Base»).
func summary() -> String:
	if difficulty == Difficulty.NONE:
		return KIND_NAMES[kind]
	return "%s · %s" % [DIFFICULTY_NAMES[difficulty], KIND_NAMES[kind]]
