extends Node
## Il focolare, cioè il livello della base (autoload Hearth, docs/progression.md → «Il focolare»): da spento a LEVELS, un
## gradino alla volta. Ogni gradino apre una stazione, un servizio o un baule in più: `BuildPieceData.unlock_tier` è il
## livello che serve per costruire un pezzo. Costi e testi in data/hearth/ (HearthLevelData); si paga con quello che c'è nello
## zaino e nei bauli della base (`pay_and_raise`).
## Accanto al fuoco acceso ci si riposa (`rest`): «Riposato» dà Fama e cure per il viaggio dopo, di più a certi gradini
## (`HearthLevelData.rest`), e dura di più in una casa comoda (`comfort`: BuildPieceData.comfort dei pezzi diversi nel recinto).

signal changed
signal raised(level: int)      ## salito di un gradino (1 = acceso la prima volta: fine del risveglio)

const DIR := "res://data/hearth/"
const PIECES := "res://data/build/"
const REST_GOLD := 5           ## minuti in più con l'oro dei giorni passati fuori
const FIRST_CHESTS := 4        ## bauli prima che i gradini ne diano altri
const ANNOUNCE_AFTER := 1.5    ## dalla fiammata alla scritta grande col nome del gradino (s)
const RESTED := &"rested"      ## id dell'effetto «Riposato» (PlayerStats)
const REST_MINUTES := 8        ## durata senza comodità; +1 minuto per punto
const REST_MOST := 20
const REST_ICON := preload("res://assets/third_party/game_icons/campfire.svg")
const HERE := &"hearth"        ## `RecipeData.station` di quello che si fa a mano sul fuoco acceso
const STATION_PIECE := {&"runes": "build_rune_altar"}   ## stazioni il cui pezzo non si chiama build_<stazione>

var level := 0                 ## 0 = spento: la partita comincia qui
var oaths := Oaths.new()       ## i giuramenti fatti davanti al fuoco

var _levels: Array[HearthLevelData] = []
var _pieces: Dictionary[ItemData, BuildPieceData] = {}   ## oggetto da arredo → il suo pezzo (baule, stazioni, arredi)


func _ready() -> void:
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_levels.append(load(DIR + file))
	_levels.sort_custom(func(a: HearthLevelData, b: HearthLevelData) -> bool: return a.level < b.level)
	SaveGame.register_part(&"hearth", func() -> Dictionary: return {"level": level}, _load)
	add_child(oaths)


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
	# Prima si guarda la fiammata, poi arriva la scritta: la sua fascia sta proprio sopra il fuoco.
	get_tree().create_timer(ANNOUNCE_AFTER).timeout.connect(_announce.bind(data(level)))


func _announce(step: HearthLevelData) -> void:
	if step.level == level:   # nel frattempo può essere cominciata un'altra partita
		var news := Array(step.opens).map(func(line: String) -> String: return line.get_slice(":", 0))
		if step.level > 1 and not step.rest.is_empty():
			news.append("Riposo più forte")
		GameEvents.announced_with.emit("Focolare %d · %s" % [step.level, step.title], "Si apre: %s" % "  ·  ".join(news), step.icons)


## Quanti ce ne sono fra lo zaino e i bauli della base.
func owned(item: ItemData, player: Node) -> int:
	return Supplies.count(item, player)


## C'è tutto quello che il gradino dopo chiede.
func can_pay(player: Node) -> bool:
	var step := next()
	return step != null and step.cost.keys().all(func(item: ItemData) -> bool: return owned(item, player) >= step.cost[item])


## Paga (prima lo zaino, poi i bauli) e sale di un gradino. Falso, senza togliere niente, se manca qualcosa o il re.
func pay_and_raise(player: Node) -> bool:
	if not can_raise() or not can_pay(player):
		return false
	var cost := next().cost
	for item: ItemData in cost:
		Supplies.take(item, cost[item], player)
	raise()
	return true


## Il pezzo si può costruire a questo livello.
func allows(piece: BuildPieceData) -> bool:
	return piece.unlock_tier <= level


## Cosa manca per costruirlo: «Focolare 3».
func needs(piece: BuildPieceData) -> String:
	return "Focolare %d" % piece.unlock_tier


## Come `allows`, per l'oggetto da mettere nella base (banco, fucina, tavolo…): il Crafting lo mostra chiuso con `item_needs`.
## Un oggetto che non è un arredo si può sempre fare.
func allows_item(item: ItemData) -> bool:
	var piece := piece_of(item)
	return piece == null or allows(piece)


func item_needs(item: ItemData) -> String:
	return "" if allows_item(item) else needs(piece_of(item))


