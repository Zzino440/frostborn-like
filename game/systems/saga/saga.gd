extends Node
## La saga (autoload Saga, docs/progression.md → «La storia»): la catena di obiettivi della storia, uno alla volta, e i conti
## di tutto quello che il giocatore ha fatto. I conti partono dall'inizio della partita: un obiettivo già fatto si chiude da
## solo. Qui stanno anche le pietre di Ásta (una non letta a uscita), i versi, i sussurri e il nome scelto; le richieste dei
## corvi in `ravens` (Ravens), le imprese in `feats` (Feats), le tacche delle terre in `notches` (Notches), i cacciatori senza nome in
## `fifty` (Fifty), i cartelli a schermo pieno in
## `stage` (StoryStage).
## Chi aggiunge un fatto nuovo lo annuncia con GameEvents (o `GameEvents.happened`): qui si conta da solo.
##   Saga.tally(&"killed", &"enemy_wolf")   Saga.pin(recipe)   Saga.tell(&"first_fire")

signal changed                                  ## obiettivo, conti o «Segna» cambiati
signal completed(objective: ObjectiveData)
signal chapter_opened(chapter: int)
signal stone_read(stone: StoneData)

const DIR := "res://data/saga/"
const CHAPTER_DIR := "res://data/chapters/"
const STONE_DIR := "res://data/stones/"
const STONE_SCENE := "res://game/world/runestone/runestone.tscn"
const STAGE_SCENE := "res://game/ui/saga/story_stage.tscn"
const HOME := &"place_base"
const MARKS := 2                                ## luoghi segnati sulla mappa del mondo al massimo
const SEEK_STEPS := 3                           ## passi di ricetta all'indietro per arrivare al materiale grezzo
const LAST_KING := &"enemy_king_nameless"
const ICONS := {
	hearth = preload("res://assets/third_party/game_icons/campfire.svg"),
	place = preload("res://assets/third_party/game_icons/treasure_map.svg"),
	killed = preload("res://assets/third_party/game_icons/crossed_swords.svg"),
	king = preload("res://assets/third_party/game_icons/tombstone.svg"),
	seal = preload("res://assets/third_party/game_icons/dungeon_gate.svg"),
	stone = preload("res://assets/third_party/game_icons/rune_stone.svg"),
	floor = preload("res://assets/third_party/game_icons/stairs_goal.svg"),
	chest = preload("res://assets/ui/icons/ui_chest_base_icon_v01.svg"),
	other = preload("res://assets/third_party/game_icons/scroll_unfurled.svg"),
}

## Il finale: niente, il nome è stato scelto (si torna a casa), la saga è stata cantata davanti alla pietra.
enum Ending { NONE, NAMED, SUNG }

## Obiettivi che hanno cambiato id: chi li aveva già chiusi in un salvataggio vecchio non li ritrova da fare.
const RENAMED := {&"saga_runekeeper_coat": &"saga_epic_coat", &"saga_warden_weapon": &"saga_raven_weapon"}
## Obiettivi aggiunti dopo, ognuno col passo che gli viene dietro: chi quel passo l'aveva già chiuso non torna indietro a farlo.
const ADDED := {&"saga_mending_bench": &"saga_pickaxe_iron"}

var tallies := {}                               ## «fatto:bersaglio» → quante volte; «fatto:» = con qualunque bersaglio
var done: Array[StringName] = []                ## obiettivi chiusi
var pinned: Resource                            ## «Segna»: RecipeData, BuildPieceData o HearthLevelData da tenere sullo schermo (null = niente)
var stones: Array[StringName] = []              ## pietre lette, nell'ordine
var told: Array[StringName] = []                ## sussurri già detti (Whispers)
var tracker_open := true                        ## il segnalatore dell'HUD è aperto
var hero_name := ""                             ## il nome scelto alla fine
var ending := Ending.NONE
var started := false                            ## il prologo è passato
var plays_scenes := true                       ## prologo, finale e sussurri partono da soli; spento se il gioco lo guida uno script
var ravens := Ravens.new()
var feats := Feats.new()
var notches := Notches.new()
var fifty := Fifty.new()
var stage: StoryStage

