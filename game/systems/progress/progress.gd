extends Node
## La crescita del personaggio (autoload Progress, docs/progression.md): Fama e livello, rune incise, galdr imparati, re
## abbattuti coi loro doni, sigilli dei tumuli, prime volte. Ascolta i fatti di gioco (GameEvents) e dà la Fama; le
## statistiche arrivano al PG da PlayerStats, che chiede a `stat`. Il livello non chiude niente: le terre le aprono i re
## (`is_open`), le stazioni il focolare (Hearth), le ricette i materiali trovati.
##   Progress.add(50, "Obiettivo")   Progress.has(&"rune_tiwaz")   if Progress.first("stone:asta_1"): …

signal changed                                    ## livello, rune, galdr o doni cambiati: chi mostra si rinfresca
signal fame_gained(amount: int, reason: String)   ## `reason` vuota = roba di ogni momento (un colpo, un ramo)
signal level_up(level: int)
signal rune_carved(rune: RuneData)
signal step_opened(step: WayStepData, way: WayData)   ## le rune incise bastano per un passo della via di quella famiglia
signal galdr_learned(song: GaldrData)
signal king_beaten(id: StringName)               ## prima volta che un re cade: si apre l'anello dopo
signal gift_earned(king: StringName)             ## una forza di quel re da scegliere: alla prima caduta e poi coi bracieri
signal seals_changed

const RuneEffects := preload("res://game/systems/progress/rune_effects.gd")
const RUNE_DIR := "res://data/runes/"
const GALDR_DIR := "res://data/galdr/"
const GIFT_DIR := "res://data/gifts/"
const WAY_DIR := "res://data/ways/"
const GROWING := 25                     ## fino a questo livello si cresce (costo × n e vita in più); dopo solo rune
const LEVEL_COST := 100                 ## fino al livello 4: i primi si fanno in un'uscita sola
const STEEP_COST := 250                 ## dal 4 in poi
const LATE_COST := 6250
const LEVEL_HEALTH := 3.0               ## vita in più a ogni livello
const FIRST_RUNE := 3                   ## prima runa a questo livello, poi una ogni due
## I re dei tumuli, nell'ordine in cui si affrontano (docs/progression.md → «I re»): id dell'EnemyData.
const KINGS: Array[StringName] = [&"enemy_king_hunter", &"enemy_king_smith", &"enemy_king_frost", &"enemy_king_nameless"]
const WORDS := 3                        ## parole di un urlo: la prima dalla pietra, una in più per ognuno dei primi due re
const GIFT_TRIALS: Array[int] = [0, 2, 3]   ## bracieri accesi con cui deve cadere un re per la sua prima, seconda e terza forza
const SEALS_FIRST := 3                  ## sigilli per aprire un tumulo la prima volta
const SEALS_AGAIN := 1                  ## e ogni volta dopo
## Le terre da cui una porta vuole almeno un sigillo la prima volta: tumulo → terre, ognuna con come si dice.
const SEALS_FROM := {&"place_barrow_frost": {&"place_dead_forest": "dalla Foresta morta", &"place_iron_peaks": "dai Picchi di ferro"}}
const LEVEL_ICONS := 5                  ## caselle nell'annuncio del livello
const RUNE_ICON := preload("res://assets/third_party/game_icons/rune_stone.svg")
const NAME_MAX := 18                    ## lettere del nome scelto (deve stare nella schermata Eroe e nel salvataggio)

## Fama per i fatti che non hanno un dato loro (colpi: ItemData.fame; nemici: EnemyData.fame; obiettivi: ObjectiveData).
const FAME := {chest = 15, day = 30, place = 100, built = 15, stone = 80}
const FAME_MADE := [30, 60, 120, 200]   ## prima volta che si crea un oggetto, per rarità (ItemData.Rarity)

