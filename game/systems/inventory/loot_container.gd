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
	var moved: int = slot.quantity - player.inventory.add_item(item, slot.quantity)
	if moved > 0:
		inventory.remove_item(item, moved)
		player.gathered.emit(item, moved)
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
	var item := slot.item
	var moved: int = slot.quantity - inventory.add_item(item, slot.quantity)
	if moved > 0:
		player.inventory.remove_item(item, moved)
		changed.emit()
	return moved


## Deposita tutto lo zaino, finché c'è posto.
func put_all(player: Node) -> void:
	for i in player.inventory.slots.size():
		put(i, player)


func is_empty() -> bool:
	return inventory.slots.all(func(s: Inventory.Slot) -> bool: return s.is_empty())


## Contenuto per il salvataggio: [[path, quantità], …].
func to_save() -> Array:
	var out := []
	for slot in inventory.slots:
		if not slot.is_empty():
			out.append([slot.item.resource_path, slot.quantity])
	return out


## Contenuto dal salvataggio: solo ItemData sotto res://data/ (come SaveGame).
func load_saved(saved: Array) -> void:
	var items: Dictionary[ItemData, int] = {}
	for entry in saved:
		if entry is Array and entry.size() == 2:
			var p := str(entry[0]).simplify_path()
			var item := load(p) as ItemData if p.begins_with("res://data/") and ResourceLoader.exists(p) else null
			if item:
				items[item] = items.get(item, 0) + int(entry[1])
	fill(items)


func _check_empty() -> void:
	if is_empty():
		emptied.emit()


static func of(body: Node) -> LootContainer:
	return body.get_node_or_null(^"Loot") as LootContainer if body else null
