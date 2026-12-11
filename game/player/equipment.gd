class_name Equipment
extends Node
## Cosa indossa il personaggio: un oggetto per slot del corpo (ItemData.Slot), niente strati.
## Somma le statistiche dei pezzi indossati; chi le usa (vita, UI) ascolta `changed`.
## Non tocca lo zaino né il modello: lo fa il Player (player.gd → wear_item / unwear).

signal changed

var worn: Dictionary[int, ItemData] = {}   ## ItemData.Slot → oggetto indossato


func get_item(slot: ItemData.Slot) -> ItemData:
	return worn.get(slot)


## Mette `item` nello slot (null = lo svuota).
func set_item(slot: ItemData.Slot, item: ItemData) -> void:
	if item:
		worn[slot] = item
	else:
		worn.erase(slot)
	changed.emit()


## Somma dei modificatori di tutti i pezzi indossati per quella statistica.
func get_stat(stat: StatModifier.Stat) -> float:
	var total := 0.0
	for item: ItemData in worn.values():
		for modifier in item.modifiers:
			if modifier.stat == stat:
				total += modifier.value
	return total
