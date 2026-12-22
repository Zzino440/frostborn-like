class_name Garden
extends HomeWork
## L'orto (docs/gameplay.md → «La casa che lavora»): PLOTS solchi, la casella d'uscita *i* è il solco *i*. Si semina una volta: la
## pianta dà un pezzo ogni EVERY s fino a EACH e poi aspetta; raccogliere non la toglie e non perde il tempo già maturato.

const PLOTS := 4
const EACH := 4              ## pezzi per solco
const EVERY := 3600.0        ## secondi per pezzo

var plants: Array[PlantData] = [null, null, null, null]   ## cosa cresce in ogni solco (null = vuoto)
var since: Array[float] = [0.0, 0.0, 0.0, 0.0]            ## ora della casa da cui matura il prossimo pezzo; 0 = fermo


func most() -> int:
	return PLOTS * EACH


func update() -> void:
	var t := home_now()
	var made := false
	for i in PLOTS:
		var slot := output.inventory.slots[i]
		var room := EACH - slot.quantity if plants[i] else 0
		if room <= 0:
			since[i] = 0.0   # vuoto o pieno: il tempo non si accumula
			continue
		if since[i] <= 0.0:
			since[i] = t
		since[i] = minf(since[i], t)
		var n := clampi(int((t - since[i] + SLACK) / EVERY), 0, room)
		if n > 0:
			slot.item = plants[i].gives
			slot.quantity += n
			since[i] = since[i] + n * EVERY if n < room else 0.0
			made = true
	if made:
		_changed()


## Quanto è cresciuto il solco `i`, da 0 a 1 (anche fra un pezzo e l'altro): la grandezza della pianta.
func grown(i: int) -> float:
	var part := clampf((home_now() - since[i]) / EVERY, 0.0, 1.0) if since[i] > 0.0 else 0.0
	return clampf((output.inventory.slots[i].quantity + part) / EACH, 0.0, 1.0)


func free_plots() -> int:
	return plants.count(null)


## Semina `plant` nel solco `i`, col seme del giocatore. Al posto di un'altra pianta: raccolto e seme vecchi tornano a lui.
## Falso, senza toccare niente, se il seme manca, la pianta è la stessa o quello che torna non ci sta.
func sow(i: int, plant: PlantData, player: Node) -> bool:
	if plant == plants[i] or Supplies.count(plant.seed_item, player) < 1:
		return false
	update()
	var slot := output.inventory.slots[i]
	var back: Dictionary[ItemData, int] = {}
	if plants[i]:
		back[plants[i].seed_item] = 1
	if not slot.is_empty():   # anche il raccolto di una pianta che il gioco non conosce più
		back[slot.item] = slot.quantity
	if not back.is_empty() and not Supplies.has_room(back, player):
		return false
	Supplies.take(plant.seed_item, 1, player)
	for item in back:
		Supplies.give(item, back[item], player)
	slot.clear()
	plants[i] = plant
	since[i] = home_now()
	_changed()
	return true


## «Semina i solchi vuoti»: coi semi che ci sono, alternando le piante. Restituisce quanti ne ha seminati.
func sow_empty(player: Node) -> int:
	var sown := 0
	for i in PLOTS:
		if plants[i]:
			continue
		var choices := PlantData.all().filter(func(plant: PlantData) -> bool: return Supplies.count(plant.seed_item, player) > 0)
		if choices.is_empty():
			break
		choices.sort_custom(func(a: PlantData, b: PlantData) -> bool: return plants.count(a) < plants.count(b))
		sown += int(sow(i, choices[0], player))
	return sown


## Smantellato, rende anche i semi.
func leftovers() -> Dictionary[ItemData, int]:
	return seeds_of(plants.map(func(plant: PlantData) -> String: return String(plant.id) if plant else ""))


## I semi di quei solchi, dagli id salvati (anche di un orto che non si è potuto rimettere).
static func seeds_of(ids: Array) -> Dictionary[ItemData, int]:
	var out: Dictionary[ItemData, int] = {}
	for id: Variant in ids:
		var plant := PlantData.of(str(id))
		if plant:
			out[plant.seed_item] = out.get(plant.seed_item, 0) + 1
	return out


func removal_text() -> String:
	return "Raccogli prima l'orto"


func to_save() -> Dictionary:
	return {"items": output.to_save(), "since": since.duplicate(),
			"plants": plants.map(func(plant: PlantData) -> String: return String(plant.id) if plant else "")}


func load_saved(data: Dictionary) -> void:
	var ids: Array = data.get("plants", [])
	var times: Array = data.get("since", [])
	for i in PLOTS:
		plants[i] = PlantData.of(str(ids[i])) if i < ids.size() else null
		since[i] = float(times[i]) if i < times.size() else 0.0
	if data.get("items") is Array:
		output.load_saved(data["items"])
	update()
	_changed()