var _objectives: Array[ObjectiveData] = []      ## tutti, in ordine
var _chapters: Array[ChapterData] = []
var _stones: Array[StoneData] = []
var _stone_here: StoneData                      ## la pietra che la mappa in arrivo mette giù
var _owed := {}                                 ## premi che non entravano nello zaino: path → quantità
var _checking := false
var _floors := 0                                ## piani finiti in questa discesa nel tumulo senza fondo


func _ready() -> void:
	plays_scenes = get_tree().get_script() == null
	_objectives.assign(_load_dir(DIR))
	_objectives.sort_custom(func(a: ObjectiveData, b: ObjectiveData) -> bool: return a.chapter * 100 + a.order < b.chapter * 100 + b.order)
	_chapters.assign(_load_dir(CHAPTER_DIR))
	_chapters.sort_custom(func(a: ChapterData, b: ChapterData) -> bool: return a.number < b.number)
	_stones.assign(_load_dir(STONE_DIR))
	_stones.sort_custom(func(a: StoneData, b: StoneData) -> bool: return a.order < b.order)
	SaveGame.register_part(&"saga", _save, _load)
	GameEvents.gathered.connect(func(item: ItemData, quantity: int) -> void: note(&"gathered", item.id, quantity))
	GameEvents.looted.connect(func(item: ItemData, quantity: int) -> void: note(&"looted", item.id, quantity))
	GameEvents.crafted.connect(_on_made.bind(&"crafted"))
	GameEvents.produced.connect(_on_made.bind(&"produced"))
	GameEvents.used.connect(func(item: ItemData) -> void: note(&"used", item.id))
	GameEvents.built.connect(_on_built.bind(&"built"))
	GameEvents.upgraded.connect(_on_built.bind(&"upgraded"))
	GameEvents.enemy_killed.connect(func(data: Resource, _enemy: Node3D) -> void: note(&"killed", data.id))
	GameEvents.chest_opened.connect(func(_body: Node3D) -> void: note(&"chest", &""))
	GameEvents.place_entered.connect(_on_place_entered)
	GameEvents.player_died.connect(func(_place: PlaceData) -> void: note(&"death", &""))
	GameEvents.player_respawned.connect(_at_home)
	GameEvents.happened.connect(_on_happened)
	Seasons.day_passed.connect(func(_day: int) -> void: note(&"day", &""))
	Hearth.raised.connect(func(level: int) -> void:
		if pinned is HearthLevelData and pinned.level <= level:
			pin(null))
	Progress.king_beaten.connect(_on_king_beaten)
	ZoneRules.add(_place_stone)
	ravens.name = "Ravens"
	add_child(ravens)
	feats.name = "Feats"
	add_child(feats)
	notches.name = "Notches"
	add_child(notches)
	fifty.name = "Fifty"
	add_child(fifty)
	stage = (load(STAGE_SCENE) as PackedScene).instantiate()
	add_child(stage)
	add_child(Whispers.new())


func _load_dir(dir: String) -> Array:
	var out := []
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with(".tres"):
			out.append(load(dir + file))
	return out


# --- conti e obiettivi ----------------------------------------------------

## Un fatto è successo `quantity` volte: si conta col suo bersaglio e nel totale.
func note(event: StringName, target: StringName, quantity := 1) -> void:
	var keys := ["%s:" % event]
	if target != &"":
		keys.append("%s:%s" % [event, target])
	for key in keys:
		tallies[key] = int(tallies.get(key, 0)) + quantity
	SaveGame.save_soon()
	changed.emit()
	if not _checking:
		_checking = true
		_check.call_deferred()   # dopo chi ha annunciato il fatto: il premio può riempire lo zaino


func tally(event: StringName, target := &"") -> int:
	return int(tallies.get("%s:%s" % [event, target], 0))


## Quanti bersagli diversi ha avuto un fatto (luoghi visti, pietre lette); fra i luoghi casa non conta.
func kinds(event: StringName) -> int:
	var prefix := "%s:" % event
	var count_all := 0
	for key: String in tallies:
		if key.begins_with(prefix) and key != prefix and key != "place:" + HOME:
			count_all += 1
	return count_all


