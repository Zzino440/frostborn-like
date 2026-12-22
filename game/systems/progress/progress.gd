extends Node
## La crescita del personaggio (autoload Progress, docs/progression.md): Fama e livello, rune incise, galdr imparati, doni
## di Jól, prime volte. Ascolta i fatti di gioco (GameEvents) e dà la Fama; le statistiche arrivano al PG da PlayerStats,
## che chiede a `stat`. Il livello non apre e non chiude niente: zone e ricette si aprono con materiali e fuochi.
##   Progress.add(50, "Obiettivo")   Progress.has(&"rune_tiwaz")   if Progress.first("stone:asta_1"): …

signal changed                                    ## livello, rune, galdr o doni cambiati: chi mostra si rinfresca
signal fame_gained(amount: int, reason: String)   ## `reason` vuota = roba di ogni momento (un colpo, un ramo)
signal level_up(level: int)
signal rune_carved(rune: RuneData)
signal galdr_learned(song: GaldrData)

const RUNE_DIR := "res://data/runes/"
const GALDR_DIR := "res://data/galdr/"
const GIFT_DIR := "res://data/gifts/"
const GROWING := 25                     ## fino a questo livello si cresce (LEVEL_COST × n e vita in più); dopo solo rune
const LEVEL_COST := 100
const LATE_COST := 2500
const LEVEL_HEALTH := 3.0               ## vita in più a ogni livello
const FIRST_RUNE := 3                   ## prima runa a questo livello, poi una ogni due
const SONG_SLOTS := 2                   ## caselle dei galdr; la seconda si apre col primo fuoco di vetta

## Fama per i fatti che non hanno un dato loro (colpi: ItemData.fame; nemici: EnemyData.fame; obiettivi: ObjectiveData).
const FAME := {chest = 25, day = 30, winter = 400, place = 100, built = 15, stone = 80}
const FAME_MADE := [30, 60, 120, 200]   ## prima volta che si crea un oggetto, per rarità (ItemData.Rarity)

var level := 1
var fame := 0                           ## punti dentro il livello
var carved: Array[StringName] = []      ## rune incise, nell'ordine scelto
var songs: Array[StringName] = []       ## galdr imparati
var slots: Array[StringName] = [&"", &""]   ## galdr sui pulsanti
var gifts: Array[StringName] = []       ## doni scelti a Jól
var firsts := {}                        ## prime volte già premiate: chiave → true

var _runes: Array[RuneData] = []        ## tutte, per famiglia e ordine
var _songs: Array[GaldrData] = []
var _gifts: Array[GiftData] = []
var _sums := {}                         ## StatModifier.Stat → somma di livello, rune e doni


func _ready() -> void:
	_runes.assign(_load_dir(RUNE_DIR))
	_runes.sort_custom(func(a: RuneData, b: RuneData) -> bool: return a.aett * 10 + a.order < b.aett * 10 + b.order)
	_songs.assign(_load_dir(GALDR_DIR))
	_gifts.assign(_load_dir(GIFT_DIR))
	SaveGame.register_part(&"progress", _save, _load)
	GameEvents.gathered.connect(func(item: ItemData, _quantity: int) -> void: add(item.fame))
	GameEvents.crafted.connect(_on_made)
	GameEvents.produced.connect(_on_made)
	GameEvents.built.connect(_on_built)
	GameEvents.upgraded.connect(_on_built)
	GameEvents.enemy_killed.connect(func(data: Resource, _enemy: Node3D) -> void: add(data.fame))
	GameEvents.chest_opened.connect(func(_body: Node3D) -> void: add(FAME.chest))
	GameEvents.place_entered.connect(_on_place_entered)
	Seasons.day_passed.connect(func(_summary: Dictionary) -> void: add(FAME.day))
	Seasons.fire_lit.connect(func(_fires: int) -> void:
		add(FAME.winter, "Inverno superato")
		changed.emit())   # una runa in più


# --- Fama e livello -------------------------------------------------------

## Punti per passare dal livello `from` al successivo.
func cost(from := level) -> int:
	return LEVEL_COST * from if from < GROWING else LATE_COST


