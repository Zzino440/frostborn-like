extends Control
## Schermata Crafting (bozza CraftingD kit D del canvas UI, docs/ui.md): ricette a sinistra, scheda a destra con
## l'icona grande su un alone, ingredienti «posseduti / richiesti» (rossi se mancano) e Crea.
## Le ricette sono quelle elencate qui (data/recipes/), non si cercano nelle cartelle. Crea: Crafting.craft.

const CRAFT_TEXT := {
	Crafting.Check.OK: "Crea",
	Crafting.Check.MISSING: "Mancano materiali",
	Crafting.Check.FULL: "Zaino pieno",
}

@export var recipes: Array[RecipeData] = []

var _player: Node
var _tiles: Array[ItemSlot] = []
var _names: Array[Label] = []
var _selected := 0

@onready var _craft: Button = %Craft


func _ready() -> void:
	%Close.pressed.connect(hide)
	_craft.pressed.connect(_on_craft)
	for i in recipes.size():
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override(&"separation", 6)
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(96, 96)
		slot.pressed.connect(_select.bind(i))
		tile.add_child(slot)
		var label := Label.new()
		label.text = recipes[i].result.display_name
		label.theme_type_variation = &"DimLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(label)
		%Grid.add_child(tile)
		_tiles.append(slot)
		_names.append(label)


func bind(player: Node) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)
	_refresh()


func _select(index: int) -> void:
	_selected = index
	_refresh()


func _on_craft() -> void:
	Crafting.craft(recipes[_selected], _player.inventory)   # lo zaino cambia → _refresh


func _refresh() -> void:
	for i in _tiles.size():
		_tiles[i].show_item(recipes[i].result, recipes[i].result_quantity, i == _selected)
		if i == _selected:   # stessa misura, solo più chiaro: il nome non salta
			_names[i].add_theme_color_override(&"font_color", Color("#f2f2ee"))
		else:
			_names[i].remove_theme_color_override(&"font_color")
	var recipe := recipes[_selected]
	%BigIcon.texture = recipe.result.icon
	%RecipeName.text = recipe.result.display_name
	%RecipeDescription.text = recipe.result.description
	for child in %Ingredients.get_children():
		child.queue_free()
	for item in recipe.ingredients:
		%Ingredients.add_child(_ingredient(item, recipe.ingredients[item]))
	var check := Crafting.check(recipe, _player.inventory)
	_craft.disabled = check != Crafting.Check.OK
	_craft.text = CRAFT_TEXT[check]


## Ingrediente: slot 64×64 con l'icona e sotto «posseduti / richiesti», rosso se non bastano.
func _ingredient(item: ItemData, need: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(64, 64)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.show_item(item, 1, false)
	box.add_child(slot)
	var have: int = _player.inventory.get_item_count(item)
	var label := Label.new()
	label.text = "%d / %d" % [have, need]
	label.theme_type_variation = &"NameLabel" if have >= need else &"MissingLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	return box
