extends Node
## Le persone che vengono a vivere accanto al fuoco (autoload Folk, docs/folk.md): chi c'è, chi può ancora arrivare e cosa fa
## per te. Ognuna è una PersonData; il corpo nella base lo mette FolkCamp. Tutto va a viaggi, mai a orologio: uscendo da una
## zona (`Seasons.day_passed`) Yrsa cambia la coperta, cesto e rimedi si riempiono se sono vuoti, il filo di Odd si consuma.
## Arrivano una alla volta, tornando alla base: ognuna ha il suo momento.

signal changed
signal arrived(person: PersonData)            ## è appena arrivata: FolkCamp la fa entrare a piedi
signal spoke(person: PersonData, text: String)   ## una riga sopra la testa, quando torni

const DIR := "res://data/folk/"
const HOME := &"place_base"
const SILVER: ItemData = preload("res://data/items/resources/res_silver_barrow.tres")
const IRON: ItemData = preload("res://data/items/resources/res_ingot_iron_base.tres")
const TRADER := &"folk_yrsa"
const HUNTER := &"folk_hallbera"
const SMITH := &"folk_odd"
const HEALER := &"folk_ingunn"
const SHARP := 0.15                           ## danno in più dell'arma affilata, fino alla fine del viaggio
const SHARP_COST := 1                         ## lingotti di ferro
const HELPED := &"forge"                      ## la stazione a cui Odd dà una mano
const ASKED := -2                              ## in `_said`: ha chiesto il suo pezzo
const HELP := 0.75                            ## quota del tempo che le resta
## Quello che Hallbera lascia nel cesto: quante cose diverse, e quante di ognuna.
const BASKET_KINDS := 2
const BASKET := {&"res_meat_wolf": Vector2i(2, 3), &"res_hide_wolf": Vector2i(1, 2), &"res_bone_base": Vector2i(2, 3), &"res_fiber_base": Vector2i(3, 4)}
const BASKET_MOST := 5
const REMEDIES := {&"con_bandage_base": 2}    ## i rimedi di Ingunn: arriva dopo il terzo re, servono i migliori

var trader := Trader.new()
var here: Array[StringName] = []              ## chi è arrivato, nell'ordine
var gifts := {}                               ## id della persona → {ItemData: quanti} da ritirare
var sharp := &""                              ## id dell'arma affilata per questo viaggio
var fresh := false                            ## Yrsa ha roba nuova che non hai ancora guardato

var _people: Array[PersonData] = []
var _said := {}                               ## id → ultima riga detta: mai la stessa due volte di fila
var _last_speaker := &""
var _told: Array[StringName] = []             ## chi ha già detto il nome che gli è tornato (PersonData.found_name)
var _tales := {}                              ## id → quanti dei suoi racconti ha già fatto (PersonData.tales)
var _thanked: Array[StringName] = []          ## chi ha già ringraziato (PersonData.thanks)
var _talked: Array[StringName] = []           ## chi ha già raccontato qualcosa da quando si è a casa


func _ready() -> void:
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_people.append(load(DIR + file))
	_people.sort_custom(func(a: PersonData, b: PersonData) -> bool: return a.order < b.order)
	SaveGame.register_part(&"folk", _save, _load)
	Seasons.day_passed.connect(_on_day_passed)
	GameEvents.place_entered.connect(func(place: PlaceData) -> void:
		_join_player()
		if place.id == HOME:
			_come_home())
	GameEvents.player_respawned.connect(_come_home)
	Hearth.raised.connect(func(_level: int) -> void: _welcome.call_deferred())   # dopo l'annuncio del focolare


# --- chi c'è --------------------------------------------------------------

func people() -> Array[PersonData]:
	return _people


func person(id: StringName) -> PersonData:
	for data in _people:
		if data.id == id:
			return data
	return null


func is_here(id: StringName) -> bool:
	return id in here


## Il suo re è caduto e il fuoco è abbastanza alto da vederlo.
func can_come(data: PersonData) -> bool:
	return Hearth.level >= data.hearth and (data.king == &"" or Progress.has_beaten(data.king))


## Si ricorda il suo nome: chi è arrivato senza lo ritrova quando cade il re che ce l'aveva.
func knows_name(data: PersonData) -> bool:
	return data.named_by == &"" or Progress.has_beaten(data.named_by)


