class_name Omens
extends Node
## I presagi (docs/progression.md → «I presagi»): ogni tanto, finita una giornata, uno cade su una terra che si conosce, mai su
## quella da cui si esce. Resta finché non ci si va, LASTS giornate al massimo. Figlio dell'autoload Seasons: `Seasons.omens`.
##   var omen := Seasons.omens.at(place)      Seasons.omens.factor(place, &"hunt_time")

signal changed

const DIR := "res://data/omens/"
const FROM_HEARTH := 2                       ## dal gradino dei corvi: prima si impara
const LASTS := 3
const ODDS := 0.6                            ## a ogni giornata, se c'è posto; il primo cade di sicuro
const LANDS_FOR_TWO := 3                     ## da tante terre in su ce ne possono essere due insieme
const WOLVES := "wolf"                       ## inizio del nome della scena dei lupi
const DEAD: Array[String] = ["draugr", "undead", "guard"]

var _all: Array[OmenData] = []
var _active := {}                            ## terra → {id, left (giornate), used (ci si è stati), told (detto sulla mappa)}
var _last: StringName                        ## l'ultimo caduto: non due volte di fila
var _here: StringName


func _ready() -> void:
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_all.append(load(DIR + file))
	_all.sort_custom(func(a: OmenData, b: OmenData) -> bool: return a.order < b.order)
	SaveGame.register_part(&"omens", func() -> Dictionary: return {"active": _active, "last": _last}, _load)
	ZoneRules.add(_dress)
	Seasons.day_passed.connect(_on_day.unbind(1))
	GameEvents.place_entered.connect(_on_place_entered)


func all() -> Array[OmenData]:
	return _all


## Quello di quella terra adesso; null = nessuno.
func at(place: PlaceData) -> OmenData:
	return _find(_active[place.id].id) if place and _active.has(place.id) else null


## Un numero del presagio di quella terra; 1 = come sempre.
func factor(place: PlaceData, what: StringName) -> float:
	var omen := at(place)
	return omen.get(what) if omen else 1.0


## Lo fa cadere su una terra (il giro delle giornate, prove, menu cheat).
func fall(omen: OmenData, place: PlaceData) -> void:
	_active[place.id] = {id = omen.id, left = LASTS, used = false, told = false}
	_last = omen.id
	SaveGame.save_soon()
	changed.emit()


## Vero una volta sola: sulla mappa del mondo la prima volta che si vede.
func tell(place: PlaceData) -> bool:
	if not at(place) or _active[place.id].told:
		return false
	_active[place.id].told = true
	SaveGame.save_soon()
	return true


func can_fall(omen: OmenData, place: PlaceData) -> bool:
	return (omen.lands.is_empty() or place.id in omen.lands) and (omen.in_snow or not Seasons.is_winter())


func _on_day() -> void:
	for land: StringName in _active.keys():
		_active[land].left -= 1
		if _active[land].used or _active[land].left <= 0:
			_active.erase(land)
	if Hearth.level >= FROM_HEARTH:
		var lands := _lands()
		var free := lands.filter(func(place: PlaceData) -> bool: return place.id != _here and not _active.has(place.id))
		var room := (2 if lands.size() >= LANDS_FOR_TWO else 1) - _active.size()
		if room > 0 and not free.is_empty() and (_last == &"" or randf() < ODDS):
			var place: PlaceData = free.pick_random()
			var fits := _all.filter(func(omen: OmenData) -> bool: return omen.id != _last and can_fall(omen, place))
			if not fits.is_empty():
				fall(fits.pick_random(), place)
	changed.emit()


## Le terre su cui può cadere: aperte, imparate, dell'anello più avanti e di quello prima.
func _lands() -> Array[PlaceData]:
	var out: Array[PlaceData] = []
	for place in Catalog.places():
		var learned := Seasons.PACKS_FROM if Seasons.FIRST_VISITS.has(place.id) and Progress.kings.is_empty() else 1
		if place.difficulty != PlaceData.Difficulty.NONE and place.kind != PlaceData.Kind.BARROW and Progress.is_open(place) \
				and Saga.tally(&"place", place.id) >= learned:
			out.append(place)
	var newest: int = out.reduce(func(most: int, place: PlaceData) -> int: return maxi(most, place.difficulty), 0)
	return out.filter(func(place: PlaceData) -> bool: return place.difficulty >= newest - 1)


func _on_place_entered(place: PlaceData) -> void:
	_here = place.id
	var omen := at(place)
	if omen and not _active[place.id].used:
		_active[place.id].used = true
		GameEvents.announced.emit(omen.title, omen.words)


func _dress(props: ZoneProps, place: PlaceData) -> void:
	var omen := at(place)
	if not omen:
		return
	dress(props, omen)
	if omen.cold > 0.0 and not props.get_parent().has_node(^"Cold"):
		var cold := BitingCold.new()
		cold.name = "Cold"
		props.get_parent().add_child(cold)


## Una zona prima che si disponga, col presagio addosso.
static func dress(props: ZoneProps, omen: OmenData) -> void:
	ZoneRules.weaken_enemies(props, omen.enemy_might)
	ZoneRules.scale_enemies(props, omen.wolves, func(who: String) -> bool: return who.begins_with(WOLVES))
	ZoneRules.scale_enemies(props, omen.dead, func(who: String) -> bool: return _is_dead(who))
	ZoneRules.scale_enemies(props, omen.others, func(who: String) -> bool: return not who.begins_with(WOLVES) and not _is_dead(who))
	props.ore_min = roundi(props.ore_min * omen.ores)
	props.ore_max = roundi(props.ore_max * omen.ores)
	props.ore_counts = _times(props.ore_counts, omen.ores)
	props.tree_max = roundi(props.tree_max * omen.trees)
	props.extra_pickup_counts = _times(props.extra_pickup_counts, omen.plants)
	var stones := props.stone_share * props.pickups
	props.pickups += omen.branches
	props.stone_share = stones / maxi(props.pickups, 1)
	props.sacks += Vector2i.ONE * omen.sacks
	if omen.guarded_chest:
		props.guarded_chance = 1.0
	if omen.good_chest:
		props.good_chance = 1.0


## Una lista nuova: quella della scena è di tutte le visite.
static func _times(counts: Array[Vector2i], by: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for count in counts:
		out.append(Vector2i((Vector2(count) * by).round()))
	return out


static func _is_dead(who: String) -> bool:
	return DEAD.any(func(start: String) -> bool: return who.begins_with(start))


func _find(id: StringName) -> OmenData:
	for omen in _all:
		if omen.id == id:
			return omen
	return null


func _load(saved: Dictionary) -> void:
	_active = {}
	_last = StringName(str(saved.get("last", "")))
	var active: Variant = saved.get("active")
	for land: String in active if active is Dictionary else {}:
		var kept: Variant = active[land]
		if kept is Dictionary and _find(StringName(str(kept.get("id", "")))) and Catalog.place(StringName(land)):
			_active[StringName(land)] = {id = StringName(kept.id), left = int(kept.get("left", 1)), used = bool(kept.get("used", false)), told = bool(kept.get("told", false))}
	changed.emit()