## Come ti chiamano, dal livello indicato in su. Il nome vero (`chosen_name`) arriva solo alla fine della saga.
const EPITHETS := {1: "Senza nome", 3: "Mano nuda", 5: "Spaccalegna", 8: "Cacciatore di lupi", 11: "Lama di ferro",
	14: "Terrore dei tumuli", 17: "Spezza-anelli", 20: "Guardiano", 23: "Flagello dei re"}

var level := 1
var fame := 0                           ## punti dentro il livello
var carved: Array[StringName] = []      ## rune incise, nell'ordine scelto
var songs: Array[StringName] = []       ## galdr (gli urli) imparati
var slots: Array[StringName] = [&""]    ## quello sul pulsante: uno solo, in una lista perché i salvataggi vecchi ne avevano due
var gifts: Array[StringName] = []       ## doni presi ai re
var kings: Array[StringName] = []       ## re dei tumuli abbattuti, nell'ordine
var trials := {}                        ## re → il massimo di bracieri accesi con cui è caduto
var chosen_name: String:                ## il nome che il giocatore si dà a saga finita ("" = non ancora); si salva da sé
	get:
		return _name
	set(value):
		_name = _trimmed(value)
		SaveGame.save_soon()
		changed.emit()
var seals := {}                         ## anello (PlaceData.Difficulty) → sigilli che si hanno; non stanno nello zaino, non si perdono
var firsts := {}                        ## prime volte già premiate: chiave → true
var won_runes := 0                      ## rune guadagnate fuori da livelli e re (imprese: `win_rune`)

var _runes: Array[RuneData] = []        ## tutte, per famiglia e ordine
var _songs: Array[GaldrData] = []
var _gifts: Array[GiftData] = []
var _ways: Array[WayData] = []          ## una per famiglia, nell'ordine delle famiglie
var _steps := {}                        ## passi aperti: id → true
var _name := ""
var _sums := {}                         ## StatModifier.Stat → somma di livello, rune e doni
var _effects := RuneEffects.new()       ## quello che rune e doni fanno oltre alle statistiche


func _ready() -> void:
	_runes.assign(_load_dir(RUNE_DIR))
	_runes.sort_custom(func(a: RuneData, b: RuneData) -> bool: return a.aett * 10 + a.order < b.aett * 10 + b.order)
	_songs.assign(_load_dir(GALDR_DIR))
	_gifts.assign(_load_dir(GIFT_DIR))
	_ways.assign(_load_dir(WAY_DIR))
	_ways.sort_custom(func(a: WayData, b: WayData) -> bool: return a.aett < b.aett)
	SaveGame.register_part(&"progress", _save, _load)
	GameEvents.gathered.connect(func(item: ItemData, _quantity: int) -> void: add(item.fame))
	GameEvents.crafted.connect(_on_made)
	GameEvents.produced.connect(_on_made)
	GameEvents.built.connect(_on_built)
	GameEvents.upgraded.connect(_on_built)
	GameEvents.enemy_killed.connect(func(data: Resource, _enemy: Node3D) -> void: add(data.fame))
	GameEvents.chest_opened.connect(func(_body: Node3D) -> void: add(FAME.chest))
	GameEvents.place_entered.connect(_on_place_entered)
	Seasons.day_passed.connect(func(_day: int) -> void: add(FAME.day))
	add_child(_effects)
	SealBearer.register()              # da qui ogni zona ha chi porta il sigillo
	CryptLog.register()                # e dalla seconda visita, ogni tanto, una scala che scende


# --- Fama e livello -------------------------------------------------------

## Punti per passare dal livello `from` al successivo (docs/progression.md → «Fama: i livelli»).
func cost(from := level) -> int:
	return LATE_COST if from >= GROWING else from * (LEVEL_COST if from < 4 else STEEP_COST)


## La Fama che si prende davvero: `amount` con quella in più di `_fame_bonus` (chi la scrive a schermo usi questa).
func worth(amount: int) -> int:
	return roundi(amount * (1.0 + _fame_bonus()))