## Come si chiama adesso: «Il taglialegna», poi «Bersi».
func name_of(data: PersonData) -> String:
	return data.display_name if knows_name(data) else data.unnamed


## Per i titoli: «Bersi, il taglialegna».
func full_name(data: PersonData) -> String:
	return "%s, %s" % [data.display_name, data.role] if knows_name(data) else data.unnamed


## Cosa dice appena arrivato. Se il nome gli è già tornato lo dice subito, e non lo ripete più.
func first_words(data: PersonData) -> String:
	if data.found_name != "" and knows_name(data):
		_tell_name(data)
		return data.found_name
	var first := data.unnamed_lines[0] if data.unnamed_lines else data.lines[0]
	return "%s %s" % [first, data.asks] if _lacks_place(data) else first


## Gli serve un pezzo che nella base non c'è ancora.
func _lacks_place(data: PersonData) -> bool:
	return data.asks != "" and not SaveGame.has_built(data.beside)


func _tell_name(data: PersonData) -> void:
	if not data.id in _told:
		_told.append(data.id)
		SaveGame.save_soon()


## Sei tornato: arriva qualcuno di nuovo, o chi c'è ti dice una cosa.
func _come_home() -> void:
	if _welcome() or here.is_empty():
		return
	for id in here:                    # il nome ritrovato viene prima di tutto il resto
		var back := person(id)
		if back.found_name != "" and knows_name(back) and not id in _told:
			_tell_name(back)
			spoke.emit(back, back.found_name)
			return
	var speakers := here.filter(func(id: StringName) -> bool: return id != _last_speaker or here.size() == 1)
	_last_speaker = speakers.pick_random()
	var data := person(_last_speaker)
	spoke.emit(data, line(data))


## Fa arrivare la prossima, se è ora; vero se è arrivata.
func _welcome() -> bool:
	for data in _people:
		if not is_here(data.id) and can_come(data):
			here.append(data.id)
			_settle_in(data.id)
			SaveGame.save_soon()
			arrived.emit(data)
			GameEvents.announced.emit(data.news, data.news_text_named if data.news_text_named != "" and knows_name(data) else data.news_text)
			GameEvents.happened.emit(&"folk", data.id)
			changed.emit()
			return true
	return false


## Il primo giorno ha già qualcosa per te.
func _settle_in(id: StringName) -> void:
	if id == TRADER:
		_restock()
	elif id == SMITH:
		_help_forge()
	else:
		_fill(id)


## Una riga sua, mai quella dell'ultima volta. Finita la saga ti chiama per nome, una volta su due.
func line(data: PersonData) -> String:
	if _lacks_place(data) and int(_said.get(data.id, 0)) != ASKED:   # una volta sì e una no
		_said[data.id] = ASKED
		return data.asks
	var lines := data.lines if knows_name(data) else data.unnamed_lines
	if lines != data.lines and not _lacks_place(data):   # le altre parlano di lavoro già cominciato
		lines = lines + data.lines
	var from := 0
	if Progress.chosen_name != "" and not data.named_lines.is_empty() and randf() < 0.5:
		from = lines.size()
		lines = data.named_lines
	var choices := range(lines.size()).filter(func(i: int) -> bool: return i + from != int(_said.get(data.id, -1)) or lines.size() == 1)
	var picked: int = choices.pick_random()
	_said[data.id] = picked + from
	return lines[picked].replace("%s", Progress.chosen_name)


## Quando ci si parla: a ogni viaggio, una volta sola, un pezzo di quello che si ricorda (resta nel Diario); poi le solite righe.
func talk(data: PersonData) -> String:
	var tale := "" if data.id in _talked or not knows_name(data) else _next_tale(data)
	if tale == "":
		return line(data)
	_talked.append(data.id)
	MessageLog.add(null, data.display_name, tale)
	SaveGame.save_soon()
	return tale


func _next_tale(data: PersonData) -> String:
	if data.missed and Saga.tally(&"smith", data.missed) > 0 and not data.id in _thanked:
		_thanked.append(data.id)
		return data.thanks
	var told: int = _tales.get(data.id, 0)
	if told >= data.tales.size():
		return ""
	_tales[data.id] = told + 1
	return data.tales[told]


