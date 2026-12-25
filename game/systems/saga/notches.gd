class_name Notches
extends Node
## Le terre conosciute (docs/progression.md → «Le terre conosciute»): ogni terra ha le sue tacche, una per ogni cosa da farci almeno
## una volta. Così tornarci ha uno scopo anche quando i materiali bastano. Con KNOWN tacche la terra è conosciuta, con tutte è sua:
## il branco ci mette di più ad arrivare, un vecchio fuoco lo aspetta acceso e il suo stendardo si appende in casa.
## Dati in data/notches/ (NotchData) e, quello che cambia da terra a terra, in PlaceData. Figlio dell'autoload Saga: `Saga.notches`.
##   if Saga.notches.rank(place) == Notches.Rank.OWN: …

signal changed
signal carved(place: PlaceData, notch: NotchData)

enum Rank { NEW, KNOWN, OWN }

const DIR := "res://data/notches/"
const RANKS: Array[String] = ["Tacche", "Conosciuta", "Terra tua"]   ## per Rank
const FAME: Array[int] = [0, 20, 30, 40]     ## una tacca, per PlaceData.Difficulty
const KNOWN := 4
const BANNER := "build_banner_"              ## + la terra: il suo stendardo, per la casa
const QUIET := 60.0                          ## secondi in più prima che arrivi il branco, per ogni grado
const REACH := 3.0                           ## metri dal bordo del luogo unico: da qui lo si è trovato
const LOOK := 0.5
const MANY := 3                              ## tante tacche in una volta (una partita di prima) si dicono in una riga sola

var _all: Array[NotchData] = []
var _got := {}                               ## terra → id delle tacche fatte, nell'ordine
var _taken := {}                             ## terra → quanto del suo materiale si è preso lì
var _here: PlaceData                         ## la terra in cui si è (null = casa, un tumulo)
var _hunted := false                         ## in questa uscita il branco è arrivato, e si è ancora vivi
var _site: Node3D                            ## il luogo unico di questa visita, finché manca la sua tacca
var _look := Timer.new()


func _ready() -> void:
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_all.append(load(DIR + file))
	_all.sort_custom(func(a: NotchData, b: NotchData) -> bool: return a.order < b.order)
	SaveGame.register_part(&"notches", _save, _load)
	GameEvents.place_entered.connect(_on_place_entered)
	GameEvents.player_died.connect(func(_place: PlaceData) -> void: _hunted = false)
	GameEvents.happened.connect(_on_happened)
	GameEvents.chest_opened.connect(func(body: Node3D) -> void:
		if body.get(&"kind") == ChestLoot.Kind.GOOD:
			_carve([[_here, &"chest"]]))
	GameEvents.gathered.connect(_on_taken)
	GameEvents.looted.connect(_on_taken)
	Hearth.oaths.kept.connect(func(_fame: int) -> void: _look_back())
	_look.wait_time = LOOK
	_look.timeout.connect(_look_around)
	add_child(_look)


func all() -> Array[NotchData]:
	return _all


## I luoghi che hanno le tacche: le terre, non casa e non i tumuli.
static func has_notches(place: PlaceData) -> bool:
	return place != null and place.difficulty != PlaceData.Difficulty.NONE and place.kind != PlaceData.Kind.BARROW


## Si vedono sulla mappa del mondo: dalla prima visita in poi.
static func shown(place: PlaceData) -> bool:
	return has_notches(place) and Saga.tally(&"place", place.id) > 0


func has(place: PlaceData, id: StringName) -> bool:
	return id in _got.get(place.id, [])


func count(place: PlaceData) -> int:
	return _got.get(place.id, []).size()


func rank(place: PlaceData) -> Rank:
	if not has_notches(place) or count(place) < KNOWN:
		return Rank.NEW
	return Rank.OWN if count(place) >= _all.size() else Rank.KNOWN


## Secondi in più prima che il branco arrivi là (Hunt).
func quiet(place: PlaceData) -> float:
	return QUIET * rank(place)


func title(place: PlaceData, notch: NotchData) -> String:
	return place.landmark if notch.id == &"landmark" else notch.title


## Come si prende là; quella del materiale dice a che punto si è.
func text(place: PlaceData, notch: NotchData) -> String:
	if notch.id != &"harvest":
		return notch.text
	return "%s %s: %d di %d." % [notch.text, place.harvest.display_name, mini(_taken.get(place.id, 0), place.harvest_count), place.harvest_count]


## La prossima, dove si è (menu Cheat).
func give() -> void:
	for notch in _all:
		if _here and not has(_here, notch.id):
			_carve([[_here, notch.id]])
			return


