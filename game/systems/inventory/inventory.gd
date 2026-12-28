class_name Inventory
extends Node
## Zaino a caselle (griglia da 5 colonne di docs/ui.md): 15 senza niente sulla schiena, di più con uno zaino addosso (resize). Gli slot sono stato di gioco, non asset: RefCounted.
## Ogni operazione che cambia il contenuto emette `changed` una volta sola: da lì si aggiorna la UI.

signal changed

class Slot extends RefCounted:
	var item: ItemData
	var quantity := 0
	var wear := 0.0                        ## usi già consumati di un attrezzo, un'arma o un vestito (ItemData.durability); 0 = nuovo

	func is_empty() -> bool:
		return item == null

	## Quota di vita rimasta (1 = nuovo, o oggetto che non si consuma).
	func condition() -> float:
		return clampf(1.0 - wear / item.durability, 0.0, 1.0) if item and item.wears_out() else 1.0

	func clear() -> void:
		item = null
		quantity = 0
		wear = 0.0

	## Voce del salvataggio: null, [path, quantità] o, se usato, [path, quantità, usura] (SaveGame).
	func to_save() -> Variant:
		if item == null:
			return null
		return [item.resource_path, quantity] if wear <= 0.0 else [item.resource_path, quantity, snappedf(wear, 0.01)]


@export var size := 15

var slots: Array[Slot] = []


func _ready() -> void:
	for i in size:
		slots.append(Slot.new())


## Allarga fino a `count` caselle (salvataggio, contenitori); mai più piccolo.
func grow_to(count: int) -> void:
	if count <= slots.size():
		return
	for i in count - slots.size():
		slots.append(Slot.new())
	size = slots.size()
	changed.emit()


## Porta le caselle a `count` (zaino indossato o tolto). Le cose delle ultime passano nelle prime libere; se non ci stanno tutte non
## cambia niente e risponde falso.
func resize(count: int) -> bool:
	if used() > count:
		return false
	if count >= slots.size():
		grow_to(count)
		return true
	for i in range(count, slots.size()):
		if not slots[i].is_empty():
			slots[slots.find_custom(func(slot: Slot) -> bool: return slot.is_empty())] = slots[i]
	slots.resize(count)
	size = count
	changed.emit()
	return true


## Quante caselle hanno qualcosa dentro.
func used() -> int:
	return slots.reduce(func(sum: int, slot: Slot) -> int: return sum + int(not slot.is_empty()), 0)


## Aggiunge e restituisce quanti non ci stanno (0 = tutti dentro).
## Prima riempie le pile già aperte, poi gli slot vuoti.
func add_item(item: ItemData, quantity := 1) -> int:
	var left := quantity
	for slot in slots:
		if left == 0:
			break
		if slot.item == item and slot.quantity < item.max_stack:
			var moved := mini(left, item.max_stack - slot.quantity)
			slot.quantity += moved
			left -= moved
	for slot in slots:
		if left == 0:
			break
		if slot.is_empty():
			var moved := mini(left, item.max_stack)
			slot.item = item
			slot.quantity = moved
			left -= moved
	if left != quantity:
		changed.emit()
	return left


## Toglie fino a `quantity` pezzi; se ce ne sono meno li toglie tutti.
func remove_item(item: ItemData, quantity := 1) -> void:
	var left := quantity
	for slot in slots:
		if left == 0:
			break
		if slot.item == item:
			var moved := mini(left, slot.quantity)
			slot.quantity -= moved
			left -= moved
			if slot.quantity == 0:
				slot.clear()
	if left != quantity:
		changed.emit()


## Mette qui il contenuto di una casella di un altro contenitore, con la sua usura: restituisce quanti pezzi sono entrati.
## Un oggetto usato non si impila: gli serve una casella vuota.
func add_from(source: Slot) -> int:
	if source.is_empty():
		return 0
	if source.wear <= 0.0:
		return source.quantity - add_item(source.item, source.quantity)
	return source.quantity if add_worn(source.item, source.wear) else 0


## Mette un pezzo già usato in una casella vuota (l'arma che torna dalla mano). false = zaino pieno.
func add_worn(item: ItemData, wear: float) -> bool:
	if wear <= 0.0:
		return add_item(item) == 0
	for slot in slots:
		if slot.is_empty():
			slot.item = item
			slot.quantity = 1
			slot.wear = wear
			changed.emit()
			return true
	return false


## Toglie un pezzo di `item`, il più consumato (si finisce quello prima di cominciarne uno nuovo): restituisce la sua usura,
## -1 se non c'è.
func take_worn(item: ItemData) -> float:
	var slot := most_worn(item)
	if slot == null:
		return -1.0
	var wear := slot.wear
	slot.quantity -= 1
	if slot.quantity == 0:
		slot.clear()
	changed.emit()
	return wear


## La casella con il pezzo più intero di `item` (null = non c'è): il vestito che si mette addosso.
func least_worn(item: ItemData) -> Slot:
	var best: Slot
	for slot in slots:
		if slot.item == item and (best == null or slot.wear < best.wear):
			best = slot
	return best


## La casella con il pezzo più consumato di `item` (null = non c'è).
func most_worn(item: ItemData) -> Slot:
	var best: Slot
	for slot in slots:
		if slot.item == item and (best == null or slot.wear > best.wear):
			best = slot
	return best