func objectives() -> Array[ObjectiveData]:
	return _objectives


## L'obiettivo di adesso: il primo non chiuso (null = storia finita).
func current() -> ObjectiveData:
	for objective in _objectives:
		if not objective.id in done and _known(objective):
			return objective
	return null


## A che punto è un obiettivo, al massimo la sua quantità.
func count(objective: ObjectiveData) -> int:
	var counted := 0 if objective.event == &"floor" else tally(objective.event, objective.target)
	return mini(maxi(counted, _standing(objective)), objective.quantity)


## Il piano più profondo finito nel tumulo senza fondo (i conti `floor:N` di `_on_happened`).
func deepest() -> int:
	var most := 0
	for key: String in tallies:
		if key.begins_with("floor:"):
			most = maxi(most, int(key.get_slice(":", 1)))
	return most


## Quello che lo stato del gioco dice da sé, anche in una partita cominciata prima della saga.
func _standing(objective: ObjectiveData) -> int:
	match objective.event:
		&"hearth":
			return Hearth.level
		&"level":
			return Progress.level
		&"rune":
			return Progress.carved.size()
		&"galdr":
			return Progress.songs.size()
		&"stone":
			return stones.size()
		&"floor":
			return deepest()
		&"king":
			return int(Progress.has_beaten(objective.target))
		&"place", &"made":
			return int(([objective.target] + objective.or_targets).any(func(id: StringName) -> bool: return Progress.firsts.has("%s:%s" % [objective.event, id])))
		&"built":
			return int(SaveGame.has_built(objective.target))
	return 0


## Famiglia e variante di un oggetto, senza il pezzo («weapon_raven»): un obiettivo che vale con qualunque arma di
## una serie conta `made_set`.
func _set_of(item: ItemData) -> StringName:
	var words := String(item.id).split("_")
	return StringName(words[0] + "_" + words[-1])


## Le ricette che chiudono un obiettivo di `made` o `made_set`, dalla prima che si apre.
func _recipes_for(objective: ObjectiveData) -> Array[RecipeData]:
	var out: Array[RecipeData] = RecipeBook.all().filter(func(r: RecipeData) -> bool:
		return (r.result.id if objective.event == &"made" else _set_of(r.result)) in [objective.target] + objective.or_targets)
	out.sort_custom(func(a: RecipeData, b: RecipeData) -> bool: return a.level < b.level)
	return out


## La ricetta del passo di adesso (un oggetto da creare, un arredo da posare): il Crafting si apre già su quella. null = non si crea niente.
func recipe_now() -> RecipeData:
	var step := current()
	var recipes: Array[RecipeData] = []
	if step and step.event in [&"made", &"made_set"]:
		recipes = _recipes_for(step)
	elif step and step.event == &"built" and Catalog.item(step.target):
		recipes = RecipeBook.making(Catalog.item(step.target))
	return null if recipes.is_empty() else recipes[0]


## Quello di cui il passo di adesso chiede i materiali: la ricetta, se è una sola a chiuderlo, o il gradino del focolare. null = non
## si fa niente, o tocca al giocatore scegliere fra più cose.
func thing_now() -> Resource:
	var step := current()
	if not step or step.event == &"made_set" or not step.or_targets.is_empty():
		return null
	return Hearth.next() if step.event == &"hearth" else recipe_now()


## Il gioco sa ancora cosa chiede l'obiettivo: uno che nomina un oggetto, un pezzo o un
## luogo che non c'è si salta, la storia non si ferma.
func _known(objective: ObjectiveData) -> bool:
	match objective.event:
		&"made", &"made_set":
			return not _recipes_for(objective).is_empty()
		&"built":
			return Catalog.piece(objective.target) != null
		&"place":
			var place := Catalog.place(objective.target)
			return place != null and place.is_open()
		&"king":
			return Catalog.places().any(func(place: PlaceData) -> bool: return place.king == objective.target and place.is_open())
	return true


