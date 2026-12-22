extends Node
## L'anno che gira verso l'inverno (autoload Seasons, docs/winter.md): giornate, fasi, neve e gelo di ogni luogo, focolare,
## fuochi di vetta. Il tempo passa solo quando si esce da una zona (`pass_day`): niente orologio, niente attesa.
## Chi mostra o cambia qualcosa con le stagioni legge qui e ascolta i segnali; nessuno tiene un calendario suo.

enum Phase { SUN, HAIL, NEED, ICE }   ## stagione buona, prima brina, preparativi, inverno

signal changed                          ## qualcosa è cambiato (giornata, fase, anno, focolare): chi mostra si rinfresca
signal day_passed(summary: Dictionary)  ## vedi `pass_day`
signal phase_changed(phase: Phase)
signal fire_lit(fires: int)             ## un fuoco di vetta acceso: l'anno finisce, comincia il disgelo
signal hearth_changed                   ## legna, livello o fiamma del focolare
signal thawed                           ## il primo focolare acceso della partita: finisce il prologo

## Giornate di ogni fase per anno; dal quinto in poi vale l'ultima riga (anni lunghi).
const YEARS := [[3, 1, 2, 3], [4, 1, 2, 4], [5, 1, 2, 5], [5, 1, 2, 7], [4, 1, 2, 4]]
const LAST_FIRE := 4                    ## col quarto fuoco finisce la storia
const PHASE_NAMES := ["Stagione buona", "Prima brina", "Preparativi", "Inverno"]
## Neve (0–1) e gelo (frazione della vita al minuto) per fase; righe: base, zone verdi, arancioni, rosse (PlaceData.Difficulty).
const SNOW := [[0.0, 0.0, 0.0, 0.1], [0.0, 0.2, 0.35, 0.5], [0.12, 0.0, 0.3, 0.55], [0.5, 0.6, 0.75, 0.9]]
const FROST := [[0.0, 0.0, 0.0, 0.0], [0.0, 0.04, 0.05, 0.06], [0.0, 0.0, 0.0, 0.06], [0.0, 0.08, 0.10, 0.12]]
const MIN_STAY := 90.0                  ## secondi in zona perché conti come giornata

const HEARTH_LEVELS := 5
const WOOD_A_DAY := 10                  ## legna bruciata a giornata, solo d'inverno
const WOOD_MAX := 60
const PROLOGUE_SNOW := 0.85             ## ultimo giorno dell'inverno prima

var begun := false                      ## prologo finito: il focolare è stato acceso la prima volta
var year := 1
var day := 1                            ## giornata dell'anno, da 1; all'ultima d'inverno resta lì finché non si accende il fuoco
var days := 0                           ## giornate passate in tutto
var fires := 0                          ## fuochi di vetta accesi (= inverni superati)
var attempts := 0                       ## prove fallite quest'anno: ognuna toglie il 10% di vita al signore
var thaw_day := false                   ## prima giornata dopo la prova: raccolta doppia
var called := false                     ## l'inverno è stato chiamato in anticipo quest'anno
var hearth_level := 0                   ## 0 = spento, mai costruito
var hearth_wood := 0


const WINTER_WOLVES := 2                ## lupi in più a zona, d'inverno
const WINTER_PLANTS := 1.0 / 3.0        ## fibre, bacche e funghi sotto la neve
const WINTER_CHEST := 0.5               ## rovine col baule
const FIRST_VISITS := [0.45, 0.7]       ## nemici delle prime visite alla prima zona: si impara con pochi


func _ready() -> void:
	SaveGame.register_part(&"seasons", _save, _load)
	ZoneRules.add(_dress_zone)


## La stagione dentro una zona, prima che si disponga (ZoneRules). Le prime uscite nella zona d'inizio hanno pochi nemici.
func _dress_zone(props: ZoneProps, place: PlaceData) -> void:
	var visits := Saga.tally(&"place", place.id)
	if place.id == &"place_pine_forest" and fires == 0 and visits < FIRST_VISITS.size():
		ZoneRules.scale_enemies(props, FIRST_VISITS[visits])
	if not is_winter():
		return
	ZoneRules.change_enemies(props, "wolf", WINTER_WOLVES)
	props.chest_chance = maxf(props.chest_chance, WINTER_CHEST)
	props.extra_pickup_counts = props.extra_pickup_counts.duplicate()
	for i in props.extra_pickup_counts.size():
		props.extra_pickup_counts[i] = Vector2i((Vector2(props.extra_pickup_counts[i]) * WINTER_PLANTS).ceil())


# --- calendario -----------------------------------------------------------

func lengths(of_year := year) -> Array:
	return YEARS[mini(of_year, YEARS.size()) - 1]


func year_length() -> int:
	return lengths().reduce(func(a: int, b: int) -> int: return a + b, 0)


## Fase della giornata d'oggi (o di un'altra dello stesso anno).
func phase(at_day := day) -> Phase:
	var left := at_day
	for i in 4:
		left -= lengths()[i]
		if left <= 0:
			return i as Phase
	return Phase.ICE


func phase_name() -> String:
	return PHASE_NAMES[phase()]


## Giornata dentro la fase, da 1.
func phase_day() -> int:
	var left := day
	for i in phase():
		left -= lengths()[i]
	return mini(left, lengths()[phase()])


func is_winter() -> bool:
	return begun and phase() == Phase.ICE


## Giornate che mancano alla prima d'inverno (0 = è inverno).
func days_to_winter() -> int:
	return maxi(year_length() - lengths()[Phase.ICE] + 1 - day, 0)


## Il colle dell'anno è aperto: ultima giornata d'inverno raggiunta e fuoco non ancora acceso.
func trial_open() -> bool:
	return is_winter() and day >= year_length()


