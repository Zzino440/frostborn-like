extends Node
## Il tempo che passa (autoload Seasons, docs/progression.md → «Le stagioni, contorno»): una giornata a ogni uscita in zona.
## Ogni tanto nevica per qualche giornata: cambia l'aspetto e un po' quello che si trova. Niente si blocca, niente scade.
## Il gelo non è una stagione: c'è solo nei luoghi freddi di loro (`PlaceData.cold`), o dove lo porta un presagio (`omens`).

signal changed
signal day_passed(day: int)

const GREEN_DAYS := 7           ## giornate senza neve, poi SNOW_DAYS di neve, e da capo
const SNOW_DAYS := 3
const MIN_STAY := 90.0          ## secondi in zona perché conti come giornata
const SNOW := [0.5, 0.6, 0.75, 0.9]   ## neve per PlaceData.Difficulty (base, verdi, arancioni, rosse)
const COLD_FROST := 0.10 / 60.0       ## frazione della vita che si gela in un secondo dove `cold` è 1, senza vestiti caldi

const SNOW_WOLVES := 2          ## lupi in più a zona quando nevica
const SNOW_PLANTS := 0.5        ## fibre, bacche e funghi sotto la neve
const RAIN_MUSHROOMS := 1.5     ## funghi quando piove
## Le prime visite alle terre verdi, finché nessun re è caduto: [quanti nemici, quanto valgono in vita e danni]. Il PG ci arriva
## senza vestiti: si impara con pochi, e giovani, poi crescono con lui; con l'abito da cacciatore li trova come sono
## (docs/gameplay.md → «Primi passi»).
const FIRST_VISITS := {
	&"place_pine_forest": [[0.45, 0.48], [0.7, 0.64], [1.0, 0.74], [1.0, 0.83]],
	&"place_stone_field": [[0.6, 0.57], [0.8, 0.7], [1.0, 0.78], [1.0, 0.86]],
}

## In quanti stanno insieme i nemici di una zona, da–a (`ZoneProps.enemy_pack`, docs/gameplay.md → «Nemici in gruppetti»): nelle
## terre verdi dalla terza visita, quando si sa anche il Giro (`WeaponMoveData.outings`).
const PACKS_FROM := 2           ## visite a una terra verde prima di trovarli in gruppo
const PACKS := {PlaceData.Difficulty.EASY: Vector2i(2, 3), PlaceData.Difficulty.MEDIUM: Vector2i(3, 4), PlaceData.Difficulty.HARD: Vector2i(3, 4)}

## Tempo e ora di una visita (docs/world.md → «Atmosfere»), scelti da giornata e luogo: tornandoci lo stesso giorno sono gli stessi.
## Si ripete in fila nel tempo: più volte la stessa voce = più spesso.
const LIGHT := "res://data/world/light/%s.tres"
const CLEAR_SKIES: Array[StringName] = [&"overcast", &"rain", &"sunset", &"overcast", &"night", &"overcast"]
const SNOWY_SKIES: Array[StringName] = [&"snowfall", &"overcast", &"night", &"snowfall", &"blizzard"]
const COLD_LAND := 0.5          ## da questo freddo (`cold_at`) in su il tempo è sempre da neve

var days := 0                   ## giornate passate in tutto
var snow_shown := 0.0       ## neve che si vede adesso (`show_snow`): i passi la sentono (Footsteps)
var omens := Omens.new()        ## le terre che per qualche giornata sono diverse
var wanderers := Wanderers.new()   ## chi altro gira per le terre


func _ready() -> void:
	SaveGame.register_part(&"seasons", func() -> Dictionary: return {"days": days}, _load)
	ZoneRules.add(_dress_zone)
	omens.name = "Omens"
	add_child(omens)
	wanderers.name = "Wanderers"
	add_child(wanderers)


func is_winter() -> bool:
	return days % (GREEN_DAYS + SNOW_DAYS) >= GREEN_DAYS


## Passa una giornata (main, uscendo da una zona o morendoci).
func pass_day() -> void:
	days += 1
	SaveGame.save_soon()
	day_passed.emit(days)
	changed.emit()


## Quanto è freddo oggi quel luogo (0–1): di suo, o per un presagio.
func cold_at(place: PlaceData) -> float:
	var omen := omens.at(place)
	return maxf(place.cold, omen.cold if omen else 0.0)


## Quanta neve c'è oggi in quel luogo (0–1).
func snow_at(place: PlaceData) -> float:
	return clampf(maxf(SNOW[place.difficulty] if is_winter() else 0.0, cold_at(place) * 0.85), 0.0, 1.0)


## Luce e aria di oggi in quel luogo. Il primo giorno è sempre coperto. Chi ha giurato di partire col buio trova la notte, poi conta
## il cielo di un presagio.
func atmosphere_at(place: PlaceData) -> AtmosphereData:
	var promised := Hearth.oaths.sky(place)
	var omen := omens.at(place)
	if promised == &"" and omen:
		promised = omen.sky
	if promised != &"":
		return load(LIGHT % promised)
	var cold := cold_at(place) >= COLD_LAND
	var skies := SNOWY_SKIES if is_winter() or cold else CLEAR_SKIES
	var at := 0 if days == 0 and not cold else posmod(hash("%s %d" % [place.id, days]), skies.size())   # mescolati: days da solo va a tempo col ciclo delle stagioni
	return load(LIGHT % skies[at])


## Frazione della vita che si gela in un secondo in quel luogo, senza vestiti caldi (0 = non fa freddo).
func frost_at(place: PlaceData) -> float:
	return cold_at(place) * COLD_FROST


## Neve sullo schermo: terreno, alberi e rocce leggono il parametro globale (game/world/ambience/snow.gdshaderinc).
func show_snow(amount: float) -> void:
	snow_shown = amount
	RenderingServer.global_shader_parameter_set(&"snow_amount", amount)


## Prima che una zona si disponga (ZoneRules): pochi nemici e sparsi nelle prime uscite, poi in branchi, e la neve.
func _dress_zone(props: ZoneProps, place: PlaceData) -> void:
	var visits := Saga.tally(&"place", place.id)
	var first: Array = FIRST_VISITS.get(place.id, [])
	if visits < first.size() and Progress.kings.is_empty():
		ZoneRules.scale_enemies(props, first[visits][0])
		ZoneRules.weaken_enemies(props, first[visits][1])
	if visits >= PACKS_FROM or first.is_empty():
		props.enemy_pack = PACKS.get(place.difficulty, Vector2i.ONE)
	if atmosphere_at(place).rainfall > 0.0:
		_scale_plants(props, RAIN_MUSHROOMS, func(path: String) -> bool: return path in ZoneProps.SHADE)
	if not is_winter():
		return
	for wolf: String in ["wolf", "wolf_black"]:
		ZoneRules.change_enemies(props, wolf, SNOW_WOLVES)
	_scale_plants(props, SNOW_PLANTS, func(_path: String) -> bool: return true)


func _scale_plants(props: ZoneProps, by: float, which: Callable) -> void:
	props.extra_pickup_counts = props.extra_pickup_counts.duplicate()
	for i in props.extra_pickup_counts.size():
		if which.call(props.extra_pickups[i].resource_path):
			props.extra_pickup_counts[i] = Vector2i((Vector2(props.extra_pickup_counts[i]) * by).ceil())


func _load(saved: Dictionary) -> void:
	days = maxi(int(saved.get("days", 0)), 0)
	changed.emit()