## Dà Fama; può far salire più livelli insieme. `exact` = già contata coi bonus (i giuramenti).
func add(amount: int, reason := "", exact := false) -> void:
	if amount <= 0:
		return
	if not exact:
		amount = worth(amount)
	fame += amount
	fame_gained.emit(amount, reason)
	var before := level
	while fame >= cost():
		fame -= cost()
		level += 1
	if level != before:
		_recount()
		for reached in range(before + 1, level + 1):
			level_up.emit(reached)
		var called := " · " + epithet() if epithet() != epithet(before) else ""   # solo quando cambia
		GameEvents.announced_with.emit("Livello %d%s" % [level, called], _level_text(before), _level_icons(before))
		GameEvents.happened.emit(&"level", &"")
		changed.emit()
	SaveGame.save_soon()


## Come ti chiamano a quel livello; col nome scelto a saga finita, quello.
func epithet(at := level) -> String:
	if chosen_name != "":
		return chosen_name
	var title := ""
	for from: int in EPITHETS:
		if at >= from:
			title = EPITHETS[from]
	return title


## Fama in più: livello, rune e doni, e gli effetti a tempo del PG (il riposo al focolare, un piatto).
func _fame_bonus() -> float:
	var player := get_tree().get_first_node_in_group(&"player")
	return player.stats.value(StatModifier.Stat.FAME) if player else stat(StatModifier.Stat.FAME)


func _level_text(before: int) -> String:
	var lines: Array[String] = []
	if before < GROWING:
		lines.append("+%d di vita" % roundi(LEVEL_HEALTH * (mini(level, GROWING) - before)))
	if rune_points() > 0:
		lines.append("una runa da incidere" if rune_points() == 1 else "%d rune da incidere" % rune_points())
	var names := _opened(before).map(func(item: ItemData) -> String: return item.display_name)
	var more := names.size() - 2
	if more > 0:
		lines.append("%s e %s" % [", ".join(names.slice(0, 2)), "un'altra ricetta" if more == 1 else "altre %d ricette" % more])
	elif names:
		lines.append("si può creare: " + " e ".join(names))
	return " · ".join(lines)


## Quello che i livelli appena saliti fanno creare, una volta l'uno (due ricette possono dare lo stesso lingotto).
func _opened(before: int) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for reached in range(before + 1, level + 1):
		for recipe in RecipeBook.opened_at(reached):
			if not recipe.result in out:
				out.append(recipe.result)
	return out


## Le caselle dell'annuncio: le ricette aperte e, se c'è da incidere, la runa in fondo (al massimo LEVEL_ICONS in tutto).
func _level_icons(before: int) -> Array:
	var icons: Array = _opened(before)
	if rune_points() > 0:
		return icons.slice(0, LEVEL_ICONS - 1) + [RUNE_ICON]
	return icons.slice(0, LEVEL_ICONS)


## Vero solo la prima volta che si chiede quella chiave («place:…», «made:…», «stone:…»).
func first(key: String) -> bool:
	if firsts.has(key):
		return false
	firsts[key] = true
	SaveGame.save_soon()
	return true


func _on_made(item: ItemData, _quantity: int) -> void:
	if first("made:" + item.id):
		add(FAME_MADE[item.rarity], "Prima volta: " + item.display_name)


func _on_built(piece: Resource) -> void:
	if first("built:" + piece.id):
		add(FAME.built, "Prima volta: " + piece.display_name)


func _on_place_entered(place: PlaceData) -> void:
	if place.difficulty != PlaceData.Difficulty.NONE and first("place:" + place.id):
		add(FAME.place, "Luogo nuovo: " + place.title)


# --- rune -----------------------------------------------------------------

func runes() -> Array[RuneData]:
	return _runes


## Rune guadagnate in tutto: una ogni due livelli dal terzo, una a livello dopo il 25, una a re abbattuto, più quelle delle
## imprese.
func runes_earned() -> int:
	return mini(_runes_by(level) + kings.size() + won_runes, _runes.size())


