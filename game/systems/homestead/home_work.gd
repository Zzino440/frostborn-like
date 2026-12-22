class_name HomeWork
extends CraftingStation
## Un pezzo della base che lavora da solo (docs/gameplay.md → «La casa che lavora»): l'orto e il capanno del taglialegna. Per il
## recinto, il salvataggio e «Ritira tutto» è una stazione, ma senza ricette né caselle d'ingresso: fa pezzi col tempo che passa,
## fino a un tetto, e poi aspetta. Quello che fa non dà Fama.
## Il tempo è quello delle stazioni più un'ora per ogni uscita (`home_now`). I pezzi si contano quando si guarda (`update`), ogni
## secondo se la base è caricata e al rientro per tutto il tempo passato fuori o a gioco chiuso.
## Gli autoload si chiedono con get_node: le prove caricano queste classi prima che ci siano.

const TRIP := 3600.0         ## secondi di lavoro in più per ogni uscita (Seasons.days: almeno 90 s in zona, o morirci)
const SLACK := 0.001         ## arrotondamento dei secondi


func _init() -> void:
	super()
	counts_as_made = false


func _ready() -> void:
	super()
	if collision_layer != 0:   # non il fantasma della Costruzione
		_timer.start()


## L'ora della casa: non torna mai indietro, perché ora delle stazioni e uscite salgono soltanto.
func home_now() -> float:
	return now() + get_node(^"/root/Seasons").days * TRIP


## Pezzi pronti da ritirare.
func stock() -> int:
	return output.inventory.slots.reduce(func(n: int, slot: Inventory.Slot) -> int: return n + slot.quantity, 0)


## Quanti pezzi tiene al massimo.
func most() -> int:
	return 0


## Il segno «×N» sopra il pezzo: il totale del tipo più numeroso; null finché non è a metà carico.
func ready_slot() -> Inventory.Slot:
	if most() == 0 or stock() * 2 < most():
		return null
	var sums: Dictionary[ItemData, int] = {}
	for slot in output.inventory.slots:
		if slot.item:
			sums[slot.item] = sums.get(slot.item, 0) + slot.quantity
	var best := Inventory.Slot.new()
	for item in sums:
		if sums[item] > best.quantity:
			best.item = item
			best.quantity = sums[item]
	return best