## Ha qualcosa da darti: il segno sopra la testa.
func has_news(id: StringName) -> bool:
	match id:
		TRADER:
			return fresh
		SMITH:
			return sharp == &"" and can_sharpen(_player()) == ""
	return not gifts.get(id, {}).is_empty()


# --- ogni viaggio ---------------------------------------------------------

func _on_day_passed(_day: int) -> void:
	_talked.clear()
	for id: StringName in here:
		if id == TRADER:
			_restock()
		elif id != SMITH:
			_fill(id)
	if sharp != &"":
		sharp = &""
		GameEvents.notice.emit(person(SMITH).service_icon, "Filo consumato", "La tua arma non è più affilata: Odd può rifare il filo, alla base")
		_refresh_stats()
	SaveGame.save_soon()
	changed.emit()


## Cesto e rimedi si riempiono solo se li hai svuotati: niente va perso e niente si accumula.
func _fill(id: StringName) -> void:
	if not gifts.get(id, {}).is_empty():
		return
	var gift := {}
	if id == HEALER:
		for remedy: StringName in REMEDIES:
			gift[Catalog.item(remedy)] = REMEDIES[remedy]
	elif id == HUNTER:
		var kinds := BASKET.keys()
		kinds.shuffle()
		var left := BASKET_MOST
		for kind: StringName in kinds.slice(0, BASKET_KINDS):
			var quantity := mini(randi_range(BASKET[kind].x, BASKET[kind].y), left)
			gift[Catalog.item(kind)] = quantity
			left -= quantity
	gifts[id] = gift


## Prende dal cesto (o i rimedi) quello che ci sta nello zaino; il resto aspetta lì.
func take_gift(id: StringName, player: Node) -> void:
	var gift: Dictionary = gifts.get(id, {})
	for item: ItemData in gift.keys():
		var left: int = player.inventory.add_item(item, gift[item])
		if left < gift[item]:
			GameEvents.notice.emit(item.icon, "Da %s" % name_of(person(id)), "%s ×%d" % [item.display_name, gift[item] - left])
			GameEvents.happened.emit(&"gift", id)
		if left > 0:
			gift[item] = left
		else:
			gift.erase(item)
	SaveGame.save_soon()
	changed.emit()


# --- Yrsa -----------------------------------------------------------------

func _restock() -> void:
	trader.restock(Progress.kings.size(), _needed())
	fresh = true


## Quello che il giocatore sta mettendo insieme: il pezzo segnato e il prossimo gradino del focolare.
func _needed() -> Dictionary:
	var out := {}
	var costs: Array = [Hearth.next().cost] if Hearth.next() else []
	if Saga.pinned is RecipeData:
		costs.append(Saga.pinned.ingredients)
	elif Saga.pinned:
		costs.append(Saga.pinned.cost)
	for cost: Dictionary in costs:
		for item: ItemData in cost:
			out[item.id] = true
	return out


func seen_offers() -> void:
	if fresh:
		fresh = false
		SaveGame.save_soon()
		changed.emit()


func silver(player: Node) -> int:
	return Supplies.count(SILVER, player)


## "" = si può comprare, altrimenti perché no.
func why_not_buy(offer: Dictionary, player: Node) -> String:
	if offer.sold:
		return "Preso"
	if silver(player) < Trader.price(offer):
		return "Poco argento"
	return "" if player.inventory.can_add(offer.item, offer.quantity) else "Zaino pieno"


func buy(offer: Dictionary, player: Node) -> bool:
	if why_not_buy(offer, player) != "":
		return false
	offer.sold = true
	Supplies.take(SILVER, Trader.price(offer), player)
	player.inventory.add_item(offer.item, offer.quantity)
	_traded(offer.item, "Comprato", offer.quantity)
	return true


## "" = si può vendere un mucchio, altrimenti perché no.
func why_not_sell(want: Dictionary, player: Node) -> String:
	if want.left <= 0:
		return "Basta così"
	if Supplies.count(want.item, player) < want.quantity:
		return "Te ne mancano %d" % (want.quantity - Supplies.count(want.item, player))
	return ""