## Una runa da incidere in più, per sempre (l'ultimo gradino di certe imprese).
func win_rune() -> void:
	won_runes += 1
	SaveGame.save_soon()
	changed.emit()


func _runes_by(at: int) -> int:
	return maxi(mini(at, GROWING) - FIRST_RUNE + 2, 0) / 2 + maxi(at - GROWING, 0)   # il +2 prima di dividere: -1 / 2 fa 0, e ne darebbe una al 2


## Il livello che dà la prossima runa.
func next_rune_level() -> int:
	var at := level + 1
	while _runes_by(at) == _runes_by(level):
		at += 1
	return at


## Rune guadagnate e non ancora incise.
func rune_points() -> int:
	return maxi(runes_earned() - carved.size(), 0)


func has(id: StringName) -> bool:
	return id in carved


## Le rune fra cui si sceglie adesso: la prossima di ogni famiglia.
func choices() -> Array[RuneData]:
	var out: Array[RuneData] = []
	for aett in RuneData.Aett.values():
		for rune in _runes:
			if rune.aett == aett and not has(rune.id):
				out.append(rune)
				break
	return out


func carve(rune: RuneData) -> bool:
	if rune_points() == 0 or not rune in choices():
		return false
	carved.append(rune.id)
	_recount()
	SaveGame.save_soon()
	rune_carved.emit(rune)
	GameEvents.happened.emit(&"rune", rune.id)
	changed.emit()
	var walked := way_of(rune.aett)
	for step in walked.steps:
		if step.runes == carved_in(rune.aett):
			step_opened.emit(step, walked)
			if first("way:" + step.id):          # rincidendo le rune il passo si riapre, ma l'annuncio è uno
				GameEvents.announced.emit("%s · %s" % [walked.title, step.title], step.text)
				GameEvents.happened.emit(&"way", step.id)
	return true


## Al focolare: tutte le rune tornano da scegliere, gratis.
func forget_runes() -> void:
	carved.clear()
	_recount()
	SaveGame.save_soon()
	changed.emit()


# --- vie ------------------------------------------------------------------

func ways() -> Array[WayData]:
	return _ways


func way_of(aett: RuneData.Aett) -> WayData:
	return _ways[aett]


## Rune incise di quella famiglia.
func carved_in(aett: RuneData.Aett) -> int:
	var count := 0
	for rune in _runes:
		if rune.aett == aett and has(rune.id):
			count += 1
	return count


## Il passo di una via è aperto: ne vale l'effetto (`data/ways/`).
func has_step(id: StringName) -> bool:
	return _steps.has(id)


## La via che si sta percorrendo: quella con più passi aperti, a parità quella con più rune, poi quella dell'ultima incisa
## (null = nessun passo ancora).
func way() -> WayData:
	var best: WayData
	var most := 0
	for candidate in _ways:
		var count := carved_in(candidate.aett)
		var open := candidate.steps.filter(func(step: WayStepData) -> bool: return step.runes <= count).size()
		var last := 1 if not carved.is_empty() and _rune(carved[-1]).aett == candidate.aett else 0
		if open > 0 and open * 100 + count * 2 + last > most:
			best = candidate
			most = open * 100 + count * 2 + last
	return best


func _rune(id: StringName) -> RuneData:
	for rune in _runes:
		if rune.id == id:
			return rune
	return null


# --- galdr ----------------------------------------------------------------

func all_songs() -> Array[GaldrData]:
	return _songs


func song(id: StringName) -> GaldrData:
	for data in _songs:
		if data.id == id:
			return data
	return null


func knows(id: StringName) -> bool:
	return id in songs


## Quante parole di ogni urlo si sanno dire: una dalla pietra, una in più per ognuno dei primi due re abbattuti.
func words_known() -> int:
	return mini(1 + kings.size(), WORDS)


