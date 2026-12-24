class_name CraftingStation
extends StaticBody3D
## Stazione di lavoro della base (banco, fucina: docs/gameplay.md → «Stazioni e metallo»). È un pezzo del recinto
## (BuildPieceData.Kind.STATION) e sta nel gruppo dei contenitori: il PG la apre col pulsante contestuale come un
## baule, e l'HUD apre il pannello della stazione (game/ui/station/).
## Caselle: il materiale sopra, sotto la legna (`fuel`) o il secondo ingrediente della ricetta (i cristalli dell'acciaio); la ricetta
## è quella che vuole tutti e due, così lo stesso lingotto con la legna fa chiodi e coi cristalli acciaio. Una ricetta sopra il
## livello di Fama del giocatore non prende materiale. Lavora da sola a tempo assoluto (ora d'inizio salvata), anche
## con la base non caricata, un prodotto ogni `craft_time` s, finché bastano gli ingredienti e l'uscita ha posto.
## Gli ingredienti si consumano a prodotto finito. Ferma (manca qualcosa, uscita piena) non accumula tempo.
## Nessun _process: i pezzi pronti si contano quando si guarda (`update`) e con un Timer da 1 s mentre lavora.

signal changed
signal finished   ## si è fermata con qualcosa di nuovo nell'uscita (mai per quello che ha finito a base scarica)
signal produced   ## uno o più prodotti sono passati nell'uscita (suono «pronto» della fucina)

const ON_MAP := preload("res://data/map_icons/map_icon_station.tres")
const SIGN := "res://game/systems/crafting/station_sign.tscn"   ## il segno sopra: quanto c'è da ritirare

## Solo per le prove: secondi aggiunti all'orologio (avanzare il tempo senza aspettare).
static var clock_offset := 0.0
## Quota del tempo delle ricette (runa Kenaz, dono del Fabbro): la scrive Progress. 1 = tempo pieno.
static var pace := 1.0
## Chi dà una mano a una stazione (Odd alla fucina, docs/folk.md): id della stazione → quota del tempo.
static var helped := {}

@export var station := &""              ## id della stazione (RecipeData.station; sblocca le ricette del Crafting che la chiedono)
@export var title := ""                 ## titolo del pannello
@export var material_label := ""       ## scritta della casella del materiale; vuota = «Minerale» con la legna, «Materiale» senza
@export var recipes: Array[RecipeData] = []   ## cosa fa; quelle di data/recipes/ con questa `station` si aggiungono da sole
@export var fuel: ItemData              ## combustibile della casella di sotto (fucina: legno); null = niente
@export var slot_cap := 20              ## pezzi al massimo nella casella del materiale e in quella della legna
@export var big_cap := 0                ## come `slot_cap`, dal focolare 4 (banco e telaio: docs/balance.md → «Stazioni a gioco chiuso»); 0 = non cresce
@export var output_size := 1            ## caselle d'uscita
@export var map_icon: MapIconData       ## sulla minimappa; null = il martello di tutte
@export var kneel := false               ## roba bassa (orto): il PG si china ad aprirla invece di stare in piedi al piano
@export var work_sounds: Array[AudioStream] = []   ## lavoro mentre la stazione produce, a pannello aperto: uno per attrezzo, a giro (vuoto = niente)
@export var work_beat := Vector2(1.0, 1.3)   ## secondi a caso fra due colpi dello stesso attrezzo

var material := Inventory.Slot.new()    ## casella di sopra
var fuel_slot := Inventory.Slot.new()   ## casella di sotto: legna o secondo ingrediente
var started_at := 0.0                   ## ora (unix, s) d'inizio del prodotto in corso; 0 = ferma
var output: LootContainer
var last: RecipeData                    ## ultima ricetta fatta: «Rimetti al lavoro» la riprende (Supplies.restart_all); si salva
var counts_as_made := true             ## ritirare vale come averlo fatto (Fama, prime volte, saga); no per quello che fanno gli altri (HomeWork)
var _timer := Timer.new()
var _watched := false                   ## dal fotogramma dopo il caricamento: quello che finisce, finisce davanti al giocatore

const BIG_FROM := 4          ## gradino del focolare da cui vale `big_cap`

static var _seen := 0.0      ## ultima ora data da now()
static var _seen_at := 0     ## quando (ms dall'avvio)
static var _shift := 0.0     ## quanto l'orologio del telefono è stato spostato indietro (s)


## L'ora delle stazioni: quella del telefono, che però non torna mai indietro. Se l'orologio viene spostato indietro lo scarto
## finisce in `_shift` e il lavoro già fatto resta; in avanti si lascia fare (docs/balance.md → «Stazioni a gioco chiuso»).
static func now() -> float:
	var ticks := Time.get_ticks_msec()
	var t := Time.get_unix_time_from_system() + clock_offset + _shift
	var back := _seen + (ticks - _seen_at) / 1000.0 - t
	if back > 1.0:           # meno è solo l'arrotondamento fra i due orologi
		_shift += back
		t += back
	_seen = maxf(t, _seen)
	_seen_at = ticks
	return _seen


