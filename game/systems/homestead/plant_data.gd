class_name PlantData
extends Resource
## Una pianta dell'orto (data/plants/, docs/gameplay.md → «La casa che lavora»): quale seme la fa nascere e cosa dà. Non sta fra le
## ricette: il Magazzino metterebbe bacche e fibre fra i Lavorati.

const DIR := "res://data/plants/"

@export var id := &""                  ## chiave nel salvataggio («berry»)
@export var display_name := ""         ## sul solco: «Bacche»
@export var seed_item: ItemData
@export var gives: ItemData
@export var model: PackedScene         ## la pianta che si vede nel solco
@export var full_scale := 0.5          ## grandezza del modello a solco pieno (il germoglio parte da 0,2)

static var _all: Array[PlantData] = []


## Tutte le piante, nell'ordine dei file.
static func all() -> Array[PlantData]:
	if _all.is_empty():
		for file in ResourceLoader.list_directory(DIR):
			if file.ends_with(".tres"):
				_all.append(load(DIR + file))
	return _all


## La pianta con quell'id; null = nessuna, o che il gioco non conosce.
static func of(plant_id: String) -> PlantData:
	for plant in all():
		if String(plant.id) == plant_id:
			return plant
	return null