## Passa una giornata (main, uscendo da una zona o morendoci). Dà cosa è cambiato:
## {day, phase, phase_changed, trial_opened, wood_burnt, hearth_out}.
func pass_day() -> Dictionary:
	var before := phase()
	var trial_before := trial_open()
	days += 1
	thaw_day = false
	day = mini(day + 1, year_length())
	var burnt := 0
	if is_winter() and hearth_wood > 0:
		burnt = mini(WOOD_A_DAY, hearth_wood)
		hearth_wood -= burnt
	var summary := {"day": day, "phase": phase(), "phase_changed": phase() != before, "wood_burnt": burnt,
			"trial_opened": trial_open() and not trial_before, "hearth_out": burnt > 0 and hearth_wood == 0}
	SaveGame.save_soon()
	day_passed.emit(summary)
	if summary.phase_changed:
		phase_changed.emit(phase())
	if burnt > 0:
		hearth_changed.emit()
	changed.emit()
	return summary


## Dal focolare, coi preparativi completi: si salta alla prima giornata d'inverno.
func call_winter() -> void:
	if days_to_winter() == 0:
		return
	day = year_length() - lengths()[Phase.ICE] + 1
	called = true
	SaveGame.save_soon()
	phase_changed.emit(phase())
	changed.emit()


## Prova vinta: il fuoco resta acceso, comincia l'anno nuovo col disgelo.
func light_fire() -> void:
	fires += 1
	year += 1
	day = 1
	attempts = 0
	called = false
	thaw_day = true
	SaveGame.save_soon()
	fire_lit.emit(fires)
	phase_changed.emit(phase())
	changed.emit()


func trial_failed() -> void:
	attempts += 1
	SaveGame.save_soon()


# --- luoghi ---------------------------------------------------------------

## Quanta neve c'è in quel luogo oggi (0–1). `PlaceData.cold` ne aggiunge dove fa sempre freddo.
func snow_at(place: PlaceData) -> float:
	if not begun:
		return PROLOGUE_SNOW
	return clampf(maxf(SNOW[phase()][place.difficulty], place.cold * 0.6), 0.0, 1.0)


## Frazione della vita che si gela in un secondo in quel luogo, senza vestiti caldi (0 = non fa freddo).
func frost_at(place: PlaceData) -> float:
	if not begun or place.difficulty == PlaceData.Difficulty.NONE:
		return 0.0
	return maxf(FROST[phase()][place.difficulty], place.cold * 0.06) / 60.0


## Neve sullo schermo: terreno, alberi e rocce leggono il parametro globale (game/world/ambience/snow.gdshaderinc).
func show_snow(amount: float) -> void:
	RenderingServer.global_shader_parameter_set(&"snow_amount", amount)


## Il luogo si può raggiungere: la mappa esiste e il suo anello è aperto (`PlaceData.fires_needed`).
func is_open(place: PlaceData) -> bool:
	return place.is_open() and fires >= place.fires_needed


# --- focolare -------------------------------------------------------------

## Fiamma accesa: d'inverno serve legna, nelle altre stagioni basta averlo costruito.
func hearth_lit() -> bool:
	return hearth_level > 0 and (not is_winter() or hearth_wood > 0)


## Aggiunge legna; dà quanta ne è entrata.
func add_wood(quantity: int) -> int:
	var added := clampi(quantity, 0, WOOD_MAX - hearth_wood)
	if added > 0:
		hearth_wood += added
		SaveGame.save_soon()
		hearth_changed.emit()
		changed.emit()
	return added


## Accende (livello 1, fine del prologo) o alza di livello il focolare. Il costo lo toglie chi chiama.
func raise_hearth() -> void:
	hearth_level = mini(hearth_level + 1, HEARTH_LEVELS)
	var first := not begun
	begun = true
	SaveGame.save_soon()
	hearth_changed.emit()
	changed.emit()
	if first:
		thawed.emit()


## Bauli che la base può tenere: 4 di partenza, uno in più a ogni livello del focolare dopo il primo.
func max_chests() -> int:
	return 4 + maxi(hearth_level - 1, 0)


## Raggio caldo attorno al focolare acceso (m).
func hearth_radius() -> float:
	return 3.5 + 1.5 * hearth_level if hearth_lit() else 0.0


## Secondi senza gelo uscendo di casa col focolare acceso.
func warm_time() -> float:
	return 60.0 + 30.0 * hearth_level if hearth_lit() else 0.0


# --- salvataggio ----------------------------------------------------------

func _save() -> Dictionary:
	return {"begun": begun, "year": year, "day": day, "days": days, "fires": fires, "attempts": attempts,
			"thaw_day": thaw_day, "called": called, "hearth_level": hearth_level, "hearth_wood": hearth_wood}


## {} = partita nuova, o salvataggio di prima delle stagioni: in quel caso chi ha già giocato salta il prologo
## (la base è costruita e ha i suoi attrezzi): anno 1, giornata 1, focolare già acceso.
func _load(saved: Dictionary) -> void:
	var veteran := saved.is_empty() and SaveGame.has_progress()
	begun = bool(saved.get("begun", veteran))
	year = maxi(int(saved.get("year", 1)), 1)
	day = clampi(int(saved.get("day", 1)), 1, year_length())
	days = maxi(int(saved.get("days", 0)), 0)
	fires = maxi(int(saved.get("fires", 0)), 0)
	attempts = maxi(int(saved.get("attempts", 0)), 0)
	thaw_day = bool(saved.get("thaw_day", false))
	called = bool(saved.get("called", false))
	hearth_level = clampi(int(saved.get("hearth_level", 1 if veteran else 0)), 0, HEARTH_LEVELS)
	hearth_wood = clampi(int(saved.get("hearth_wood", 0)), 0, WOOD_MAX)
	changed.emit()
