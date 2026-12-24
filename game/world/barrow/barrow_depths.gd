class_name BarrowDepths
extends Node
## Il tumulo senza fondo (docs/dungeon.md): caduto il Senza Nome, sotto la sua sala la scala continua. A ogni piano due o tre stanze
## e un'altra scala; i morti sono più forti del 12% a piano; ogni cinque c'è un re già visto e da lì in poi una regola in più.
## Fra un piano e l'altro si sceglie un aiuto fra tre, che vale finché non si esce, o si esce col bottino.
## Sta sotto il suo `Barrow`, che rimonta le stanze a ogni piano.

const KING_EVERY := 5
const HARDER := 1.12
const RICHER := 0.1                    ## argento in più a ogni piano
const RULES: Array[StringName] = [&"dark", &"blood", &"again", &"fast"]     ## una in più a ogni re
const KINGS: Array[String] = ["hunter", "smith", "frost", "nameless"]
const CHOICE := preload("res://game/ui/barrow/depths_choice.tscn")
const ICONS := "res://assets/third_party/game_icons/%s.svg"
const HELPS: Array = [                 ## nome, icona, statistica → quanto
	["Pelle di lupo", "wolf_head", {StatModifier.Stat.DEFENSE: 6.0}],
	["Sangue caldo", "heart_inside", {StatModifier.Stat.MAX_HEALTH: 30.0}],
	["Mano pesante", "muscle_up", {StatModifier.Stat.WEAPON_DAMAGE: 0.12}],
	["Passo di volpe", "dodging", {StatModifier.Stat.MOVE_SPEED: 0.08}],
	["Fame di battaglia", "crossed_axes", {StatModifier.Stat.KILL_HEAL: 6.0}],
	["Respiro lungo", "campfire", {StatModifier.Stat.HEALING: 0.6}],
	["Scudo di cenere", "shield_reflect", {StatModifier.Stat.DAMAGE_REDUCTION: 0.07}],
	["Voce antica", "rune_stone", {StatModifier.Stat.GALDR_HASTE: 0.15}],
	["Filo duro", "rune_sword", {StatModifier.Stat.WEAR_SAVING: 0.4}],
	["Nome che resta", "scroll_unfurled", {StatModifier.Stat.FAME: 0.25}],
	["Orso in piedi", "bear_head", {StatModifier.Stat.MAX_HEALTH: 15.0, StatModifier.Stat.DEFENSE: 3.0}],
	["Occhio del corvo", "raven", {StatModifier.Stat.WEAPON_DAMAGE: 0.07, StatModifier.Stat.MOVE_SPEED: 0.04}],
]

var depth := 1
var taken: Array[int] = []             ## aiuti presi, indici in HELPS (anche due volte lo stesso)

var _barrow: Barrow
var _choosing := false


func setup(barrow: Barrow) -> void:
	_barrow = barrow
	name = "Depths"


func _exit_tree() -> void:
	var player := _barrow.visitor()
	if is_instance_valid(player):
		player.stats.remove_source(&"depths")


func is_king_floor() -> bool:
	return depth % KING_EVERY == 0


## Il re di questo piano: i quattro a turno.
func king() -> BarrowData:
	return load("res://data/barrows/barrow_%s.tres" % KINGS[(depth / KING_EVERY - 1) % KINGS.size()])


## Pietra e fuoco: cambiano dopo ogni re, un tumulo alla volta.
func look() -> BarrowData:
	return load("res://data/barrows/barrow_%s.tres" % KINGS[(depth - 1) / KING_EVERY % KINGS.size()])


func strength() -> float:
	return pow(HARDER, depth - 1)


func silver_factor() -> float:
	return 1.0 + RICHER * (depth - 1)


## Regole che valgono a questo piano: nessuna fino al primo re, poi una in più a ogni re.
func rules() -> Array[StringName]:
	return RULES.slice(0, mini(depth / KING_EVERY, RULES.size()))


## L'oro dell'impresa dei piani: si parte già con un aiuto.
func bind(player: Node3D) -> void:
	if Saga.feats.golden(&"feat_floors"):
		taken.append(randi_range(0, HELPS.size() - 1))
	player.stats.add_source(&"depths", _give)
	_announce()


func _give(stat: StatModifier.Stat) -> float:
	var total := 0.0
	for i in taken:
		total += HELPS[i][2].get(stat, 0.0)
	return total


## In fondo alla scala: il piano è fatto, si sceglie.
func finish_floor() -> void:
	if _choosing:
		return
	_choosing = true
	BarrowLog.reached(depth)
	GameEvents.happened.emit(&"floor", _barrow.data.place)
	var three: Array[int] = []
	while three.size() < 3:
		var i := randi_range(0, HELPS.size() - 1)
		if not i in three:
			three.append(i)
	var view := CHOICE.instantiate()
	add_child(view)
	view.open(_barrow.visitor(), depth, three)
	view.chosen.connect(_go_down)
	view.left.connect(_barrow.exit_reached.emit)      # `_choosing` resta: è ancora sulla scala, e la scelta si riaprirebbe


## «Torna» dalla mappa del mondo: di nuovo in cima al piano, che si può rifinire.
func came_back() -> void:
	_choosing = false


func _go_down(help: int) -> void:
	taken.append(help)
	depth += 1
	var screen := LoadingScreen.of(self)
	if screen:
		await screen.raise()
	_barrow.rebuild()
	_barrow.visitor().stats.refresh()
	_choosing = false
	if screen:
		await screen.cover(_barrow, _barrow.visitor())
	_announce()


func _announce() -> void:
	var lines: Array[String] = []
	if depth == 1 and not taken.is_empty():
		lines.append("Con te: %s" % HELPS[taken[0]][0])
	if is_king_floor():
		lines.append("Qualcuno ti aspetta in fondo")
	for rule in rules():
		lines.append(BarrowTrials.ALL[rule][1])
	GameEvents.announced.emit("Piano %d" % depth, " · ".join(lines))
