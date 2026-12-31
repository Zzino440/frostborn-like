class_name Feats
extends Node
## Le imprese (docs/progression.md → «Imprese»): la lista di quello che il giocatore ha fatto tante volte, coi gradini già presi.
## Contano i fatti della saga dall'inizio della partita, quindi anche una partita di prima ha già i suoi: quello che le spetta
## arriva in una volta sola. Dati in data/feats/. Figlio dell'autoload Saga: `Saga.feats`.
## L'oro lascia sempre qualcosa: una runa, un trofeo o una regola che cambia (`FeatData.gives`), chiesta da chi la fa valere:
##   if Saga.feats.golden(&"feat_food"): …

signal changed
signal step_reached(feat: FeatData, step: int)   ## 1 bronzo, 2 argento, 3 oro

const DIR := "res://data/feats/"
const FAME: Array[int] = [60, 150, 400]
const METALS: Array[String] = ["bronzo", "argento", "oro"]
const TO_METALS: Array[String] = ["al bronzo", "all'argento", "all'oro"]
const NEAR := 0.1                                ## parte del traguardo che manca quando lo si dice (almeno una volta: 9 su 10)

var unseen := 0                                  ## gradini presi da quando si è guardata la lista
var fresh := {}                                  ## e di chi: id → gradini che si erano già visti (FeatsPage pianta gli altri)

var _all: Array[FeatData] = []
var _reached := {}                               ## id → gradini già premiati
var _waiting := false
var _told := {}                                  ## id → gradino per cui si è già detto che manca poco
var _quiet := true                               ## prima occhiata a una partita appena letta: quello che era già vicino non si dice


func _ready() -> void:
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_all.append(load(DIR + file))
	SaveGame.register_part(&"feats", _save, _load)
	Saga.changed.connect(_look_soon)


func all() -> Array[FeatData]:
	return _all


## Quante volte è stato fatto finora.
func count(feat: FeatData) -> int:
	if feat.event == &"floor":
		return Saga.deepest()
	if feat.different:
		return Saga.kinds(feat.event)
	if feat.targets.is_empty():
		return Saga.tally(feat.event)
	var total := 0
	for target in feat.targets:
		total += Saga.tally(feat.event, target)
	return total


## Gradini presi (0–3).
func steps(feat: FeatData) -> int:
	return int(_reached.get(feat.id, 0))


## L'oro di quell'impresa è preso: quello che lascia vale.
func golden(id: StringName) -> bool:
	return int(_reached.get(id, 0)) == METALS.size()


## Quanto dura l'effetto di un consumabile: un cibo, con l'oro dei piatti cucinati, il doppio.
func buff_time(item: ItemData) -> float:
	return item.buff_time * (2.0 if item.is_food and golden(&"feat_food") else 1.0)


## Gradini presi in tutto.
func total() -> int:
	var sum := 0
	for feat in _all:
		sum += steps(feat)
	return sum


## Il traguardo di adesso (l'ultimo, se è finita).
func goal(feat: FeatData) -> int:
	return feat.goals[mini(steps(feat), feat.goals.size() - 1)]


## Quelle cominciate, dalla più vicina al prossimo gradino; le finite in fondo.
func listed() -> Array[FeatData]:
	var out := _all.filter(func(feat: FeatData) -> bool: return count(feat) > 0)
	out.sort_custom(func(a: FeatData, b: FeatData) -> bool: return _nearness(a) > _nearness(b))
	return out


## Quante non sono ancora cominciate: si scoprono facendole.
func hidden() -> int:
	return _all.size() - listed().size()


func mark_seen() -> void:
	if unseen > 0:
		unseen = 0
		fresh = {}
		SaveGame.save_soon()
		changed.emit()


func _nearness(feat: FeatData) -> float:
	return -1.0 if steps(feat) == feat.goals.size() else float(count(feat)) / goal(feat)


func _look_soon() -> void:
	if not _waiting:
		_waiting = true
		_look.call_deferred()


## Premia i gradini appena passati: la Fama tutta insieme, un avviso solo se sono tanti (una partita cominciata prima delle
## imprese ne ha già parecchi).
func _look() -> void:
	_waiting = false
	var taken: Array[Array] = []                 # [impresa, gradino]
	for feat in _all:
		var counted := count(feat)
		while steps(feat) < feat.goals.size() and counted >= feat.goals[steps(feat)]:
			fresh[feat.id] = fresh.get(feat.id, steps(feat))
			_reached[feat.id] = steps(feat) + 1
			taken.append([feat, steps(feat)])
	_tell_near()
	if taken.is_empty():
		return
	unseen += taken.size()
	SaveGame.save_soon()
	var fame := 0
	for pair in taken:
		fame += FAME[pair[1] - 1]
		step_reached.emit(pair[0], pair[1])
		GameEvents.happened.emit(&"feat", pair[0].id)
	Progress.add(fame, taken[0][0].title if taken.size() == 1 else "Imprese")
	if taken.size() > 2:
		GameEvents.notice.emit(taken[0][0].icon, "Imprese", "%d gradini già tuoi · +%d Fama" % [taken.size(), fame])
	for pair in taken:
		var feat: FeatData = pair[0]
		if pair[1] == feat.goals.size():
			_crown(feat)
		elif taken.size() <= 2:
			GameEvents.notice.emit(feat.icon, "Impresa di %s" % METALS[pair[1] - 1], "%s · +%d Fama" % [feat.title, FAME[pair[1] - 1]])
	changed.emit()


## Al gradino dopo manca poco: un avviso piccolo, una volta per gradino («Manca poco all'argento», «Spaccalegna · 271/300»).
func _tell_near() -> void:
	for feat in _all:
		var step := steps(feat)
		if step == feat.goals.size() or _told.get(feat.id, -1) == step:
			continue
		var counted := count(feat)
		if counted * 2 <= goal(feat) or goal(feat) - counted > maxi(int(goal(feat) * NEAR), 1):
			continue
		_told[feat.id] = step
		if not _quiet:
			GameEvents.notice.emit(feat.icon, "Manca poco %s" % TO_METALS[step], "%s · %d/%d" % [feat.title, counted, goal(feat)])
	_quiet = false


## L'oro: annuncio grande, con la runa, il trofeo per la casa o la regola che da adesso cambia.
func _crown(feat: FeatData) -> void:
	var prize := "%s: %d" % [feat.text, feat.goals[-1]]
	if feat.rune:
		Progress.win_rune()
		prize += " · una runa da incidere"
	if feat.trophy:
		Saga.give({feat.trophy: 1})
		prize += " · %s" % feat.trophy.display_name
	if feat.gives:
		prize += " · %s" % feat.gives
	GameEvents.announced_with.emit("%s, d'oro" % feat.title, prize, [feat.trophy if feat.trophy else feat.icon])


func _save() -> Dictionary:
	return {"reached": _reached, "unseen": unseen}


func _load(saved: Dictionary) -> void:
	_reached = {}
	fresh = {}
	_told = {}
	_quiet = true
	var kept: Variant = saved.get("reached")
	if kept is Dictionary:
		for feat in _all:
			if kept.has(String(feat.id)):
				_reached[feat.id] = clampi(int(kept[String(feat.id)]), 0, feat.goals.size())
	unseen = maxi(int(saved.get("unseen", 0)), 0)
	changed.emit()
	if SaveGame.enabled:
		_look_soon()                             # i conti della saga si leggono prima di noi: qui si guarda se c'è già qualcosa
