class_name LootContainer
extends Node
## Contenitore di bottino (cadavere di un nemico ora, casse delle zone dopo): un piccolo Inventory figlio del corpo,
## che sta nel gruppo GROUP. Il PG lo apre col pulsante contestuale (Player.container) e prende con take / take_all:
## quello che non entra nello zaino resta dentro. Vuoto = `emptied` (il cadavere sparisce). docs/gameplay.md.

signal changed
signal emptied

const GROUP := &"containers"           ## i corpi con un LootContainer chiamato "Loot"
const SIZE := 12

var inventory := Inventory.new()
var opened := false                    ## il PG ci ha già guardato dentro (minimappa: baule aperto); si salva
var keep := false                      ## baule della base: si deposita anche, e vuoto non chiude il pannello


## Il PG si è chinato a guardare dentro.
func open() -> void:
	if not opened:
		opened = true
		changed.emit()


func _init() -> void:
	name = "Loot"
	inventory.size = SIZE
	add_child(inventory)


## Riempie con il bottino (oggetto → quantità). Da chiamare dopo l'ingresso nell'albero (Inventory crea gli slot in _ready).
func fill(items: Dictionary) -> void:
	for item: ItemData in items:
		inventory.add_item(item, items[item])
	changed.emit()


## Sposta lo slot `index` nello zaino del PG: restituisce quanti pezzi sono entrati.
func take(index: int, player: Node) -> int:
	var slot := inventory.slots[index]
	if slot.is_empty():
		return 0
	var item := slot.item
	var moved: int = player.inventory.add_from(slot)
	if moved > 0:
		inventory.remove_from(index, moved)
		_taken(item, moved, player)
		changed.emit()
		_check_empty()
	return moved


## Prende tutto quello che entra nello zaino.
func take_all(player: Node) -> void:
	for i in inventory.slots.size():
		if is_inside_tree():
			take(i, player)


## Sposta la casella `index` dello zaino del PG qui dentro: restituisce quanti pezzi sono entrati.
func put(index: int, player: Node) -> int:
	var slot: Inventory.Slot = player.inventory.slots[index]
	if slot.is_empty():
		return 0
	var moved := inventory.add_from(slot)
	if moved > 0:
		player.inventory.remove_from(index, moved)
		changed.emit()
	return moved


## Casella `index` trascinata sulla casella `to` dello zaino del PG (Inventory.move_to): restituisce quanti pezzi sono entrati.
func take_to(index: int, player: Node, to: int) -> int:
	var item := inventory.slots[index].item
	var moved := inventory.move_to(index, player.inventory, to)
	if moved > 0:
		_taken(item, moved, player)
		changed.emit()
		_check_empty()
	return moved


## Pezzi passati al PG: notifica «Raccolto» e, secondo il contenitore, il fatto di gioco (bottino di cadaveri e bauli delle
## zone, prodotto di una stazione; riprendere le proprie cose da un baule della base non conta).
func _taken(item: ItemData, quantity: int, player: Node) -> void:
	player.gathered.emit(item, quantity)
	if get_parent() is CraftingStation:
		GameEvents.produced.emit(item, quantity)
	elif not keep:
		GameEvents.looted.emit(item, quantity)


## Casella `index` dello zaino del PG trascinata sulla casella `to` qui dentro: restituisce quanti pezzi sono entrati.
func put_to(index: int, player: Node, to: int) -> int:
	var moved: int = player.inventory.move_to(index, inventory, to)
	if moved > 0:
		changed.emit()
	return moved


## Riordina: la casella `from` sulla casella `to` (Inventory.move).
func arrange(from: int, to: int) -> void:
	inventory.move(from, to)
	changed.emit()


## Deposita tutto lo zaino, finché c'è posto.
func put_all(player: Node) -> void:
	for i in player.inventory.slots.size():
		put(i, player)


func is_empty() -> bool:
	return inventory.slots.all(func(s: Inventory.Slot) -> bool: return s.is_empty())


## Contenuto per il salvataggio, casella per casella (l'ordine scelto dal giocatore resta): [[path, quantità, usura] | null, …].
func to_save() -> Array:
	var out := []
	for slot in inventory.slots:
		out.append(slot.to_save())
	return out


## Contenuto dal salvataggio, ogni voce nella sua casella (i salvataggi vecchi, senza null, riempiono dall'inizio):
## solo ItemData sotto res://data/ (come SaveGame).
func load_saved(saved: Array) -> void:
	for i in mini(saved.size(), inventory.slots.size()):
		var entry: Variant = saved[i]
		if entry is Array and entry.size() >= 2:
			var p := str(entry[0]).simplify_path()
			var item := load(p) as ItemData if p.begins_with("res://data/") and ResourceLoader.exists(p) else null
			if item:
				inventory.slots[i].item = item
				inventory.slots[i].quantity = mini(int(entry[1]), item.max_stack)
				inventory.slots[i].wear = float(entry[2]) if entry.size() > 2 else 0.0
	inventory.changed.emit()
	changed.emit()


func _check_empty() -> void:
	if is_empty():
		emptied.emit()


static func of(body: Node) -> LootContainer:
	return body.get_node_or_null(^"Loot") as LootContainer if body else null
