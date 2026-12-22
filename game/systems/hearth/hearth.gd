extends Node
## Il focolare, cioè il livello della base (autoload Hearth, docs/progression.md → «Il focolare»): da spento a LEVELS, un
## gradino alla volta. Ogni gradino apre una stazione, un servizio o un baule in più: `BuildPieceData.unlock_tier` è il
## livello che serve per costruire un pezzo. Costi e testi in data/hearth/ (HearthLevelData); il costo lo toglie chi chiama.

signal changed
signal raised(level: int)      ## salito di un gradino (1 = acceso la prima volta: fine del risveglio)

const DIR := "res://data/hearth/"
const FIRST_CHESTS := 4        ## bauli prima che i gradini ne diano altri

var level := 0                 ## 0 = spento: la partita comincia qui

var _levels: Array[HearthLevelData] = []


func _ready() -> void:
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_levels.append(load(DIR + file))
	_levels.sort_custom(func(a: HearthLevelData, b: HearthLevelData) -> bool: return a.level < b.level)
	SaveGame.register_part(&"hearth", func() -> Dictionary: return {"level": level}, _load)


func is_lit() -> bool:
	return level > 0


func levels() -> Array[HearthLevelData]:
	return _levels


func data(of_level: int) -> HearthLevelData:
	for entry in _levels:
		if entry.level == of_level:
			return entry
	return null


## Il gradino dopo (null = è al massimo).
func next() -> HearthLevelData:
	return data(level + 1)


## Il re che il gradino chiede è stato abbattuto (i materiali li controlla il pannello).
func can_raise() -> bool:
	return next() != null and (next().king == &"" or Progress.has_beaten(next().king))


func raise() -> void:
	if not can_raise():
		return
	level += 1
	SaveGame.save_soon()
	raised.emit(level)
	GameEvents.happened.emit(&"hearth", &"")
	changed.emit()


## Il pezzo si può costruire a questo livello.
func allows(piece: BuildPieceData) -> bool:
	return piece.unlock_tier <= level


func max_chests() -> int:
	var most := FIRST_CHESTS
	for entry in _levels:
		if entry.level <= level:
			most += entry.chests
	return most


## {} = partita nuova (spento), o salvataggio di prima del focolare: chi ha già giocato lo trova acceso, al livello
## della stazione più avanti che ha costruito.
func _load(saved: Dictionary) -> void:
	level = 0
	if saved.is_empty() and SaveGame.has_progress():
		level = 1
		for piece: StringName in [&"build_workbench", &"build_forge", &"build_tannery", &"build_loom"]:
			if SaveGame.has_built(piece):
				level = maxi(level, (load("res://data/build/%s.tres" % piece) as BuildPieceData).unlock_tier)
	else:
		level = clampi(int(saved.get("level", 0)), 0, maxi(_levels.size(), 1))
	changed.emit()
