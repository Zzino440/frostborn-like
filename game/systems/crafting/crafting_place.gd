class_name CraftingPlace
extends StaticBody3D
## Stazione dove si lavora a mano (incudine, pietra delle rune: docs/progression.md → «Il focolare»): niente caselle né
## coda, il pulsante contestuale apre il Crafting sulla linguetta di quello che ci si fa. Le ricette sono quelle con la
## stessa `station` e senza `queued`; compaiono appena la stazione è nella base (Hearth.has_station).

@export var station := &""             ## id della stazione (RecipeData.station)
@export var title := ""
@export var category := RecipeData.Category.WEAPONS   ## linguetta del Crafting che si apre
@export var icon: Texture2D            ## icona del pulsante contestuale


func _ready() -> void:
	if collision_layer == 0:           # il fantasma della Costruzione non si usa
		return
	var use := Interactable.new()
	use.icon = icon
	use.map_icon = CraftingStation.ON_MAP
	add_child(use)
	use.used.connect(_open)


## Toccata: il banco delle riparazioni apre altro (mending_bench.gd).
func _open(_player: Node3D) -> void:
	get_tree().current_scene.get_node(^"Hud").open_panel(&"CraftingPanel").open_tab(category)
