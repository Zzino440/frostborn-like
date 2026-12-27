class_name CryptLog
## Le cripte da una visita all'altra (docs/dungeon.md → «Cripte»): quando una terra ne nasconde una, chi ci sta dentro (nessun nome due
## volte finché non si sono visti tutti), che cosa ne sa la mappa del mondo. Parte di salvataggio `crypts`.

enum Seen { NOTHING, FOUND, CLEARED }

const ENTRANCES := "res://game/world/crypt/entrances/crypt_entrance_%s.tscn"    ## la porta di ogni terra (docs/dungeon.md → «Gli ingressi»)
const ANYWHERE := "stone_field"        ## …e quella di una terra che non ha ancora la sua
const DEAD_DIR := "res://data/crypts/dead/"
const ODDS := 0.6                      ## dalla terza visita in poi; la seconda è sicura

static var met: Array[StringName] = []         ## nomi già incontrati in questo giro
static var beaten_names: Array[StringName] = []    ## tutti quelli messi a riposo
static var seen := Seen.NOTHING                ## la cripta della visita in corso…
static var seen_in := &""                      ## …e in quale terra
static var always := false                     ## prove: una cripta a ogni visita
static var _registered := false


## Una volta sola (Progress): da qui in poi ogni terra può averne una.
static func register() -> void:
	if _registered:
		return
	_registered = true
	SaveGame.register_part(&"crypts", _save, _load)
	ZoneRules.add(_dress)                  # una funzione col nome: una lambda statica corromperebbe la memoria chiudendo il gioco


static func _dress(props: ZoneProps, place: PlaceData) -> void:
	seen = Seen.NOTHING
	seen_in = place.id
	if hides_one(place):
		props.landmarks = props.landmarks + ([_entrance(place)] as Array[PackedScene])


static func _entrance(place: PlaceData) -> PackedScene:
	var own := ENTRANCES % place.id.trim_prefix("place_")
	return load(own if ResourceLoader.exists(own) else ENTRANCES % ANYWHERE)


## La prima visita serve a imparare la terra; alla seconda c'è di sicuro, poi quasi due volte su tre (sempre, con l'oro delle cripte).
static func hides_one(place: PlaceData) -> bool:
	if place.kind == PlaceData.Kind.BARROW or place.difficulty == PlaceData.Difficulty.NONE:
		return false
	var visits := Saga.tally(&"place", place.id)
	return always or visits == 1 or (visits > 1 and (Saga.feats.golden(&"feat_crypts") or randf() < ODDS))


## Chi c'è in fondo stavolta: uno mai visto; visti tutti, si ricomincia (ma non dall'ultimo).
static func pick(rng: RandomNumberGenerator) -> CryptDeadData:
	var all := everyone()
	var new := all.filter(func(who: CryptDeadData) -> bool: return not who.id in met)
	if new.is_empty():
		met = [met[-1]]
		new = all.filter(func(who: CryptDeadData) -> bool: return not who.id in met)
	var who: CryptDeadData = new[rng.randi_range(0, new.size() - 1)]
	met.append(who.id)
	SaveGame.save_soon()
	return who


static func everyone() -> Array:
	var out := []
	for file in ResourceLoader.list_directory(DEAD_DIR):
		if file.ends_with(".tres"):
			out.append(load(DEAD_DIR + file))
	return out


static func find(place: PlaceData) -> void:
	if seen == Seen.NOTHING and seen_in == place.id:
		seen = Seen.FOUND


## Quanto se ne sa in quel luogo: solo della visita appena fatta.
static func seen_at(place: PlaceData) -> Seen:
	return seen if seen_in == place.id else Seen.NOTHING


## Serve ancora un sigillo per il tumulo di quell'anello? Se no, nel baule c'è argento.
static func wants_seal(place: PlaceData) -> bool:
	return SealBearer.BARROWS.has(place.difficulty) and Progress.seals_of(place.difficulty) < SealBearer.needed(place.difficulty)


## Il morto è a terra: il suo pezzo di sigillo, e la voce che gira.
static func beaten(place: PlaceData, who: CryptDeadData) -> void:
	seen = Seen.CLEARED
	seen_in = place.id
	if not who.id in beaten_names:
		beaten_names.append(who.id)
	if wants_seal(place):
		SealBearer.hand_over(place.difficulty)
	GameEvents.happened.emit(&"crypt", who.id)
	SaveGame.save_soon()


static func _save() -> Dictionary:
	var names := func(list: Array[StringName]) -> Array: return list.map(func(id: StringName) -> String: return String(id))
	return {"met": names.call(met), "beaten": names.call(beaten_names)}


static func _load(saved: Dictionary) -> void:
	met = _names(saved.get("met"))
	beaten_names = _names(saved.get("beaten"))
	seen = Seen.NOTHING
	seen_in = &""


static func _names(list: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in list if list is Array else []:
		if id is String:
			out.append(StringName(id))
	return out
