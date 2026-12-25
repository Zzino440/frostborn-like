class_name Oaths
extends Node
## I giuramenti (docs/progression.md → «I giuramenti»): al focolare, dal gradino che li apre (HearthLevelData.oaths), si giura
## una regola più dura per il prossimo viaggio. Chi torna vivo con un sigillo ha mantenuto la parola: prende una parte in più
## della Fama fatta nelle terre, e con DOUBLE_SEAL insieme il sigillo vale due. Chi cade, o torna senza sigillo, resta con quella
## di sempre. Valgono nelle terre e nelle loro cripte; nei tumuli ci sono i bracieri (BarrowTrials).
## Figlio dell'autoload Hearth: `Hearth.oaths`.
##   if Hearth.oaths.forbids(&"heal"): …          pace = Hearth.oaths.factor(place, &"hunt_time")

signal changed                          ## giurato, sciolto, più Fama da parte, sigillo preso
signal kept(fame: int)                  ## a casa con la parola mantenuta: la Fama è già data

const DIR := "res://data/oaths/"
const ICON := preload("res://assets/ui/icons/ui_oath_base_icon_v01.svg")
const DOUBLE_SEAL := 3                  ## con tanti insieme il sigillo vale due
const SOURCE := &"oath"                 ## fonte di PlayerStats: quello che i vestiti non danno più

var sworn: Array[OathData] = []         ## quelli del prossimo viaggio, o di questo
var out := false                        ## il viaggio è cominciato: dalla prima terra fino a casa
var earned := 0.0                       ## Fama in più messa da parte: si prende tornando
var proven: Array[StringName] = []      ## terre dove in questo viaggio si è preso un sigillo
var best := {}                          ## terra → quanti insieme al massimo, mantenuti
var broken := -1                        ## quanta se n'è persa nell'ultima morte (-1 = non aveva giurato)

var _all: Array[OathData] = []
var _here: PlaceData


func _ready() -> void:
	name = "Oaths"
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_all.append(load(DIR + file))
	_all.sort_custom(func(a: OathData, b: OathData) -> bool: return a.order < b.order)
	SaveGame.register_part(&"oaths", _save, _load)
	ZoneRules.add(_dress)
	GameEvents.place_entered.connect(_on_place_entered)
	GameEvents.player_died.connect(_on_player_died.unbind(1))
	GameEvents.happened.connect(_on_happened)
	Progress.fame_gained.connect(_on_fame)


func all() -> Array[OathData]:
	return _all


## Quanti se ne possono fare insieme adesso (0 = il focolare non li apre ancora).
func most() -> int:
	var total := 0
	for entry in Hearth.levels():
		total += entry.oaths if entry.level <= Hearth.level else 0
	return total + int(total > 0 and Saga.feats.golden(&"feat_oaths"))


func swear(oaths: Array[OathData]) -> void:
	if not out and oaths.size() <= most():
		sworn = oaths.duplicate()
		SaveGame.save_soon()
		changed.emit()


## Parte in più della Fama con questi giuramenti.
static func worth(oaths: Array[OathData]) -> float:
	return oaths.reduce(func(sum: float, oath: OathData) -> float: return sum + oath.fame, 0.0)


## «Digiuno, Preda».
func names() -> String:
	return ", ".join(PackedStringArray(sworn.map(func(oath: OathData) -> String: return oath.title)))


## Luoghi dove valgono.
static func holds_in(place: PlaceData) -> bool:
	return place != null and place.difficulty != PlaceData.Difficulty.NONE and place.kind != PlaceData.Kind.BARROW


## Adesso si è in una terra con la parola data.
func active() -> bool:
	return out and holds_in(_here)


func forbids(what: StringName) -> bool:
	return active() and sworn.any(func(oath: OathData) -> bool: return oath.forbids == what)


## Il prodotto di un numero dei giuramenti fatti (`enemy_might`, `enemy_count`, `hunt_time`) in quel luogo; 1 = come sempre.
func factor(place: PlaceData, what: StringName) -> float:
	var out_of_all := 1.0
	if holds_in(place):
		for oath in sworn:
			out_of_all *= oath.get(what)
	return out_of_all


## Il tempo che si è giurato di trovare in quel luogo (vuoto = quello della giornata).
func sky(place: PlaceData) -> StringName:
	if holds_in(place):
		for oath in sworn:
			if oath.sky != &"":
				return oath.sky
	return &""


