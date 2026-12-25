class_name Equipment
extends Node
## Cosa indossa il personaggio: un oggetto per slot del corpo (ItemData.Slot), niente strati.
## Somma le statistiche dei pezzi indossati; chi le usa (vita, UI) ascolta `changed`.
## I colpi presi li consumano, uno per volta (docs/balance.md → «I vestiti si consumano»): un pezzo non sparisce mai, a zero è
## logoro e dà la metà finché non si ripara a casa (Mending).
## Non tocca lo zaino né il modello: lo fa il Player (player.gd → wear_item / unwear).

signal changed

const WORN_OUT := 0.5                  ## quota di statistiche e Forza di un pezzo logoro
## Dove arrivano i colpi: su sei, due al torso e uno a testa al resto. Non si tira a sorte ogni volta: il giro si mescola e si
## finisce prima di cominciarne un altro, così nessun pezzo ne prende cinque di fila.
const HITS := [ItemData.Slot.CHEST, ItemData.Slot.CHEST, ItemData.Slot.HEAD, ItemData.Slot.HANDS, ItemData.Slot.LEGS, ItemData.Slot.FEET]

var worn: Dictionary[int, ItemData] = {}   ## ItemData.Slot → oggetto indossato
var wear: Dictionary[int, float] = {}      ## ItemData.Slot → usi già consumati di quel pezzo (come Inventory.Slot.wear)

var _hits: Array = []                  ## quello che resta del giro in corso


func get_item(slot: ItemData.Slot) -> ItemData:
	return worn.get(slot)


## Mette `item` nello slot (null = lo svuota), già consumato di `used` usi.
func set_item(slot: ItemData.Slot, item: ItemData, used := 0.0) -> void:
	if item:
		worn[slot] = item
		wear[slot] = minf(used, item.durability)
	else:
		worn.erase(slot)
		wear.erase(slot)
	changed.emit()


## Lo slot dove arriva il prossimo colpo preso (può essere vuoto).
func next_hit() -> ItemData.Slot:
	if _hits.is_empty():
		_hits = HITS.duplicate()
		_hits.shuffle()
	return _hits.pop_back()


## Consuma il pezzo di quello slot; diventato logoro, le statistiche cambiano.
func use_up(slot: ItemData.Slot, uses: float) -> void:
	wear[slot] = minf(wear[slot] + uses, worn[slot].durability)
	if is_worn_out(slot):
		changed.emit()


## Quota di vita rimasta (1 = nuovo, slot vuoto, o pezzo che non si consuma).
func condition(slot: ItemData.Slot) -> float:
	var item := get_item(slot)
	return 1.0 - wear[slot] / item.durability if item and item.wears_out() else 1.0


func is_worn_out(slot: ItemData.Slot) -> bool:
	return condition(slot) <= 0.0


## Quanto dà adesso quel pezzo di quello che c'è scritto: tutto, o WORN_OUT.
func share(slot: ItemData.Slot) -> float:
	return WORN_OUT if is_worn_out(slot) else 1.0


## Somma dei modificatori di tutti i pezzi indossati per quella statistica.
func get_stat(stat: StatModifier.Stat) -> float:
	var total := 0.0
	for slot: ItemData.Slot in worn:
		for modifier in worn[slot].modifiers:
			if modifier.stat == stat:
				total += modifier.value * share(slot)
	return total


## La Forza che danno i pezzi indossati (Player.power).
func power() -> int:
	var total := 0
	for slot: ItemData.Slot in worn:
		total += roundi(worn[slot].power * share(slot))
	return total
