class_name Inventory
extends Node
## Zaino a caselle (griglia da 5 colonne di docs/ui.md): 15 all'inizio, gli zaini creati lo allargano (grow_to). Gli slot sono stato di gioco, non asset: RefCounted.
## Ogni operazione che cambia il contenuto emette `changed` una volta sola: da lì si aggiorna la UI.

signal changed

class Slot extends RefCounted:
	var item: ItemData
	var quantity := 0

	func is_empty() -> bool:
		return item == null


@export var size := 15

var slots: Array[Slot] = []


func _ready() -> void:
	for i in size:
		slots.append(Slot.new())


## Allarga fino a `count` caselle (zaino usato, salvataggio); mai più piccolo.
func grow_to(count: int) -> void:
	if count <= slots.size():
		return
	for i in count - slots.size():
		slots.append(Slot.new())
	size = slots.size()
	changed.emit()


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
				slot.item = null
	if left != quantity:
		changed.emit()


## Toglie pezzi da caselle precise: indice → quanti (distruggere dallo Zaino). Un solo `changed`.
func remove_at(amounts: Dictionary[int, int]) -> void:
	for index in amounts:
		var slot := slots[index]
		slot.quantity -= mini(amounts[index], slot.quantity)
		if slot.quantity == 0:
			slot.item = null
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
	if a.item == b.item:
		moved = mini(a.quantity, a.item.max_stack - b.quantity)
		b.quantity += moved
		a.quantity -= moved
		if a.quantity == 0:
			a.item = null
	else:
		slots[from] = b
		other.slots[to] = a
	changed.emit()
	if other != self:
		other.changed.emit()
	return moved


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


## Svuota tutto (morte del PG: lo zaino si perde).
func clear() -> void:
	for slot in slots:
		slot.item = null
		slot.quantity = 0
	changed.emit()


func get_item_count(item: ItemData) -> int:
	var count := 0
	for slot in slots:
		if slot.item == item:
			count += slot.quantity
	return count


func has_item(item: ItemData, quantity := 1) -> bool:
	return get_item_count(item) >= quantity