## Il pezzo che si mette giù con questo oggetto (null = non è un arredo).
func piece_of(item: ItemData) -> BuildPieceData:
	if _pieces.is_empty():
		for piece in _all_pieces():
			if piece.kind not in [BuildPieceData.Kind.FLOOR, BuildPieceData.Kind.WALL]:
				_pieces[piece.cost.keys()[0]] = piece
	return _pieces.get(item)


## La stazione della ricetta c'è: nessuna, il fuoco acceso, o quella costruita nella base.
func has_station(station: StringName) -> bool:
	return station == &"" or (is_lit() if station == HERE else SaveGame.has_built(STATION_PIECE.get(station, "build_" + station)))


## Punti di comodità della casa: ogni pezzo conta una volta sola.
func comfort() -> int:
	var plot := _plot()
	var total := 0
	if plot:
		for piece: BuildPieceData in plot.placed().values():
			total += piece.comfort
	return total


func rest_minutes() -> int:
	return mini(REST_MINUTES + comfort(), REST_MOST) + (REST_GOLD if Saga.feats.golden(&"feat_days") else 0)


## Cosa aggiungerebbe comodità, da quello che si può già avere: i primi `most` pezzi che mancano.
func comfort_ideas(most := 3) -> Array[BuildPieceData]:
	var plot := _plot()
	var out: Array[BuildPieceData] = []
	if not plot:
		return out
	var here := plot.placed()
	for piece in _all_pieces():
		if piece.comfort > 0 and not here.has(piece.id) and _can_be_made(piece):
			out.append(piece)
	out.sort_custom(func(a: BuildPieceData, b: BuildPieceData) -> bool:
		return [a.unlock_tier, -a.comfort, String(a.id)] < [b.unlock_tier, -b.comfort, String(b.id)])
	return out.slice(0, most)


## Pavimenti e muri si posano, un arredo ha la sua ricetta. I trofei dei re no: si trovano, non sono un consiglio.
func _can_be_made(piece: BuildPieceData) -> bool:
	return piece.kind in [BuildPieceData.Kind.FLOOR, BuildPieceData.Kind.WALL] \
			or RecipeBook.all().any(func(r: RecipeData) -> bool: return r.result == piece.cost.keys()[0])


## L'icona del pezzo come la si conosce: per un arredo quella del suo oggetto nello zaino.
func icon_of(piece: BuildPieceData) -> Texture2D:
	if piece.kind not in [BuildPieceData.Kind.FLOOR, BuildPieceData.Kind.WALL]:
		var item: ItemData = piece.cost.keys()[0]
		if item.icon:
			return item.icon
	return piece.icon


## Il PG si è riposato accanto al fuoco: l'effetto riparte da capo. L'avviso solo se era finito o quasi.
func rest(player: Node) -> void:
	var left := 0.0
	for buff in player.stats.buffs():
		if buff.id == RESTED:
			left = buff.time_left
	var seconds := rest_minutes() * 60.0
	if left > seconds - 5.0:
		return
	player.stats.add_buff(RESTED, "Riposato", REST_ICON, rest_gives(), seconds)
	if left < seconds * 0.5:
		var gives := rest_lines()
		if gives.size() > 2:   # l'elenco intero sta nel pannello del focolare: su una riga sola passerebbe lo schermo
			gives = [gives[0], "altri %d vantaggi" % (gives.size() - 1)]
		GameEvents.notice.emit(REST_ICON, "Riposato", "%s per %d minuti" % [" e ".join(gives), rest_minutes()])
		GameEvents.happened.emit(&"rest", &"")


## Cosa dà «Riposato» adesso: la somma di quello che aggiungono i gradini accesi.
func rest_gives() -> Array[StatModifier]:
	var out: Array[StatModifier] = []
	for entry in _levels:
		if entry.level > level:
			break
		for gain in entry.rest:
			var same := out.filter(func(m: StatModifier) -> bool: return m.stat == gain.stat)
			if same.is_empty():
				out.append(StatModifier.make(gain.stat, gain.value))
			else:
				same[0].value += gain.value
	return out


## «+10% Fama», «+50% Vita da cibo e cure»…, una riga l'una.
func rest_lines() -> PackedStringArray:
	return PackedStringArray(rest_gives().map(func(m: StatModifier) -> String: return StatModifier.describe(m.stat, m.value)))


func max_chests() -> int:
	var most := FIRST_CHESTS + int(Saga.feats.golden(&"feat_built"))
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


func _plot() -> BasePlot:
	return get_tree().get_first_node_in_group(&"base_plot") as BasePlot


func _all_pieces() -> Array[BuildPieceData]:
	var out: Array[BuildPieceData] = []
	for file in ResourceLoader.list_directory(PIECES):
		var piece := load(PIECES + file) as BuildPieceData
		if piece:
			out.append(piece)
	return out