## Dà Fama (con la statistica FAME del PG già dentro `_sums`); può far salire più livelli insieme.
func add(amount: int, reason := "") -> void:
	if amount <= 0:
		return
	amount = roundi(amount * (1.0 + stat(StatModifier.Stat.FAME)))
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
		GameEvents.announced.emit("Livello %d" % level, _level_text(before))
		GameEvents.happened.emit(&"level", &"")
		changed.emit()
	SaveGame.save_soon()


func _level_text(before: int) -> String:
	var lines: Array[String] = []
	if before < GROWING:
		lines.append("+%d di vita" % roundi(LEVEL_HEALTH * (mini(level, GROWING) - before)))
	if rune_points() > 0:
		lines.append("una runa da incidere" if rune_points() == 1 else "%d rune da incidere" % rune_points())
	return " · ".join(lines)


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


## Rune guadagnate in tutto: una ogni due livelli dal terzo, una a livello dopo il 25, una a fuoco di vetta.
func runes_earned() -> int:
	var by_level := maxi((mini(level, GROWING) - FIRST_RUNE) / 2 + 1, 0) + maxi(level - GROWING, 0)
	return mini(by_level + Seasons.fires, _runes.size())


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
	return true


## Al focolare: tutte le rune tornano da scegliere, gratis.
func forget_runes() -> void:
	carved.clear()
	_recount()
	SaveGame.save_soon()
	changed.emit()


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


## Quante caselle sono aperte: la prima subito, la seconda col primo fuoco di vetta.
func open_slots() -> int:
	return SONG_SLOTS if Seasons.fires > 0 else 1


## Impara il galdr e lo mette nella prima casella libera.
func learn(id: StringName) -> void:
	var data := song(id)
	if not data or knows(id):
		return
	songs.append(id)
	for i in open_slots():
		if slots[i] == &"":
			slots[i] = id
			break
	SaveGame.save_soon()
	galdr_learned.emit(data)
	GameEvents.happened.emit(&"galdr", id)
	changed.emit()


## Mette un galdr conosciuto nella casella (&"" = la svuota); se era nell'altra, le due si scambiano.
func set_song(index: int, id: StringName) -> void:
	if index >= open_slots() or (id != &"" and not knows(id)):
		return
	var other := slots.find(id) if id != &"" else -1
	if other >= 0:
		slots[other] = slots[index]
	slots[index] = id
	SaveGame.save_soon()
	changed.emit()


# --- doni -----------------------------------------------------------------

func all_gifts() -> Array[GiftData]:
	return _gifts


func take_gift(gift: GiftData) -> void:
	if gift.id in gifts:
		return
	gifts.append(gift.id)
	_recount()
	SaveGame.save_soon()
	GameEvents.happened.emit(&"gift", gift.id)
	changed.emit()


# --- statistiche ----------------------------------------------------------

## Fonte di PlayerStats: quanto danno insieme livello, rune e doni.
func stat(of_stat: StatModifier.Stat) -> float:
	return _sums.get(of_stat, 0.0)


func _recount() -> void:
	_sums = {StatModifier.Stat.MAX_HEALTH: LEVEL_HEALTH * (mini(level, GROWING) - 1)}
	var sources: Array[StatModifier] = []
	for rune in _runes:
		if has(rune.id):
			sources.append_array(rune.modifiers)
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
			"firsts": firsts.keys()}


## {} = si riparte da zero. Una runa, un galdr o un dono che il gioco non conosce più si salta: la runa torna da scegliere.
func _load(saved: Dictionary) -> void:
	level = maxi(int(saved.get("level", 1)), 1)
	fame = maxi(int(saved.get("fame", 0)), 0)
	carved = _known(saved.get("carved"), _runes)
	songs = _known(saved.get("songs"), _songs)
	gifts = _known(saved.get("gifts"), _gifts)
	slots = [&"", &""]
	var saved_slots: Variant = saved.get("slots")
	if saved_slots is Array:
		for i in mini(saved_slots.size(), SONG_SLOTS):
			if StringName(str(saved_slots[i])) in songs:
				slots[i] = StringName(str(saved_slots[i]))
	firsts = {}
	var saved_firsts: Variant = saved.get("firsts")
	if saved_firsts is Array:
		for key in saved_firsts:
			firsts[str(key)] = true
	_recount()
	changed.emit()


func _known(ids: Variant, among: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	if ids is Array:
		for data in among:
			if String(data.id) in ids:
				out.append(data.id)
	return out