func sell(want: Dictionary, player: Node) -> bool:
	if why_not_sell(want, player) != "":
		return false
	want.left -= 1
	Supplies.take(want.item, want.quantity, player)
	var left := Supplies.give(SILVER, Trader.pays(want), player)   # zaino pieno: nei bauli
	if left > 0:
		DeathSacks.spill(player, SILVER, left)
	_traded(SILVER, "Venduto", Trader.pays(want))
	return true


func _traded(item: ItemData, what: String, quantity: int) -> void:
	GameEvents.notice.emit(item.icon, what, "%s ×%d" % [item.display_name, quantity])
	GameEvents.happened.emit(&"traded", item.id)
	SaveGame.save_soon()
	changed.emit()


# --- Odd ------------------------------------------------------------------

## "" = si può affilare quello che si ha in mano, altrimenti perché no.
func can_sharpen(player: Node) -> String:
	if not player or not player.held or not player.held.attack:
		return "Tieni in mano un'arma"
	if player.held.id == sharp:
		return "È già affilata"
	return "" if Supplies.count(IRON, player) >= SHARP_COST else "Serve un lingotto di ferro"


## L'arma in mano fa più male fino alla fine del prossimo viaggio. Un'arma alla volta.
func sharpen(player: Node) -> bool:
	if can_sharpen(player) != "":
		return false
	Supplies.take(IRON, SHARP_COST, player)
	sharp = player.held.id
	_join_player()
	_refresh_stats()
	GameEvents.happened.emit(&"sharpened", sharp)
	SaveGame.save_soon()
	changed.emit()
	return true


## Il filo conta solo con quell'arma in mano.
func _edge(stat: StatModifier.Stat) -> float:
	var player := _player()
	return SHARP if stat == StatModifier.Stat.WEAPON_DAMAGE and sharp != &"" and player and player.held and player.held.id == sharp else 0.0


func _join_player() -> void:
	var player := _player()
	if player and not player.held_changed.is_connected(_on_held):
		player.stats.add_source(&"folk", _edge)
		player.held_changed.connect(_on_held)


func _on_held(_item: ItemData) -> void:
	if sharp != &"":
		_refresh_stats()


func _refresh_stats() -> void:
	var player := _player()
	if player:
		player.stats.refresh()


func _help_forge() -> void:
	CraftingStation.helped[HELPED] = HELP


func _player() -> Node:
	return get_tree().get_first_node_in_group(&"player")


# --- salvataggio ----------------------------------------------------------

func _save() -> Dictionary:
	var kept := {}
	for id: StringName in gifts:
		kept[String(id)] = {}
		for item: ItemData in gifts[id]:
			kept[String(id)][String(item.id)] = gifts[id][item]
	return {"here": here.map(func(id: StringName) -> String: return String(id)), "gifts": kept, "sharp": String(sharp),
			"fresh": fresh, "trader": trader.to_save(), "said": _said.duplicate(),
			"told": _told.map(func(id: StringName) -> String: return String(id)), "tales": _tales.duplicate(),
			"thanked": _thanked.map(func(id: StringName) -> String: return String(id))}


func _load(saved: Dictionary) -> void:
	here.clear()
	gifts.clear()
	for id: Variant in saved.get("here", []):
		if person(StringName(str(id))) and not is_here(StringName(str(id))):
			here.append(StringName(str(id)))
	var kept: Variant = saved.get("gifts", {})
	for id: String in kept if kept is Dictionary else {}:
		var gift := {}
		for item_id: String in kept[id]:
			var item := Catalog.item(StringName(item_id))
			if item:
				gift[item] = maxi(int(kept[id][item_id]), 1)
		gifts[StringName(id)] = gift
	sharp = StringName(str(saved.get("sharp", "")))
	fresh = bool(saved.get("fresh", false))
	_told.clear()
	for id: Variant in saved.get("told", []):
		_told.append(StringName(str(id)))
	_tales = {}
	for id: String in saved.get("tales", {}):
		_tales[StringName(id)] = int(saved["tales"][id])
	_thanked.clear()
	for id: Variant in saved.get("thanked", []):
		_thanked.append(StringName(str(id)))
	_talked.clear()
	_said = {}
	for id: String in saved.get("said", {}):
		_said[StringName(id)] = int(saved["said"][id])
	trader.load_saved(saved.get("trader", {}))
	CraftingStation.helped.erase(HELPED)
	if is_here(SMITH):
		_help_forge()
	changed.emit()