## Cosa manca per mantenerlo, detto al giocatore.
func hint() -> String:
	if not out:
		return "Vale dalla prima terra in cui entri: porta a casa un sigillo."
	if not proven.is_empty():
		return "Hai quello che serve: torna a casa vivo."
	var bearer := get_tree().get_first_node_in_group(SealBearer.GROUP)
	return "Il sigillo è qui: %s. Prendilo e torna vivo." % bearer.get_parent().data.display_name if bearer else "Prendi un sigillo e torna vivo."


func _dress(props: ZoneProps, place: PlaceData) -> void:
	if holds_in(place) and not sworn.is_empty():
		ZoneRules.weaken_enemies(props, factor(place, &"enemy_might"))
		ZoneRules.scale_enemies(props, factor(place, &"enemy_count"))


func _on_place_entered(place: PlaceData) -> void:
	_here = place
	if place.difficulty == PlaceData.Difficulty.NONE:
		if out:
			_settle()
	elif holds_in(place) and not sworn.is_empty():
		out = true
		if not get_tree().has_group(SealBearer.GROUP):
			_prove(place)                  # la prima volta in un anello nessuno porta un sigillo: basta tornare
		SaveGame.save_soon()
		changed.emit()
	_bare()


func _on_happened(what: StringName, _target: StringName) -> void:
	if what == &"seal" and active():
		_prove(_here)
		changed.emit()


func _prove(place: PlaceData) -> void:
	if not place.id in proven:
		proven.append(place.id)


func _on_fame(amount: int, _reason: String) -> void:
	if active():
		earned += amount * worth(sworn)
		changed.emit()


## A casa. Mantenuto: la Fama messa da parte, il segno sulla terra, e con tre insieme un secondo sigillo.
func _settle() -> void:
	var fame := roundi(earned)
	var oaths := sworn.duplicate()
	var lands := proven.duplicate()
	_clear()
	if lands.is_empty():
		GameEvents.notice.emit(ICON, "Giuramento non mantenuto", "Sei tornato senza un sigillo")
		return
	for land: StringName in lands:
		best[land] = maxi(int(best.get(land, 0)), oaths.size())
	GameEvents.announced_with.emit("Parola mantenuta", "+%d Fama" % fame if fame > 0 else "", oaths.map(func(oath: OathData) -> Texture2D: return oath.icon))
	Progress.add(fame, "Giuramento", true)
	if oaths.size() >= DOUBLE_SEAL:
		SealBearer.hand_over(Catalog.place(lands[-1]).difficulty)
	for oath: OathData in oaths:
		GameEvents.happened.emit(&"oath", oath.id)      # l'impresa li conta
	kept.emit(fame)


func _on_player_died() -> void:
	broken = roundi(earned) if out else -1
	if out:
		_clear()
		_bare()


func _clear() -> void:
	sworn = []
	proven = []
	out = false
	earned = 0.0
	SaveGame.save_soon()
	changed.emit()


## Petto nudo: difesa, riduzione e bonus di tipo dei vestiti non contano (quelli di rune e doni sì).
func _bare() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if not player:
		return
	player.armor.off = forbids(&"armor")
	if player.armor.off:
		player.stats.add_source(SOURCE, func(stat: StatModifier.Stat) -> float:
			return -player.equipment.get_stat(stat) if stat in [StatModifier.Stat.DEFENSE, StatModifier.Stat.DAMAGE_REDUCTION] else 0.0)
	else:
		player.stats.remove_source(SOURCE)


func _save() -> Dictionary:
	return {"sworn": sworn.map(func(oath: OathData) -> StringName: return oath.id), "out": out, "earned": earned, "proven": proven, "best": best}


func _load(saved: Dictionary) -> void:
	sworn.assign(_all.filter(func(oath: OathData) -> bool: return String(oath.id) in saved.get("sworn", [])))
	out = bool(saved.get("out", false)) and not sworn.is_empty()
	earned = float(saved.get("earned", 0.0)) if out else 0.0
	proven.assign(Array(saved.get("proven", [])).map(func(id: Variant) -> StringName: return StringName(str(id))) if out else [])
	best = {}
	var had: Dictionary = saved.get("best", {})
	for land: String in had:
		best[StringName(land)] = int(had[land])
	broken = -1
	_here = null
	changed.emit()