## Impara il galdr; se il pulsante è vuoto ci va da solo.
func learn(id: StringName) -> void:
	var data := song(id)
	if not data or knows(id):
		return
	songs.append(id)
	if slots[0] == &"":
		slots[0] = id
	SaveGame.save_soon()
	galdr_learned.emit(data)
	GameEvents.happened.emit(&"galdr", id)
	changed.emit()


## Mette un galdr conosciuto sul pulsante (&"" = lo svuota).
func set_song(id: StringName) -> void:
	if id != &"" and not knows(id):
		return
	slots[0] = id
	SaveGame.save_soon()
	changed.emit()


# --- re, sigilli e terre --------------------------------------------------

func has_beaten(king: StringName) -> bool:
	return king in kings


## Un re è caduto. La prima volta apre l'anello dopo e dà una runa; il dono lo sceglie il giocatore (GiftPanel). I primi due
## ridanno anche una parola agli urli. Le volte dopo, coi bracieri accesi (`GIFT_TRIALS`), cede le altre forze.
func beat_king(king: StringName, braziers := 0) -> void:
	GameEvents.happened.emit(&"king", king)
	var had := gifts_earned(king)
	var first_time := not has_beaten(king)
	if first_time:
		kings.append(king)
	trials[king] = maxi(trials.get(king, 0), braziers)
	SaveGame.save_soon()
	if first_time:
		king_beaten.emit(king)
	if gifts_earned(king) > had:
		gift_earned.emit(king)
	changed.emit()
	if not first_time:
		return
	if not songs.is_empty() and kings.size() < WORDS:
		GameEvents.announced.emit("Una parola torna alla tua voce", "Tieni premuto l'urlo per dirne %s" % ["due", "tre"][kings.size() - 1])


## Il luogo si può raggiungere: la sua mappa esiste e i re che chiede sono caduti.
func is_open(place: PlaceData) -> bool:
	return place.is_open() and kings.size() >= place.kings_needed


## Cosa manca per andarci, in una riga col nome del re che viene adesso («Si apre quando cade Vemund il Cacciatore»).
func why_closed(place: PlaceData) -> String:
	if not place.is_open():
		return "Nessuno sa ancora come arrivarci"
	var missing := place.kings_needed - kings.size()
	var next := KINGS.filter(func(id: StringName) -> bool: return not has_beaten(id))
	var who: String = Saga.king_name(next[0]) if not next.is_empty() else "un re dei tumuli"
	return "Si apre quando cade %s" % who if missing == 1 else "Prima devono cadere %d re: il primo è %s" % [missing, who]


func seals_of(ring: PlaceData.Difficulty) -> int:
	return int(seals.get(ring, 0))


## `land` = la terra da cui viene (`SEALS_FROM`): si ricorda fra le prime volte.
func add_seal(ring: PlaceData.Difficulty, land := &"") -> void:
	seals[ring] = seals_of(ring) + 1
	if land != &"":
		first("seal:" + land)
	SaveGame.save_soon()
	GameEvents.happened.emit(&"seal", StringName(str(ring)))   # la saga li conta per anello
	seals_changed.emit()


## Sigilli che la porta del tumulo chiede adesso (0 = non è un tumulo).
func seals_needed(place: PlaceData) -> int:
	if place.kind != PlaceData.Kind.BARROW:
		return 0
	return SEALS_AGAIN if firsts.has("open:" + place.id) else SEALS_FIRST


## Le terre da cui quella porta aspetta ancora un sigillo: id → come si dice.
func lands_missing(place: PlaceData) -> Dictionary:
	var out := {}
	if place.id in SEALS_FROM and not firsts.has("open:" + place.id):
		for land: StringName in SEALS_FROM[place.id]:
			if not firsts.has("seal:" + land):
				out[land] = SEALS_FROM[place.id][land]
	return out


