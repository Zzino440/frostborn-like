class_name ZoneFinds
## Imprevisti: a ogni uscita una o due piccole scene a caso, mai le stesse dell'uscita prima (docs/world.md →
## «Imprevisti»). Per la zona sono luoghi unici come gli altri (ZoneProps.landmarks): nessuno li annuncia, si trovano
## camminando. Nel Bosco di pini dalla terza visita: le prime due servono a imparare. Dove fa molto freddo un vecchio
## fuoco c'è sempre, e in una terra che è sua (Notches) il PG lo trova già acceso. Li mette ZoneRules.prepare.

const FIRE := "res://game/world/zones/finds/find_fire.tscn"            ## vecchio fuoco da riaccendere
const FIRE_LIT := "res://game/world/zones/finds/find_fire_lit.tscn"    ## lo stesso, che qualcuno tiene acceso
const OTHERS: Array[String] = [
	"res://game/world/zones/finds/find_traveller.tscn",   # un viandante che non è tornato, col suo sacco
	"res://game/world/zones/finds/find_carcass.tscn",     # lupi attorno a una carcassa
	"res://game/world/zones/finds/find_cache.tscn",       # un nascondiglio, col corvo che ci gira sopra
	"res://game/world/zones/finds/find_miser.tscn",       # un draugr solo che non molla il suo argento
]
const SECOND := 0.4                ## probabilità che siano due
const ALWAYS_FIRE := 0.5           ## da questo freddo (`Seasons.cold_at`) in su il fuoco c'è a ogni visita
const LEARNING := 2                ## visite al Bosco di pini senza imprevisti

static var _last: Array[String] = []


static func lay(props: ZoneProps, place: PlaceData) -> void:
	if place.kind == PlaceData.Kind.BARROW or place.difficulty == PlaceData.Difficulty.NONE:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var saga := root.get_node(^"Saga")
	if place.id == &"place_pine_forest" and saga.tally(&"place", place.id) < LEARNING:
		return
	var mine: bool = saga.notches.rank(place) == Notches.Rank.OWN
	var picked := pick(mine or root.get_node(^"Seasons").cold_at(place) >= ALWAYS_FIRE)
	for path in picked:
		props.landmarks = props.landmarks + ([load(FIRE_LIT if mine and path == FIRE else path)] as Array[PackedScene])


## Quali scene stavolta.
static func pick(fire: bool) -> Array[String]:
	var from := OTHERS.duplicate()
	if not fire:
		from.append(FIRE)
	from = from.filter(func(path: String) -> bool: return not path in _last)
	from.shuffle()
	_last = [from[0]]
	if randf() < SECOND:
		_last.append(from[1])
	return ([FIRE] as Array[String]) + _last if fire else _last
