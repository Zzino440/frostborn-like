class_name RecipeData
extends Resource
## Ricetta di crafting: un .tres per ricetta in data/recipes/ (stesso id dell'oggetto che crea).
## Solo dati: controllo e creazione stanno in Crafting (crafting.gd).

@export var result: ItemData
@export var result_quantity := 1
@export var ingredients: Dictionary[ItemData, int] = {}   ## oggetto → quanti ne servono
@export_range(0.5, 120.0, 0.1, "suffix:s") var craft_time := 2.5   ## durata della barra «Creazione…» (docs/ui.md), o di una fusione in coda
## Dove si crea (docs/gameplay.md → «Stazioni e metallo»): &"" ovunque (pannello C), altrimenti l'id della stazione
## (`CraftingStation.station`: &"workbench", &"forge").
@export var station := &""
## Si mette in coda nella stazione e lavora da sola, anche col giocatore fuori (fusioni della fucina);
## false = barra «Creazione…» col giocatore davanti.
@export var queued := false