func _on_place_entered(place: PlaceData) -> void:
	if _hunted:                                  # il branco c'era, e si è usciti sulle proprie gambe
		_hunted = false
		_carve([[_here, &"night"]])
	_here = place if has_notches(place) else null
	_look_back()
	_find_site()


func _on_happened(what: StringName, _target: StringName) -> void:
	match what:
		&"hunt":
			_hunted = true
		&"bearer", &"crypt":
			_carve([[_here, what]])
		&"stone":
			_look_back()


func _on_taken(item: ItemData, quantity: int) -> void:
	if _here and item == _here.harvest and not has(_here, &"harvest"):
		_taken[_here.id] = int(_taken.get(_here.id, 0)) + quantity
		if _taken[_here.id] >= _here.harvest_count:
			_carve([[_here, &"harvest"]])


## Quello che altri sanno già, anche di una partita cominciata prima delle tacche: le pietre lette e i giuramenti mantenuti. Qui
## i luoghi sono le copie leggere di Catalog.
func _look_back() -> void:
	var found: Array[Array] = []
	for place in Catalog.places():
		if not has_notches(place):
			continue
		if Saga.all_stones().all(func(stone: StoneData) -> bool: return stone.place != place.id or stone.id in Saga.stones):
			found.append([place, &"stones"])
		if Hearth.oaths.best.get(place.id, 0) > 0:
			found.append([place, &"oath"])
	_carve(found)


func _find_site() -> void:
	_site = null
	var map := get_tree().get_first_node_in_group(&"game_map")
	var sites := map.get_node_or_null(^"Props/Landmarks") if map and _here and not has(_here, &"landmark") else null
	for site in sites.get_children() if sites else []:
		if site.scene_file_path == _here.landmark_path:
			_site = site
	if _site:
		_look.start()
	else:
		_look.stop()


func _look_around() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if not is_instance_valid(_site) or not player:
		_look.stop()
		return
	var away := (player.global_position - _site.global_position) * Vector3(1, 0, 1)
	if away.length() < float(_site.get_meta(&"radius", 0.0)) + REACH:
		_look.stop()
		_carve([[_here, &"landmark"]])


## Incide quelle nuove, coppie [terra, id della tacca]: Fama, avviso, e il grado se la terra ci è arrivata.
func _carve(pairs: Array[Array]) -> void:
	var fresh := pairs.filter(func(pair: Array) -> bool: return pair[0] != null and not has(pair[0], pair[1]))
	if fresh.is_empty():
		return
	var fame := 0
	for pair in fresh:
		var place: PlaceData = pair[0]
		var notch: NotchData = _all[_all.find_custom(func(n: NotchData) -> bool: return n.id == pair[1])]
		var before := rank(place)
		_got.get_or_add(place.id, []).append(notch.id)
		fame += FAME[place.difficulty]
		if fresh.size() < MANY:
			GameEvents.notice.emit(notch.icon, title(place, notch), "%s · tacca %d di %d" % [place.title, count(place), _all.size()])
		if rank(place) != before:
			_rise(place)
		carved.emit(place, notch)
		GameEvents.happened.emit(&"notch", place.id)
	if fresh.size() >= MANY:
		GameEvents.notice.emit(_all[0].icon, "Terre conosciute", "%d tacche già tue" % fresh.size())
	Progress.add(fame, "Tacche" if fresh.size() > 1 else fresh[0][0].title)
	SaveGame.save_soon()
	changed.emit()


func _rise(place: PlaceData) -> void:
	if rank(place) == Rank.KNOWN:
		GameEvents.announced.emit("Terra conosciuta", "%s · il branco ti lascia un minuto in più" % place.title)
	else:
		var banner := Catalog.item(StringName(BANNER + String(place.id).trim_prefix("place_")))
		GameEvents.announced_with.emit("Terra tua", "%s · un fuoco ti aspetta acceso · il branco ti lascia due minuti in più" % place.title, [banner])
		Saga.give({banner: 1})


func _save() -> Dictionary:
	return {"got": _got, "taken": _taken}


func _load(saved: Dictionary) -> void:
	_got = {}
	_taken = {}
	_hunted = false
	_here = null
	var got: Variant = saved.get("got")
	var taken: Variant = saved.get("taken")
	for place in Catalog.places():
		var key := String(place.id)
		if got is Dictionary and got.get(key) is Array:
			_got[place.id] = _all.map(func(notch: NotchData) -> StringName: return notch.id).filter(func(id: StringName) -> bool: return String(id) in got[key])
		if taken is Dictionary and taken.has(key):
			_taken[place.id] = maxi(int(taken[key]), 0)
	changed.emit()