## Perché adesso non si può ancora fare, in una riga («La ricetta si apre al livello 6»); "" = si può.
func blocked(objective: ObjectiveData) -> String:
	match objective.event:
		&"made", &"made_set":
			var recipes := _recipes_for(objective)
			if recipes.is_empty():
				return ""
			if recipes[0].level > Progress.level:
				return "Si apre al livello %d, sei al %d: richieste e imprese danno Fama" % [recipes[0].level, Progress.level]
			var piece := Catalog.station(recipes[0].station)
			if piece and not SaveGame.has_built(piece.id):
				return "Prima costruisci: %s" % piece.display_name
		&"built":
			var wanted := Catalog.piece(objective.target)
			if wanted and not Hearth.allows(wanted):
				return "Prima alza il focolare al gradino %d · %s" % [wanted.unlock_tier, Hearth.data(wanted.unlock_tier).title]
		&"place":
			var place := Catalog.place(objective.target)
			if place and not Progress.is_open(place):
				return Progress.why_closed(place)
			if place and place.kind == PlaceData.Kind.BARROW and not SealBearer.needs(place).is_empty():
				return SealBearer.needs(place)[0]
		&"hearth":
			var next := Hearth.next()
			if next and next.king != &"" and not Progress.has_beaten(next.king):
				return "Prima deve cadere %s" % king_name(next.king)
	return ""


## Cosa dire sotto il titolo: che cosa viene prima; imparato a creare (dal primo atto), il materiale che manca e dove si trova, contando
## zaino e bauli; altrimenti come si fa. Se è quello che si è segnato, i materiali li conta già la riga sotto.
func hint(objective: ObjectiveData) -> String:
	var wall := blocked(objective)
	if wall:
		return wall
	var thing := thing_now() if objective == current() and objective.chapter > 0 else null
	if not thing or thing == pinned:
		return objective.text
	if objective.event == &"built" and _stock().has(Catalog.item(objective.target).resource_path):
		return "Ce l'hai già: posalo in casa, dalla casetta a destra."
	var state := state_of(thing)
	if not state.item:
		return state.hint
	return "Ti manca: %s %d/%d%s" % [state.item.display_name, state.have, state.need, " · " + state.hint if state.hint else ""]


func icon_of(objective: ObjectiveData) -> Texture2D:
	if objective.icon:
		return objective.icon
	var item := Catalog.item(objective.target)
	if item and item.icon:
		return item.icon
	return ICONS.get(String(objective.event), ICONS.other)


## Chiude l'obiettivo di adesso se è già fatto, e i successivi se lo sono anche loro.
func _check() -> void:
	_checking = false
	var objective := current()
	if not objective or count(objective) < objective.quantity:
		return
	done.append(objective.id)
	SaveGame.save_soon()
	completed.emit(objective)
	Progress.add(objective.fame, objective.title)
	give(objective.rewards)
	var next := current()
	if next and next.chapter != objective.chapter:
		chapter_opened.emit(next.chapter)
		var opened := chapter(next.chapter)
		if opened:
			GameEvents.announced.emit(opened.title, opened.opening)
	changed.emit()
	_checking = true
	_check.call_deferred()


func _on_made(item: ItemData, quantity: int, how: StringName) -> void:
	note(how, item.id, quantity)
	note(&"made", item.id, quantity)
	note(&"made_set", _set_of(item), quantity)
	if pinned is RecipeData and pinned.result == item:
		pin(null)


func _on_built(piece: Resource, how: StringName) -> void:
	note(how, piece.id)
	if pinned == piece:
		pin(null)


## Un piano finito nel tumulo senza fondo conta per quanto si è scesi in questa discesa, che riparte sempre dal primo.
func _on_happened(what: StringName, target: StringName) -> void:
	if what == &"floor":
		_floors += 1
		target = StringName(str(_floors))
	note(what, target)


func _on_place_entered(place: PlaceData) -> void:
	_floors = 0
	_watch_bag()                                 # premi in attesa da prima di aver chiuso il gioco
	note(&"place", place.id)
	if place.id == HOME:
		_at_home()


## A casa: il prologo la prima volta, la saga cantata quando si torna col nome (chiesto adesso, se il gioco si era chiuso prima).
func _at_home() -> void:
	if not plays_scenes:
		return
	if not started:
		started = true
		stage.prologue()
	elif Progress.has_beaten(LAST_KING) and ending == Ending.NONE:
		await stage.calm()
		await stage.ask_who_you_are()
		stage.sing()
	elif ending == Ending.NAMED:
		stage.sing()


