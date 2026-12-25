class_name Fifty
extends Node
## I cinquanta (docs/progression.md → «I cinquanta»): i cacciatori che uscirono con Vemund e in un verso non ci stavano. Caduto lui
## si ricordano come si chiamano: a ogni uscita qualche draugr porta il suo nome sopra la testa, e quando cade Ásta dice chi era.
## Due sono vivi, gli altri vanno cercati nelle terre dove i draugr camminano. Dei fabbri di Ketill se ne incontra uno solo, Grim.
## Li conta Saga.tally(&"named", nome), li premia l'impresa `feat_names`, si rileggono nella linguetta Pietre. Figlio dell'autoload
## Saga: `Saga.fifty`.

const ALL := 50
const EACH := 3                        ## nomi che si incontrano al massimo in un'uscita
const FAME := 15                       ## oltre a quella del draugr
const KING := &"enemy_king_hunter"
const ALIVE: Array[StringName] = [&"Bersi", &"Hallbera"]
const DRAUGR: Array[StringName] = [&"enemy_draugr", &"enemy_draugr_axe", &"enemy_draugr_frost"]
## In quest'ordine; l'ultima aspetta tutti gli altri.
const WHO := {
	&"Geir": "Aveva paura dei cavalli.",
	&"Dagny": "La più veloce sulla neve.",
	&"Asmund": "Contava i passi ad alta voce.",
	&"Gudrun": "Rideva prima di finire la storia.",
	&"Finn": "Portava due coltelli e ne perdeva sempre uno.",
	&"Svein": "Cuciva meglio di sua madre.",
	&"Helga": "Trovava l'acqua anche d'inverno.",
	&"Kolbein": "Russava. I lupi stavano larghi.",
	&"Tove": "Sedici anni, e non si voltava mai.",
	&"Einar": "Doveva sei pelli a mezza valle.",
	&"Ragna": "Parlava ai corvi. Rispondevano.",
	&"Skuli": "Salutava gli alberi, uno per uno.",
	&"Egil": "Bruciava la zuppa e diceva di no.",
	&"Jorunn": "Teneva le frecce in ordine di altezza.",
	&"Frode": "Tre figli, e sbagliava sempre nome.",
	&"Signy": "Non ha mai perso a dadi. Barava.",
	&"Harald": "Si era appena sposato.",
	&"Gyda": "Cantava piano, stonata, sempre.",
	&"Thorir": "Lanciava lontano, poi andava a riprendere.",
	&"Bodil": "Lasciava la porta aperta a tutti.",
	&"Steinar": "Non sapeva nuotare. Non lo disse a nessuno.",
	&"Unn": "Intagliava cucchiai. Ne ho uno.",
	&"Hrolf": "Mangiava camminando.",
	&"Vigdis": "Fece il turno di guardia di tutti.",
	&"Arne": "Guardava sempre dalla parte di casa.",
	&"Oddny": "Conosceva le orme di ognuno.",
	&"Snorri": "Aveva freddo anche d'estate.",
	&"Thurid": "Divise l'ultimo pane in nove.",
	&"Audun": "Il cane lo aspettò fino a primavera.",
	&"Bera": "Alta due metri. Paura dei ragni.",
	&"Kari": "Scriveva il suo nome sulla neve.",
	&"Toke": "Diceva che sarebbe tornato presto.",
	&"Astrid": "Contò le stelle e si fermò a mille.",
	&"Gunnar": "Non gli ho mai chiesto niente. Peccato.",
	&"Ylva": "Dormiva con un occhio solo.",
	&"Hauk": "Fischiava meglio di Vemund.",
	&"Alfhild": "Intrecciava la criniera a tutti i cavalli.",
	&"Trygve": "Cadde nel fiume due volte, lo stesso giorno.",
	&"Inga": "Aveva un sasso in tasca, per fortuna.",
	&"Knut": "Sapeva una barzelletta sola.",
	&"Eyvind": "Mi portò il fuoco, una sera.",
	&"Tyra": "Diceva «vado io» ogni volta.",
	&"Roald": "Il più vecchio. Chiudeva la fila.",
	&"Svanhild": "Aveva le mani sempre calde.",
	&"Floki": "Rubava mele. Le lasciava ai vicini.",
	&"Torald": "Fratello di Geir. Non lo mollava mai.",
	&"Ref": "Il più piccolo. Era salito sull'albero a guardare.",
	&"Eldrid": "Era mia sorella. L'ho lasciata per ultima anche stavolta.",
}
const GRIM := &"Grim"                  ## ne parla Odd (PersonData.tales), che lo aspetta (PersonData.missed)
const GRIM_WAS := "Metà degli aratri della valle. L'altra metà li faceva Odd."
const GRIM_KING := &"enemy_king_smith"
const GRIM_LAND := &"place_dead_forest"

var _bodies := {}                      ## draugr di questa mappa → il suo nome


func _ready() -> void:
	GameEvents.place_entered.connect(_on_place_entered)
	GameEvents.enemy_killed.connect(_on_enemy_killed)


## Quanti hanno di nuovo il loro nome.
func count() -> int:
	return Saga.kinds(&"named")


## In questa mappa quel draugr porta un nome (TargetBar lo scrive in azzurro).
func has_name(body: Node) -> bool:
	return _bodies.has(body)


## Chi è già stato trovato, nell'ordine della lista.
func found() -> Array[StringName]:
	return ALIVE.filter(_is_found) + _all().filter(_is_found)


func _all() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(WHO.keys())
	return out


func _is_found(who: StringName) -> bool:
	return Saga.tally(&"named", who) > 0


func _missing() -> Array[StringName]:
	return _all().filter(func(who: StringName) -> bool: return not _is_found(who))


func _on_place_entered(place: PlaceData) -> void:
	_bodies.clear()
	if not Progress.has_beaten(KING):
		return
	for who in ALIVE:
		if not _is_found(who):
			GameEvents.happened.emit(&"named", who)
	if not Notches.has_notches(place):
		return
	var names := _missing()
	if names.size() > 1:
		names.pop_back()
	names = names.slice(0, EACH)
	if place.id == GRIM_LAND and Progress.has_beaten(GRIM_KING) and not _is_found_smith():
		names.push_front(GRIM)
	var draugr := get_tree().get_nodes_in_group(Targeting.GROUP).filter(func(body: Node) -> bool:
		var data: Variant = body.get(&"data")
		return data is EnemyData and data.id in DRAUGR)
	draugr.shuffle()
	for i in mini(names.size(), draugr.size()):
		draugr[i].health.display_name = names[i]
		_bodies[draugr[i]] = names[i]


func _is_found_smith() -> bool:
	return Saga.tally(&"smith", GRIM) > 0


## È caduto uno col nome: chi era, detto una volta sola.
func _on_enemy_killed(_data: Resource, enemy: Node3D) -> void:
	if not _bodies.has(enemy):
		return
	var who: StringName = _bodies[enemy]
	_bodies.erase(enemy)
	GameEvents.happened.emit(&"smith" if who == GRIM else &"named", who)
	Progress.add(FAME, who)
	if Saga.plays_scenes:
		Saga.stage.whisper("%s. %s" % [who, GRIM_WAS if who == GRIM else WHO[who]])
	if who == GRIM:
		return
	var left := _missing().size()
	if left == WHO.size() - 1:
		Saga.tell(&"first_name")
	elif left == 0:
		Saga.tell(&"fifty")