## Toglie `count` pezzi dalla casella `index`.
func remove_from(index: int, count: int) -> void:
	var amounts: Dictionary[int, int] = {index: count}
	remove_at(amounts)


## Toglie pezzi da caselle precise: indice → quanti (distruggere dallo Zaino). Un solo `changed`.
func remove_at(amounts: Dictionary[int, int]) -> void:
	for index in amounts:
		var slot := slots[index]
		slot.quantity -= mini(amounts[index], slot.quantity)
		if slot.quantity == 0:
			slot.clear()
	if not amounts.is_empty():
		changed.emit()


## Sposta lo slot `from` su `to`: stesso oggetto = unisce le pile finché c'è posto, altrimenti scambia.
func move(from: int, to: int) -> void:
	move_to(from, self, to)


## Sposta la casella `from` sulla casella `to` di `other` (anche questo stesso inventario): vuota = ci va tutta,
## stesso oggetto = unisce le pile finché c'è posto, altro oggetto = scambia. Restituisce quanti pezzi sono passati.
func move_to(from: int, other: Inventory, to: int) -> int:
	if other == self and from == to:
		return 0
	var a := slots[from]
	var b := other.slots[to]
	if a.is_empty():
		return 0
	var moved := a.quantity
	if a.item == b.item and a.item.max_stack > 1:   # attrezzi e armi non si impilano: si scambiano, con la loro usura
		moved = mini(a.quantity, a.item.max_stack - b.quantity)
		b.quantity += moved
		a.quantity -= moved
		if a.quantity == 0:
			a.clear()
	else:
		slots[from] = b
		other.slots[to] = a
	changed.emit()
	if other != self:
		other.changed.emit()
	return moved


## Riordina: unisce le pile aperte e avvicina le cose dello stesso genere (armi, attrezzi, vestiti, cibo e cure, da piazzare,
## materiali), le più rare davanti; le caselle vuote vanno in fondo.
func sort() -> void:
	var piles: Dictionary[ItemData, int] = {}
	var sorted: Array[Slot] = []
	for slot in slots:
		if slot.item and slot.item.max_stack > 1:
			piles[slot.item] = piles.get(slot.item, 0) + slot.quantity
		elif slot.item:
			sorted.append(slot)
	for item in piles:
		var left := piles[item]
		while left > 0:
			var pile := Slot.new()
			pile.item = item
			pile.quantity = mini(left, item.max_stack)
			left -= pile.quantity
			sorted.append(pile)
	sorted.sort_custom(func(a: Slot, b: Slot) -> bool: return _sort_key(a) < _sort_key(b))
	while sorted.size() < slots.size():
		sorted.append(Slot.new())
	slots = sorted
	changed.emit()


static func _sort_key(slot: Slot) -> Array:
	var item := slot.item
	var group := 5
	if item.can_equip():
		group = 0
	elif item.kind == ItemData.Kind.TOOL:
		group = 1
	elif item.can_wear():
		group = 2
	elif item.can_use():
		group = 3
	elif item.is_furniture():
		group = 4
	return [group, -item.rarity, item.display_name, -slot.quantity, slot.wear]


## Divide a metà la pila `index` nella prima casella vuota: restituisce quella casella, -1 se non si può (un pezzo solo, zaino pieno).
func split(index: int) -> int:
	var free := slots.find_custom(func(slot: Slot) -> bool: return slot.is_empty())
	if free < 0 or slots[index].quantity < 2:
		return -1
	var half := floori(slots[index].quantity / 2.0)
	slots[free].item = slots[index].item
	slots[free].quantity = half
	slots[index].quantity -= half
	changed.emit()
	return free


## true se `quantity` pezzi di `item` ci starebbero, senza cambiare nulla. `freed` = pezzi che verrebbero tolti
## prima (es. gli ingredienti di una ricetta), tolti nello stesso ordine di remove_item: le caselle che svuotano contano.
func can_add(item: ItemData, quantity: int, freed: Dictionary[ItemData, int] = {}) -> bool:
	var to_free := freed.duplicate()
	var room := 0
	for slot in slots:
		var left := slot.quantity
		if slot.item and to_free.get(slot.item, 0) > 0:
			var moved := mini(left, to_free[slot.item])
			to_free[slot.item] -= moved
			left -= moved
		if left == 0:
			room += item.max_stack
		elif slot.item == item:
			room += item.max_stack - left
	return room >= quantity


## true se ci starebbero tutti insieme (oggetto → quantità): con un can_add a testa due oggetti conterebbero la stessa
## casella vuota.
func can_add_all(items: Dictionary) -> bool:
	var empty := slots.filter(func(slot: Slot) -> bool: return slot.is_empty()).size()
	for item: ItemData in items:
		var left: int = items[item]
		for slot in slots:
			if slot.item == item:
				left -= item.max_stack - slot.quantity
		if left > 0:
			empty -= ceili(float(left) / item.max_stack)
	return empty >= 0


## Svuota tutto (morte del PG: lo zaino si perde).
func clear() -> void:
	for slot in slots:
		slot.clear()
	changed.emit()


func get_item_count(item: ItemData) -> int:
	var count := 0
	for slot in slots:
		if slot.item == item:
			count += slot.quantity
	return count


func has_item(item: ItemData, quantity := 1) -> bool:
	return get_item_count(item) >= quantity