# --- premi ----------------------------------------------------------------

## Mette i premi nello zaino con un avviso; quello che non entra aspetta che si liberi una casella, non si perde.
func give(rewards: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	for item: ItemData in rewards:
		var left: int = player.inventory.add_item(item, rewards[item]) if player else rewards[item]
		if left < rewards[item]:
			GameEvents.notice.emit(item.icon, "Premio", "%s ×%d" % [item.display_name, rewards[item] - left])
		if left > 0:
			_owed[item.resource_path] = int(_owed.get(item.resource_path, 0)) + left
			GameEvents.notice.emit(item.icon, "Zaino pieno", "%s ×%d ti aspetta: libera una casella" % [item.display_name, left])
	_watch_bag()


## I premi rimasti fuori si riprovano a ogni cambiamento dello zaino, e subito.
func _watch_bag() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if not player or _owed.is_empty() or player.inventory.changed.is_connected(_give_owed):
		return
	player.inventory.changed.connect(_give_owed, CONNECT_DEFERRED)
	_give_owed.call_deferred()


func _give_owed() -> void:
	if _owed.is_empty():
		return
	var player := get_tree().get_first_node_in_group(&"player")
	for path: String in _owed.keys():
		var item := load(path) as ItemData
		var owed: int = _owed[path]
		if not item or not player.inventory.can_add(item, 1):
			continue
		_owed.erase(path)                        # prima: aggiungendo, lo zaino richiama qui
		give({item: owed})


# --- «Segna» --------------------------------------------------------------

## «Segna» su una ricetta, un pezzo o un gradino del focolare: il segnalatore conta cosa manca e dove si trova. null = togli.
func pin(thing: Resource) -> void:
	pinned = thing
	SaveGame.save_soon()
	changed.emit()


## Cosa manca a quello che si è segnato (`state_of`); {} = niente di segnato.
func pin_state() -> Dictionary:
	return state_of(pinned) if pinned else {}


## Cosa manca a una ricetta, un pezzo o un gradino del focolare, contando zaino e bauli della base:
## {title, icon, item (il primo che manca, null = c'è tutto), have, need, hint}.
func state_of(thing: Resource) -> Dictionary:
	var out := {title = "", icon = null, item = null, have = 0, need = 0, hint = ""}
	var cost: Dictionary[ItemData, int]
	var ready := "C'è tutto"
	if thing is RecipeData:
		cost = thing.ingredients
		out.title = thing.result.display_name
		out.icon = thing.result.icon
		var station := Catalog.station(thing.station)
		ready = "C'è tutto: %s" % (station.display_name if thing.queued and station else "aprila nel Crafting")
		if thing.level > Progress.level:
			ready = "C'è tutto: si apre al livello %d" % thing.level
	elif thing is BuildPieceData:
		cost = thing.cost
		out.title = thing.display_name
		out.icon = thing.icon
		ready = "C'è tutto: apri Costruisci"
	elif thing is HearthLevelData:
		cost = thing.cost
		out.title = thing.title
		out.icon = ICONS.hearth
		ready = "C'è tutto: torna al focolare"
		if thing.king != &"" and not Progress.has_beaten(thing.king):
			ready = "Prima deve cadere %s" % king_name(thing.king)
	var stock := _stock()
	for item in cost:
		var have := int(stock.get(item.resource_path, 0))
		if have < cost[item]:
			out.merge({item = item, have = have, need = cost[item], hint = where(item)}, true)
			return out
	out.hint = ready
	return out


## Fra `things` (come per `pin`) quella a cui manca meno: la media di quanta parte c'è di ogni materiale. Quelle a cui non manca
## niente e quelle di cui non c'è ancora niente non contano (null = nessuna).
func nearest(things: Array[Resource]) -> Resource:
	var stock := _stock()
	var best: Resource = null
	var most := 0.0
	for thing in things:
		var cost: Dictionary = thing.ingredients if thing is RecipeData else thing.cost
		var there := 0.0                         # materiali che ci sono, contando le parti
		for item: ItemData in cost:
			there += minf(float(stock.get(item.resource_path, 0)) / cost[item], 1.0)
		if there < cost.size() and there / cost.size() > most:
			best = thing
			most = there / cost.size()
	return best


## Il materiale grezzo da andare a prendere per quello che si è segnato, o se no per il passo di adesso: quello che manca se una terra lo dà, altrimenti ciò che
## serve per farlo e non c'è ancora (assi → legno). Vuoto = niente da fare, o c'è tutto. `places`: i luoghi veri, con le risorse.
func pin_wanted(places: Array[PlaceData]) -> Array[ItemData]:
	var out: Array[ItemData] = []
	var thing := pinned if pinned else thing_now()
	if thing:
		var cost: Dictionary = thing.ingredients if thing is RecipeData else thing.cost
		var stock := _stock()
		for item: ItemData in cost:
			_seek(item, cost[item] - int(stock.get(item.resource_path, 0)), stock, places, SEEK_STEPS, out)
	return out


## Dove andare per un oggetto: la terra aperta più facile che lo dà, o quelle (al massimo due) che danno ciò che serve a farlo; a
## pari difficoltà quella dove è più tipico (`PlaceData.resources` è in quest'ordine). Casa non conta: lì le cose non tornano.
func places_for(item: ItemData, places: Array[PlaceData]) -> Array[PlaceData]:
	var raw: Array[ItemData] = []
	_seek(item, 1, _stock(), places, SEEK_STEPS, raw)
	return _giving(raw, places)


## I luoghi da segnare sulla mappa: quello che il passo della saga chiede (per un sigillo, le terre dove qualcuno lo porta), poi
## quelli dei materiali che mancano. Al massimo due.
func places_to_mark(places: Array[PlaceData]) -> Array[PlaceData]:
	var out: Array[PlaceData] = []
	var step := current()
	if step and step.event in [&"gathered", &"looted"] and Catalog.item(step.target):
		out = places_for(Catalog.item(step.target), places)
	elif step:
		for place in places:
			var asked := place.id == step.target
			match step.event:
				&"king":
					asked = place.king == step.target
				&"seal":
					asked = str(place.difficulty) == step.target and place.kind != PlaceData.Kind.BARROW and _seal_counts(place)
				&"place":
					asked = asked or Progress.lands_missing(Catalog.place(step.target)).has(place.id)   # la porta aspetta un sigillo da lì
				&"killed":
					asked = place.id == step.place
			if asked and Progress.is_open(place):
				out.append(place)
	for place in _giving(pin_wanted(places), places):
		if not place in out:
			out.append(place)
	return out.slice(0, MARKS)


## Un sigillo di quella terra serve alla porta di adesso: tutte, salvo quando ne manca solo da un'altra.
func _seal_counts(land: PlaceData) -> bool:
	var door := SealBearer.door(land.difficulty)
	return Progress.lands_missing(door).is_empty() or Progress.wants_seal(door, land)


## I luoghi aperti che insieme danno di più: ognuno dopo il primo deve dare qualcosa che gli altri non danno.
func _giving(items: Array[ItemData], places: Array[PlaceData]) -> Array[PlaceData]:
	var out: Array[PlaceData] = []
	var left := items.duplicate()
	while out.size() < MARKS:
		var best: PlaceData
		var best_rank := []
		for i in places.size():
			var place := places[i]
			var found := left.filter(func(item: ItemData) -> bool: return item in place.resources)
			if found.is_empty() or place.id == HOME or not Progress.is_open(place):
				continue
			var rank := [place.difficulty, -found.size(), place.resources.find(found[0]), i]
			if best == null or rank < best_rank:
				best = place
				best_rank = rank
		if best == null:
			break
		out.append(best)
		left = left.filter(func(item: ItemData) -> bool: return not item in best.resources)
	return out


## Aggiunge a `out` i grezzi per avere ancora `missing` pezzi di `item`, tolto quello che c'è in `stock`. `steps` ferma le
## ricette che girano in tondo.
func _seek(item: ItemData, missing: int, stock: Dictionary, places: Array[PlaceData], steps: int, out: Array[ItemData]) -> void:
	if missing <= 0 or item in out:
		return
	if places.any(func(p: PlaceData) -> bool: return p.id != HOME and item in p.resources):
		out.append(item)
	elif steps > 0:
		for recipe in RecipeBook.making(item):
			for part in recipe.ingredients:
				var need: int = recipe.ingredients[part] * ceili(missing / float(recipe.result_quantity))
				_seek(part, need - int(stock.get(part.resource_path, 0)), stock, places, steps - 1, out)


## Quello che si ha, fra zaino, bauli della base, addosso e in mano (un pezzo che si porta si migliora lì): path → quanti.
func _stock() -> Dictionary:
	var out := SaveGame.in_chests()
	var player := get_tree().get_first_node_in_group(&"player")
	if player:
		for slot: Inventory.Slot in player.inventory.slots:
			if slot.item:
				out[slot.item.resource_path] = int(out.get(slot.item.resource_path, 0)) + slot.quantity
		for item: ItemData in player.equipment.worn.values() + [player.held]:
			if item:
				out[item.resource_path] = int(out.get(item.resource_path, 0)) + 1
	return out


## Dove si prende un oggetto, in una riga: il posto se ne ha uno («Pietraia»), altrimenti chi lo fa («Fucina»).
func where(item: ItemData) -> String:
	if item.found:
		return item.found.get_slice("\n", 0)
	for recipe in RecipeBook.making(item):
		var station := Catalog.station(recipe.station)
		return "Si fa qui: %s" % (station.display_name if station else "Crafting")
	return ""


# --- re e versi -----------------------------------------------------------

## Il prossimo re e la porta del suo tumulo: {place, have, need, open} ({} = sono caduti tutti). Una porta aperta coi primi tre
## sigilli resta aperta finché il re è in piedi: chi ci è morto dentro non ne deve cercare altri.
func next_king() -> Dictionary:
	for king in Progress.KINGS:
		if Progress.has_beaten(king):
			continue
		for place in Catalog.places():
			if place.king == king:
				var need := Progress.seals_needed(place)
				var open := need == Progress.SEALS_AGAIN
				return {place = place, have = need if open else Progress.seals_counted(place), need = need, open = open}
	return {}


## «Vemund il Cacciatore»: è il titolo del passo che lo chiede, già in memoria. Da `EnemyData` si caricherebbe dal disco tutto il re
## (modello, suoni, mosse: 50 ms sul PC) per leggerne il nome; che siano uguali lo controlla test_progression.
func king_name(king: StringName) -> String:
	for objective in _objectives:
		if objective.event == &"king" and objective.target == king:
			return objective.title
	return ""


func chapters() -> Array[ChapterData]:
	return _chapters


func chapter(number: int) -> ChapterData:
	for data in _chapters:
		if data.number == number:
			return data
	return null


## Un verso è scritto quando il suo obiettivo è chiuso, o quando l'atto è passato.
func is_written(data: ChapterData, line: int) -> bool:
	var step := current()
	return data.written_by[line] in done or not step or step.chapter > data.number


## Il verso com'è adesso, col nome scelto al suo posto.
func verse(data: ChapterData, line: int) -> String:
	return data.lines[line].replace("%s", hero_name if hero_name else "…")


# --- pietre di Ásta -------------------------------------------------------

func all_stones() -> Array[StoneData]:
	return _stones


## Le sue righe com'è adesso: quella di casa, scelto il nome, non è più grattata.
func stone_words(stone: StoneData) -> String:
	if stone.place == HOME and hero_name:
		return "%s.\nQui c'era un nome grattato via. Adesso ce n'è uno inciso a fondo." % hero_name
	return stone.text


## La prossima pietra da leggere in quella terra (null = lette tutte): prima le sue, poi quelle senza un posto.
func next_stone(place: StringName) -> StoneData:
	for own: bool in [true, false]:
		for stone in _stones:
			if not stone.id in stones and stone.kings_needed <= Progress.kings.size() \
					and (stone.place == place if own else stone.place == &""):
				return stone
	return null


## C'è una pietra non letta in una terra dove si può andare (richieste dei corvi).
func has_stones_left() -> bool:
	return place_with_stone() != null


## La prima terra dove si può andare che ha ancora una pietra non letta (null = nessuna).
func place_with_stone() -> PlaceData:
	for stone in _stones:
		var place := Catalog.place(stone.place)
		if not stone.id in stones and stone.place != HOME and place != null and Progress.is_open(place):
			return place
	return null


## Il giocatore l'ha letta: la prima volta vale Fama e resta nel pannello Saga.
func read_stone(stone: StoneData) -> void:
	if stone.id in stones:
		return
	stones.append(stone.id)
	Progress.add(Progress.FAME.stone, stone.title)
	GameEvents.happened.emit(&"stone", stone.id)
	stone_read.emit(stone)


## Regola delle zone: una pietra non letta a uscita. La scena la chiede con `stone_here`.
func _place_stone(props: ZoneProps, place: PlaceData) -> void:
	_stone_here = next_stone(place.id)
	if _stone_here:
		var more := props.landmarks.duplicate()
		more.append(load(STONE_SCENE))
		props.landmarks = more


func stone_here() -> StoneData:
	return _stone_here


# --- la voce e il finale --------------------------------------------------

## Una riga di Ásta, una volta sola nella partita.
func tell(key: StringName) -> void:
	if key in told or not Whispers.LINES.has(key):
		return
	told.append(key)
	SaveGame.save_soon()
	if plays_scenes:
		stage.whisper(Whispers.LINES[key])


func _on_king_beaten(king: StringName) -> void:
	if king == LAST_KING and plays_scenes:
		stage.fall_of_the_nameless()


## Il nome scelto: resta nella saga, nella schermata Eroe e sulla pietra davanti a casa.
func set_name_chosen(chosen: String) -> void:
	hero_name = chosen
	ending = Ending.NAMED
	if &"chosen_name" in Progress:
		Progress.set(&"chosen_name", chosen)
		Progress.changed.emit()
	SaveGame.save_soon()
	changed.emit()



# --- salvataggio ----------------------------------------------------------

func _save() -> Dictionary:
	return {"tallies": tallies, "done": done, "pinned": pinned.resource_path if pinned else "", "stones": stones, "told": told,
			"tracker_open": tracker_open, "hero_name": hero_name, "ending": ending, "started": started, "owed": _owed}


func _load(saved: Dictionary) -> void:
	tallies = {}
	var saved_tallies: Variant = saved.get("tallies")
	if saved_tallies is Dictionary:
		for key in saved_tallies:
			tallies[str(key)] = int(saved_tallies[key])
	done = _names(saved.get("done"))
	for old: StringName in RENAMED:
		if old in done:
			done[done.find(old)] = RENAMED[old]
	for late: StringName in ADDED:
		if ADDED[late] in done and not late in done:
			done.append(late)
	stones = _names(saved.get("stones")).filter(func(id: StringName) -> bool:
		return _stones.any(func(stone: StoneData) -> bool: return stone.id == id))
	told = _names(saved.get("told"))
	tracker_open = bool(saved.get("tracker_open", true))
	hero_name = str(saved.get("hero_name", ""))
	ending = clampi(int(saved.get("ending", Ending.NONE)), Ending.NONE, Ending.SUNG) as Ending
	started = bool(saved.get("started", false))
	if stage:
		stage.forget()
	_owed = {}
	var saved_owed: Variant = saved.get("owed")
	if saved_owed is Dictionary:
		for path in saved_owed:
			if str(path).begins_with("res://data/items/") and ResourceLoader.exists(str(path)):
				_owed[str(path)] = int(saved_owed[path])
	if saved.is_empty() and SaveGame.has_progress():   # partita di prima della saga: il risveglio è già passato
		started = true
		for objective in _objectives:
			if objective.chapter == 0:
				done.append(objective.id)
	var path := str(saved.get("pinned", "")).simplify_path()
	pinned = load(path) if path.begins_with("res://data/") and ResourceLoader.exists(path) else null
	changed.emit()


func _names(ids: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if ids is Array:
		for id in ids:
			out.append(StringName(str(id)))
	return out