## L'ora sta nel salvataggio (parte `clock`, la registra SaveGame): l'orologio può essere spostato anche a gioco chiuso.
static func save_clock() -> Dictionary:
	return {"seen": now(), "shift": _shift}


static func load_clock(state: Dictionary) -> void:
	_seen = float(state.get("seen", 0.0))
	_seen_at = Time.get_ticks_msec()
	_shift = float(state.get("shift", 0.0))


func _init() -> void:
	output = LootContainer.new()
	output.map_icon = map_icon if map_icon else ON_MAP
	output.keep = true
	add_child(output)
	_timer.wait_time = 1.0
	_timer.timeout.connect(update)
	add_child(_timer)


func _ready() -> void:
	recipes = recipes.duplicate()
	for recipe in RecipeBook.of_station(station):   # una ricetta nuova basta metterla in data/recipes/
		if not recipe in recipes:
			recipes.append(recipe)
	output.inventory.size = output_size
	output.inventory.slots.resize(output_size)   # le caselle le crea già il _ready dell'inventario (figlio): 12 di base
	output.changed.connect(_on_output_changed)
	if collision_layer != 0:           # il fantasma della Costruzione ha layer 0: non si apre
		add_to_group(LootContainer.GROUP)
		add_child(load(SIGN).instantiate())
		set.call_deferred(&"_watched", true)   # dopo load_saved, che conta il lavoro fatto a base scarica
	update()


## Ingrediente della casella di sotto: il combustibile della stazione o, se la ricetta non lo vuole, il suo secondo ingrediente;
## null = la ricetta ha solo il materiale.
func below(r: RecipeData) -> ItemData:
	if fuel and r.ingredients.has(fuel):
		return fuel
	return r.ingredients.keys()[1] if r.ingredients.size() > 1 else null


## Materiale della casella di sopra.
func above(r: RecipeData) -> ItemData:
	var other := below(r)
	for item in r.ingredients:
		if item != other:
			return item
	return null


## Il livello di Fama del giocatore basta (RecipeData.level).
func is_open(r: RecipeData) -> bool:
	return not is_inside_tree() or r.level <= get_node(^"/root/Progress").level


## La prima ricetta aperta per quel materiale (null = la stazione non lo lavora, o non ancora).
func recipe_for(item: ItemData) -> RecipeData:
	for r in recipes:
		if item != null and above(r) == item and is_open(r):
			return r
	return null


## Ricetta in uso: quella che vuole il materiale di sopra e quello che c'è sotto; con sotto vuoto, la prima del materiale.
func recipe() -> RecipeData:
	var first: RecipeData = null
	for r in recipes:
		if material.item != null and above(r) == material.item:
			if below(r) == fuel_slot.item:
				return r
			if first == null:
				first = r
	return first


## Cosa può andare sotto a quel materiale (nelle ricette aperte).
func pairs(item: ItemData) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for r in recipes:
		if above(r) == item and is_open(r) and below(r) and not below(r) in out:
			out.append(below(r))
	return out


## Casella che prende l'oggetto: material o fuel_slot; null = la stazione non lo vuole.
func slot_for(item: ItemData) -> Inventory.Slot:
	if recipe_for(item):
		return material
	return fuel_slot if item != null and recipes.any(func(r: RecipeData) -> bool: return below(r) == item and is_open(r)) else null


## Pezzi che stanno in una casella, col focolare di adesso.
func cap() -> int:
	if big_cap > slot_cap and is_inside_tree() and get_node(^"/root/Hearth").level >= BIG_FROM:
		return big_cap
	return slot_cap


## Mette fino a `quantity` pezzi nella casella giusta: restituisce quanti ne sono entrati.
func put(item: ItemData, quantity: int) -> int:
	var slot := slot_for(item)
	if slot == null or (slot.item != null and slot.item != item):
		return 0
	var moved := mini(quantity, cap() - slot.quantity)
	if moved <= 0:
		return 0
	slot.item = item
	slot.quantity += moved
	update()
	_changed()
	return moved


## Riporta nello zaino la casella (material o fuel_slot), e nei bauli di `player` quello che non ci sta: restituisce quanti
## pezzi sono usciti.
func take_back(slot: Inventory.Slot, inventory: Inventory, player: Node = null) -> int:
	if slot.is_empty():
		return 0
	var left := inventory.add_item(slot.item, slot.quantity)
	if left > 0 and player:
		left = Supplies.store(slot.item, left, player)
	var moved := slot.quantity - left
	slot.quantity -= moved
	if slot.quantity == 0:
		slot.item = null
	if moved > 0:
		update()
		_changed()
	return moved


## Quanti prodotti si fanno con quello che c'è nelle caselle (0 = manca qualcosa).
func batches() -> int:
	var r := recipe()
	if r == null:
		return 0
	var n := material.quantity / r.ingredients[material.item]
	var other := below(r)
	if other:
		n = mini(n, fuel_slot.quantity / r.ingredients[other] if fuel_slot.item == other else 0)
	return n


