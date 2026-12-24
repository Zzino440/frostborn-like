class_name Ravens
extends Node
## Le richieste dei corvi (docs/progression.md → «Sempre un obiettivo vicino…»), dal gradino 2 del focolare: tre alla volta,
## una nuova a ogni uscita, una si può cambiare a ogni uscita. Non scadono. Contano da quando il corvo le porta, si offrono
## solo quelle che adesso si possono fare. Dati in data/requests/ (ObjectiveData: `chapter` = re abbattuti da cui compare,
## `place` = dove si fa). Figlio dell'autoload Saga: `Saga.ravens`.

signal changed
signal arrived(request: ObjectiveData)          ## un corvo ne ha portata una nuova
signal served(request: ObjectiveData)           ## fatta: il premio è già nello zaino

const DIR := "res://data/requests/"
const ICON := preload("res://assets/third_party/game_icons/raven.svg")
const MOST := 3
const FROM_HEARTH := 2

var active: Array[StringName] = []              ## quelle di adesso, in ordine di arrivo
var unseen := false                             ## ce n'è una che il giocatore non ha ancora letto: il corvo resta sulla pietra
var can_swap := true                            ## a questa uscita se ne può ancora cambiare una
var served_count := 0

var _base := {}                                 ## id → conto della Saga quando è arrivata
var _past: Array[StringName] = []               ## già fatte o cambiate, dalla più vecchia: si ripropongono per ultime
var _all: Array[ObjectiveData] = []
var _counted := {}                              ## id → conto all'ultima occhiata
var _moved: StringName                          ## l'ultima che ha fatto un passo avanti, in questo luogo


func _ready() -> void:
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_all.append(load(DIR + file))
	_all.sort_custom(func(a: ObjectiveData, b: ObjectiveData) -> bool: return a.chapter * 100 + a.order < b.chapter * 100 + b.order)
	SaveGame.register_part(&"ravens", _save, _load)
	Hearth.raised.connect(func(_level: int) -> void: refill(MOST))
	Seasons.day_passed.connect(func(_day: int) -> void:
		can_swap = true
		refill(1)
		changed.emit())
	Saga.changed.connect(_check, CONNECT_DEFERRED)
	GameEvents.place_entered.connect(func(place: PlaceData) -> void:
		_moved = &""
		if place.id != Saga.HOME or not is_open():
			return
		if active.is_empty() and _past.is_empty():   # partita di prima dei corvi: il focolare era già alto
			refill(MOST)
		if unseen:
			GameEvents.notice.emit(ICON, "Un corvo sulla pietra", "Porta una richiesta: è davanti a casa"))


func is_open() -> bool:
	return Hearth.level >= FROM_HEARTH


func all() -> Array[ObjectiveData]:
	return _all


func requests() -> Array[ObjectiveData]:
	var out: Array[ObjectiveData] = []
	for id in active:
		out.append(_find(id))
	return out


func count(request: ObjectiveData) -> int:
	return clampi(Saga.tally(request.event, request.target) - int(_base.get(request.id, 0)), 0, request.quantity)


## Quella da tenere sott'occhio adesso (segnalatore dell'HUD): l'ultima che ha fatto un passo avanti, altrimenti una che si fa in
## questo luogo, altrimenti la più vicina a finire. null = nessuna.
func now() -> ObjectiveData:
	var here := StringName(SaveGame.place.get_file().get_basename())
	var best: ObjectiveData = null
	var most := -1.0
	for request in requests():
		var rank := float(count(request)) / request.quantity + (4.0 if request.id == _moved else 2.0 if request.place == here else 0.0)
		if rank > most:
			best = request
			most = rank
	return best


## Le richieste per cui vale la pena andare in un luogo (mappa del mondo): id del luogo → richieste. `places`: i luoghi veri, con
## le risorse. Quello che si crea si fa a casa e non è in nessuna terra.
func by_place(places: Array[PlaceData]) -> Dictionary:
	var out := {}
	for request in requests():
		for id in _lands_of(request, places):
			out.get_or_add(id, []).append(request)
	return out


## La terra scritta nella richiesta; altrimenti dove si trova la cosa chiesta, o la terra più facile con una pietra non letta.
func _lands_of(request: ObjectiveData, places: Array[PlaceData]) -> Array[StringName]:
	var out: Array[StringName] = []
	if request.place != &"":
		out.append(request.place)
	elif request.event in [&"gathered", &"looted"]:
		for place in Saga.places_for(Catalog.item(request.target), places):
			out.append(place.id)
	elif request.event == &"stone":
		var land := Saga.place_with_stone()
		if land:
			out.append(land.id)
	return out


