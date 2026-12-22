extends Node
## La saga (autoload Saga, docs/progression.md): la catena di obiettivi della storia, uno alla volta, e i conti di tutto
## quello che il giocatore ha fatto. I conti partono dall'inizio della partita: un obiettivo già fatto si chiude da solo.
## Chi aggiunge un fatto nuovo lo annuncia con GameEvents (o `GameEvents.happened`): qui si conta da solo.

signal changed                                  ## obiettivo o conti cambiati
signal completed(objective: ObjectiveData)
signal chapter_opened(chapter: int)

const DIR := "res://data/saga/"

var tallies := {}                               ## «fatto:bersaglio» → quante volte; «fatto:» = con qualunque bersaglio
var done: Array[StringName] = []                ## obiettivi chiusi
var pinned: Resource                            ## «Segna»: RecipeData, BuildPieceData o HearthLevelData da tenere sullo schermo (null = niente)

var _objectives: Array[ObjectiveData] = []      ## tutti, in ordine


func _ready() -> void:
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_objectives.append(load(DIR + file))
	_objectives.sort_custom(func(a: ObjectiveData, b: ObjectiveData) -> bool: return a.chapter * 100 + a.order < b.chapter * 100 + b.order)
	SaveGame.register_part(&"saga", _save, _load)
	GameEvents.gathered.connect(func(item: ItemData, quantity: int) -> void: note(&"gathered", item.id, quantity))
	GameEvents.looted.connect(func(item: ItemData, quantity: int) -> void: note(&"looted", item.id, quantity))
	GameEvents.crafted.connect(func(item: ItemData, quantity: int) -> void: note(&"crafted", item.id, quantity))
	GameEvents.produced.connect(func(item: ItemData, quantity: int) -> void: note(&"produced", item.id, quantity))
	GameEvents.used.connect(func(item: ItemData) -> void: note(&"used", item.id))
	GameEvents.built.connect(func(piece: Resource) -> void: note(&"built", piece.id))
	GameEvents.upgraded.connect(func(piece: Resource) -> void: note(&"upgraded", piece.id))
	GameEvents.enemy_killed.connect(func(data: Resource, _enemy: Node3D) -> void: note(&"killed", data.id))
	GameEvents.chest_opened.connect(func(_body: Node3D) -> void: note(&"chest", &""))
	GameEvents.place_entered.connect(func(place: PlaceData) -> void: note(&"place", place.id))
	GameEvents.happened.connect(func(what: StringName, target: StringName) -> void: note(what, target))
	Seasons.day_passed.connect(func(_day: int) -> void: note(&"day", &""))


## Un fatto è successo `quantity` volte: si conta col suo bersaglio e nel totale.
func note(event: StringName, target: StringName, quantity := 1) -> void:
	var keys := ["%s:" % event]
	if target != &"":
		keys.append("%s:%s" % [event, target])
	for key in keys:
		tallies[key] = int(tallies.get(key, 0)) + quantity
	SaveGame.save_soon()
	changed.emit()
	_check.call_deferred()   # dopo chi ha annunciato il fatto: il premio può riempire lo zaino


func tally(event: StringName, target := &"") -> int:
	return int(tallies.get("%s:%s" % [event, target], 0))


func objectives() -> Array[ObjectiveData]:
	return _objectives


## L'obiettivo di adesso: il primo non chiuso (null = storia finita).
func current() -> ObjectiveData:
	for objective in _objectives:
		if not objective.id in done:
			return objective
	return null


## A che punto è un obiettivo, al massimo la sua quantità.
func count(objective: ObjectiveData) -> int:
	return mini(tally(objective.event, objective.target), objective.quantity)


## «Segna» su una ricetta, un pezzo o un gradino del focolare: il segnalatore conta cosa manca e dove si trova. null = togli.
func pin(thing: Resource) -> void:
	pinned = thing
	SaveGame.save_soon()
	changed.emit()


## Chiude l'obiettivo di adesso se è già fatto, e i successivi se lo sono anche loro.
func _check() -> void:
	var objective := current()
	if not objective or count(objective) < objective.quantity:
		return
	done.append(objective.id)
	SaveGame.save_soon()
	completed.emit(objective)
	Progress.add(objective.fame, objective.title)
	var next := current()
	if next and next.chapter != objective.chapter:
		chapter_opened.emit(next.chapter)
	changed.emit()
	_check.call_deferred()


func _save() -> Dictionary:
	return {"tallies": tallies, "done": done, "pinned": pinned.resource_path if pinned else ""}


func _load(saved: Dictionary) -> void:
	tallies = {}
	var saved_tallies: Variant = saved.get("tallies")
	if saved_tallies is Dictionary:
		for key in saved_tallies:
			tallies[str(key)] = int(saved_tallies[key])
	done.clear()
	var saved_done: Variant = saved.get("done")
	if saved_done is Array:
		for id in saved_done:
			done.append(StringName(str(id)))
	var path := str(saved.get("pinned", "")).simplify_path()
	pinned = load(path) if path.begins_with("res://data/") and ResourceLoader.exists(path) else null
	changed.emit()