## C'è posto nell'uscita per il prossimo prodotto.
func has_room() -> bool:
	var r := recipe()
	return r != null and output.inventory.can_add(r.result, r.result_quantity)


## Quota del tempo delle ricette in quella stazione: rune, doni e chi le dà una mano.
static func pace_of(id: StringName) -> float:
	return pace * float(helped.get(id, 1.0))


## Secondi per il prossimo prodotto, con rune e doni.
func work_time() -> float:
	return recipe().craft_time * pace_of(station) if recipe() else 0.0


func can_work() -> bool:
	return batches() > 0 and has_room()


func is_working() -> bool:
	return started_at > 0.0


## Conta i prodotti finiti dall'ora d'inizio e li sposta nell'uscita. Ferma = started_at a 0 (niente tempo accumulato).
func update() -> void:
	var was := started_at
	var made := false
	if can_work():
		last = recipe()
	var t := now()
	if started_at > 0.0:
		started_at = minf(started_at, t)   # salvato da una versione che non si accorgeva dell'orologio spostato indietro
		while can_work() and t >= started_at + work_time():
			var r := recipe()
			var spent := work_time()
			for item in r.ingredients:
				var slot := material if item == material.item else fuel_slot
				slot.quantity -= r.ingredients[item]
				if slot.quantity == 0:
					slot.item = null
			started_at += spent          # il prossimo parte quando è finito questo
			output.inventory.add_item(r.result, r.result_quantity)
			made = true
	if not can_work():
		started_at = 0.0
	elif started_at == 0.0:
		started_at = t
	if is_inside_tree():
		if is_working():
			if _timer.is_stopped():
				_timer.start()
		else:
			_timer.stop()
	if made:
		produced.emit()
	if made or (was > 0.0) != is_working():
		_changed()
	if made and _watched and not is_working():
		var slot := ready_slot()
		finished.emit()
		GameEvents.station_ready.emit(self, slot.item, slot.quantity)


## La prima casella dell'uscita con qualcosa da ritirare; null = niente di pronto.
func ready_slot() -> Inventory.Slot:
	for slot in output.inventory.slots:
		if not slot.is_empty():
			return slot
	return null


## Avanzamento del prodotto in corso (0–1); 0 da ferma.
func progress() -> float:
	if not is_working():
		return 0.0
	return clampf((now() - started_at) / work_time(), 0.0, 1.0)


func is_idle() -> bool:
	return material.is_empty() and fuel_slot.is_empty() and output.is_empty()


## Perché non si smantella finché non è vuota (`is_idle`).
func removal_text() -> String:
	return "Svuota la stazione"


## Cosa torna smantellandola, oltre al suo costo (i semi dell'orto).
func leftovers() -> Dictionary[ItemData, int]:
	return {}


## Stato per il salvataggio (in `base.pieces[].data`): caselle [percorso, quantità], ora d'inizio, uscita.
func to_save() -> Dictionary:
	return {"material": _slot_save(material), "fuel": _slot_save(fuel_slot), "started_at": started_at,
			"items": output.to_save(), "last": last.resource_path if last else ""}


func load_saved(data: Dictionary) -> void:
	material = _slot_load(data.get("material"))
	fuel_slot = _slot_load(data.get("fuel"))
	var last_path := str(data.get("last", "")).simplify_path()
	last = load(last_path) as RecipeData if last_path.begins_with("res://data/") and ResourceLoader.exists(last_path) else null
	# Salvataggi con la coda di prima (fusioni pagate subito): gli ingredienti tornano nelle caselle.
	for p in data.get("queue", []):
		var path := str(p).simplify_path()
		var r := load(path) as RecipeData if path.begins_with("res://data/") and ResourceLoader.exists(path) else null
		if r:
			for item in r.ingredients:
				var slot := slot_for(item)
				if slot and (slot.item == null or slot.item == item):
					slot.item = item
					slot.quantity += r.ingredients[item]
	started_at = float(data.get("started_at", 0.0)) if data.has("material") else 0.0
	if data.get("items") is Array:
		output.load_saved(data["items"])
	update()
	_changed()


func _on_output_changed() -> void:
	update()   # ritirato: c'è di nuovo posto
	_changed()


static func _slot_save(slot: Inventory.Slot) -> Variant:
	return null if slot.is_empty() else [slot.item.resource_path, slot.quantity]


static func _slot_load(saved: Variant) -> Inventory.Slot:
	var slot := Inventory.Slot.new()
	if saved is Array and saved.size() == 2:
		var p := str(saved[0]).simplify_path()
		slot.item = load(p) as ItemData if p.begins_with("res://data/") and ResourceLoader.exists(p) else null
		slot.quantity = int(saved[1]) if slot.item else 0
	return slot


func _changed() -> void:
	changed.emit()