## Porta fino a `most` richieste nuove, finché ce ne sono tre.
func refill(most: int) -> void:
	if not is_open():
		return
	for i in most:
		if active.size() >= MOST:
			return
		var next := _pick()
		if not next:
			return
		active.append(next.id)
		_base[next.id] = Saga.tally(next.event, next.target)
		unseen = true
		arrived.emit(next)
		SaveGame.save_soon()
		changed.emit()


## Il corvo si riprende quella e ne lascia un'altra: una a uscita.
func swap(request: ObjectiveData) -> bool:
	if not can_swap or not request.id in active:
		return false
	var next := _pick()
	if not next:                                 # non c'è altro da chiedere: resta quella, col suo conto
		return false
	var at := active.find(request.id)
	_forget(request)
	can_swap = false
	active.insert(at, next.id)
	_base[next.id] = Saga.tally(next.event, next.target)
	SaveGame.save_soon()
	changed.emit()
	return true


func mark_seen() -> void:
	if unseen:
		unseen = false
		SaveGame.save_soon()
		changed.emit()


## Si può fare adesso: la terra è aperta, la ricetta pure, la pietra c'è.
func is_possible(request: ObjectiveData) -> bool:
	if request.chapter > Progress.kings.size():
		return false
	if request.place != &"":
		var place := Catalog.place(request.place)
		if not place or not Progress.is_open(place):
			return false
	match request.event:
		&"made":
			return RecipeBook.making(Catalog.item(request.target)).any(func(r: RecipeData) -> bool:
				var station := Catalog.station(r.station)
				return r.level <= Progress.level and (r.station == &"" or (station != null and SaveGame.has_built(station.id))))
		&"stone":
			return Saga.has_stones_left()
	return true


## La prossima da portare: a caso tra le possibili più nuove (dell'anello di adesso o di quello prima), le già viste per ultime.
## Caduti tutti i re restano quelle dell'ultimo anello: dopo il finale i corvi continuano a venire.
func _pick() -> ObjectiveData:
	var fresh: Array[ObjectiveData] = []
	var oldest: ObjectiveData = null
	var newest_ring: int = _all.back().chapter
	for request in _all:
		if request.id in active or request.chapter < mini(Progress.kings.size() - 1, newest_ring) or not is_possible(request) \
				or active.any(func(id: StringName) -> bool: return _find(id).event == request.event and _find(id).target == request.target):
			continue
		if not request.id in _past:
			fresh.append(request)
		elif not oldest or _past.find(request.id) < _past.find(oldest.id):
			oldest = request
	return fresh.pick_random() if not fresh.is_empty() else oldest


func _check() -> void:
	for request in requests():
		var counted := count(request)
		if counted > int(_counted.get(request.id, 0)):
			_moved = request.id
		_counted[request.id] = counted
		if counted < request.quantity:
			continue
		_forget(request)
		served_count += 1
		SaveGame.save_soon()
		served.emit(request)
		GameEvents.notice.emit(ICON, "Richiesta dei corvi", "%s: fatto" % request.title)
		Progress.add(request.fame, request.title)
		Saga.give(request.rewards)
		GameEvents.happened.emit(&"request", request.id)
		changed.emit()


func _forget(request: ObjectiveData) -> void:
	active.erase(request.id)
	_base.erase(request.id)
	_counted.erase(request.id)
	_past.erase(request.id)
	_past.append(request.id)


func _find(id: StringName) -> ObjectiveData:
	for request in _all:
		if request.id == id:
			return request
	return null


func _save() -> Dictionary:
	return {"active": active, "base": _base, "past": _past, "can_swap": can_swap, "unseen": unseen, "served": served_count}


func _load(saved: Dictionary) -> void:
	active.clear()
	_base = {}
	_counted = {}
	_past.clear()
	var saved_active: Variant = saved.get("active")
	var saved_base: Variant = saved.get("base")
	if saved_active is Array:
		for id in saved_active:
			if _find(StringName(str(id))) and not StringName(str(id)) in active and active.size() < MOST:
				active.append(StringName(str(id)))
				_base[active.back()] = int(saved_base.get(str(id), 0)) if saved_base is Dictionary else 0
	var saved_past: Variant = saved.get("past")
	if saved_past is Array:
		for id in saved_past:
			_past.append(StringName(str(id)))
	can_swap = bool(saved.get("can_swap", true))
	unseen = bool(saved.get("unseen", false))
	served_count = int(saved.get("served", 0))
	changed.emit()