## Quanti dei sigilli che si hanno contano per quella porta: un posto resta vuoto per ogni terra che manca.
func seals_counted(place: PlaceData) -> int:
	return mini(seals_of(place.difficulty), seals_needed(place) - lands_missing(place).size())


## Un sigillo di quella terra farebbe salire il conto di quella porta.
func wants_seal(place: PlaceData, land: PlaceData) -> bool:
	var missing := lands_missing(place)
	return missing.has(land.id) or seals_of(place.difficulty) < seals_needed(place) - missing.size()


## Il gradino del focolare che la porta chiede e la casa non ha ancora (0 = va bene così). Solo la prima volta.
func hearth_missing(place: PlaceData) -> int:
	return 0 if Hearth.level >= place.hearth_needed or firsts.has("open:" + place.id) else place.hearth_needed


func can_open(place: PlaceData) -> bool:
	return seals_counted(place) >= seals_needed(place) and hearth_missing(place) == 0


## Spende i sigilli e apre la porta; falso = manca ancora qualcosa.
func open_barrow(place: PlaceData) -> bool:
	if not can_open(place):
		return false
	seals[place.difficulty] = seals_of(place.difficulty) - seals_needed(place)
	first("open:" + place.id)
	SaveGame.save_soon()
	seals_changed.emit()
	return true


# --- doni -----------------------------------------------------------------

func all_gifts() -> Array[GiftData]:
	return _gifts


func gifts_of(king: StringName) -> Array[GiftData]:
	return _gifts.filter(func(gift: GiftData) -> bool: return gift.king == king)


func has_gift(id: StringName) -> bool:
	return id in gifts


## Quelle prese a quel re.
func gifts_from(king: StringName) -> Array[GiftData]:
	return gifts_of(king).filter(func(gift: GiftData) -> bool: return has_gift(gift.id))


## Quante forze ha ceduto finora: la prima cadendo, le altre coi bracieri accesi.
func gifts_earned(king: StringName) -> int:
	if not has_beaten(king):
		return 0
	var lit: int = trials.get(king, 0)
	return mini(GIFT_TRIALS.filter(func(needed: int) -> bool: return needed <= lit).size(), gifts_of(king).size())


## Bracieri con cui deve cadere per cederne un'altra (0 = le ha già cedute tutte, o non ne ha).
func trials_for_next(king: StringName) -> int:
	var earned := gifts_earned(king)
	return GIFT_TRIALS[earned] if earned < gifts_of(king).size() else 0


## Il primo re abbattuto che ha una forza ancora da prendere (&"" = nessuno).
func king_waiting() -> StringName:
	for king in kings:
		if gifts_from(king).size() < gifts_earned(king):
			return king
	return &""


## Una forza per volta, fra quelle che il re ha ceduto: resta per sempre.
func take_gift(gift: GiftData) -> void:
	if has_gift(gift.id) or gifts_from(gift.king).size() >= gifts_earned(gift.king):
		return
	gifts.append(gift.id)
	_recount()
	SaveGame.save_soon()
	GameEvents.happened.emit(&"gift", gift.id)
	changed.emit()


# --- statistiche ----------------------------------------------------------

## Fonte di PlayerStats: quanto danno insieme livello, rune e doni, più quello che vale solo in questo momento.
func stat(of_stat: StatModifier.Stat) -> float:
	return _sums.get(of_stat, 0.0) + _effects.boon(of_stat)


func _recount() -> void:
	_sums = {StatModifier.Stat.MAX_HEALTH: LEVEL_HEALTH * (mini(level, GROWING) - 1)}
	var sources: Array[StatModifier] = []
	for rune in _runes:
		if has(rune.id):
			sources.append_array(rune.modifiers)
	_steps = {}
	for walked in _ways:
		for step in walked.steps:
			if step.runes <= carved_in(walked.aett):
				_steps[step.id] = true
				sources.append_array(step.modifiers)
	for gift in _gifts:
		if gift.id in gifts:
			sources.append_array(gift.modifiers)
	for modifier in sources:
		_sums[modifier.stat] = _sums.get(modifier.stat, 0.0) + modifier.value


