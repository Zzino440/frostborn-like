class_name Worth
## Quanto vale un oggetto, in secondi di lavoro (docs/balance.md → «Prezzi»): il prezzo delle risorse grezze e, per quello che si
## crea, la somma degli ingredienti. Serve agli scambi con Yrsa; che i numeri siano quelli di tools/godot/balance_report.gd lo
## controlla tools/godot/test_trader.gd.

const SILVER := &"res_silver_barrow"
const RAW := {
	&"res_wood_base": 4.5, &"res_stone_base": 4.5, &"res_ore_iron_base": 40.0, &"res_ore_copper_base": 50.0,
	&"res_hide_wolf": 45.0, &"res_meat_wolf": 0.0, &"res_fiber_base": 3.0, &"res_berry_base": 3.0, &"res_bone_base": 20.0,
	&"res_resin_base": 20.0, &"res_scrap_iron_base": 20.0, &"res_leather_strip_base": 15.0, &"res_wood_hard": 12.0,
	&"res_fur_bear": 70.0, SILVER: 60.0, &"res_frost_base": 60.0, &"res_rune_shard": 90.0,
	&"res_seed_berry": 6.0, &"res_seed_fiber": 6.0, &"res_mushroom_base": 3.0, &"res_mushroom_red": 12.0, &"res_ring_iron": 60.0,
}


## Secondi di lavoro per un pezzo.
static func seconds(item: ItemData) -> float:
	if RAW.has(item.id):
		return RAW[item.id]
	var recipe := _recipe(item)
	if not recipe:
		return 0.0
	var total := 0.0
	for ingredient: ItemData in recipe.ingredients:
		total += seconds(ingredient) * recipe.ingredients[ingredient]
	return total / recipe.result_quantity


## Il lavoro di `quantity` pezzi, contato in argento.
static func in_silver(item: ItemData, quantity: int) -> float:
	return seconds(item) * quantity / RAW[SILVER]


## Fra due strade per lo stesso oggetto (il lingotto dal minerale o dai rottami) conta quella che porta il suo nome.
static func _recipe(item: ItemData) -> RecipeData:
	var ways := RecipeBook.making(item)
	for recipe in ways:
		if recipe.resource_path.get_file() == "recipe_%s.tres" % item.id:
			return recipe
	return ways[0] if not ways.is_empty() else null