# --- dati e salvataggio ---------------------------------------------------

func _load_dir(dir: String) -> Array:
	var out := []
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with(".tres"):
			out.append(load(dir + file))
	return out


func _save() -> Dictionary:
	return {"level": level, "fame": fame, "carved": carved, "songs": songs, "slots": slots, "gifts": gifts,
			"kings": kings, "trials": trials, "seals": seals, "firsts": firsts.keys(), "name": chosen_name, "won_runes": won_runes}


## Chi giocava prima dei livelli riparte da quello della cosa più avanti che si era fatto da sé (stazioni, attrezzi): le ricette
## che usava non gli si chiudono. Le armi non contano: allora stavano nello zaino iniziale.
func _veteran_level() -> int:
	var most := 1
	for recipe in RecipeBook.all():
		var made := SaveGame.has_built(recipe.result.id) if recipe.result.is_furniture() \
				else recipe.result.kind == ItemData.Kind.TOOL and SaveGame.had(recipe.result)
		if made:
			most = maxi(most, recipe.level)
	return most


## {} = si riparte da zero. Una runa, un galdr o un dono che il gioco non conosce più si salta: la runa torna da scegliere.
func _load(saved: Dictionary) -> void:
	level = maxi(int(saved.get("level", 1)), 1)
	if saved.is_empty() and SaveGame.has_progress():
		level = _veteran_level()
	fame = maxi(int(saved.get("fame", 0)), 0)
	carved = _known(saved.get("carved"), _runes)
	songs = _known(saved.get("songs"), _songs)
	gifts = _known(saved.get("gifts"), _gifts)
	kings.clear()
	var saved_kings: Variant = saved.get("kings")
	if saved_kings is Array:
		for id in saved_kings:
			kings.append(StringName(str(id)))
	trials = {}
	var saved_trials: Variant = saved.get("trials")
	if saved_trials is Dictionary:
		for king in saved_trials:
			trials[StringName(str(king))] = int(saved_trials[king])
	seals = {}
	var saved_seals: Variant = saved.get("seals")
	if saved_seals is Dictionary:
		for ring in saved_seals:
			seals[int(str(ring))] = maxi(int(saved_seals[ring]), 0)
	slots = [&""]
	var saved_slots: Variant = saved.get("slots")
	if saved_slots is Array:                   # prima le caselle erano due: sul pulsante resta la prima piena
		for id in saved_slots:
			if slots[0] == &"" and StringName(str(id)) in songs:
				slots[0] = StringName(str(id))
	firsts = {}
	var saved_firsts: Variant = saved.get("firsts")
	if saved_firsts is Array:
		for key in saved_firsts:
			firsts[str(key)] = true
	for id: StringName in SEALS_FROM:          # un salvataggio di prima non sa da dove vengono i suoi sigilli: se bastavano, bastano
		var barrow := Catalog.place(id)
		if seals_of(barrow.difficulty) >= SEALS_FIRST and lands_missing(barrow).size() == SEALS_FROM[id].size():
			for land: StringName in SEALS_FROM[id]:
				firsts["seal:" + land] = true
	won_runes = maxi(int(saved.get("won_runes", 0)), 0)
	_name = _trimmed(str(saved.get("name", "")))   # non dal setter: leggere un salvataggio non deve farne scrivere un altro
	_recount()
	changed.emit()


func _trimmed(text: String) -> String:
	return text.strip_edges().left(NAME_MAX).strip_edges()


func _known(ids: Variant, among: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	if ids is Array:
		for id in ids:                      # nell'ordine del salvataggio: l'ultima runa incisa resta l'ultima
			for data in among:
				if data.id == StringName(str(id)) and not data.id in out:
					out.append(data.id)
	return out
