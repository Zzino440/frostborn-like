class_name Crafting
extends RefCounted
## Creazione degli oggetti dalle ricette (RecipeData). Nessuno stato: solo funzioni statiche.
## `check` e `craft` guardano uno zaino solo; `check_for` e `craft_for` tutto quello che il giocatore ha sotto mano
## (Supplies: zaino e bauli della base) e il pezzo che ha addosso, se la ricetta lo migliora: quello vecchio diventa quello
## nuovo e resta dov'era.

enum Check { OK, MISSING, FULL }
## Dove va quello che si crea: nello zaino, addosso o in mano (posto vuoto, o c'era il pezzo appena migliorato).
enum Lands { BAG, BODY, HAND }


## OK se si può creare; MISSING se mancano ingredienti; FULL se il risultato non ci sta nello zaino.
## Lo spazio si guarda prima di togliere gli ingredienti: gli attrezzi non si impilano e si perderebbe tutto.
static func check(recipe: RecipeData, inventory: Inventory) -> Check:
	for item in recipe.ingredients:
		if not inventory.has_item(item, recipe.ingredients[item]):
			return Check.MISSING
	if not inventory.can_add(recipe.result, recipe.result_quantity, recipe.ingredients):
		return Check.FULL
	return Check.OK


## Toglie gli ingredienti e mette il risultato nello zaino. false = non fatto (vedi check).
static func craft(recipe: RecipeData, inventory: Inventory) -> bool:
	if check(recipe, inventory) != Check.OK:
		return false
	for item in recipe.ingredients:
		inventory.remove_item(item, recipe.ingredients[item])
	inventory.add_item(recipe.result, recipe.result_quantity)
	return true


## Il pezzo che la ricetta migliora: è un ingrediente che si indossa o si impugna. null = si crea da zero.
static func base_of(recipe: RecipeData) -> ItemData:
	for item in recipe.ingredients:
		if item.kind != ItemData.Kind.RESOURCE:
			return item
	return null


## Il pezzo da migliorare è solo quello che il giocatore ha addosso o in mano.
static func uses_worn(recipe: RecipeData, player: Node) -> bool:
	var base := base_of(recipe)
	return base != null and Supplies.count(base, player) == 0 \
			and (base == player.held or base in player.equipment.worn.values())


static func lands(recipe: RecipeData, player: Node) -> Lands:
	var item := recipe.result
	var on_body := uses_worn(recipe, player)
	if item.can_wear() and (on_body or player.equipment.get_item(item.slot) == null):
		return Lands.BODY
	if item.can_equip() and (on_body or player.held == null):
		return Lands.HAND
	return Lands.BAG


## `times`: tante volte di fila.
static func check_for(recipe: RecipeData, player: Node, times := 1) -> Check:
	var stored := Supplies.stored(player)
	var from_bag: Dictionary[ItemData, int] = {}
	for item in recipe.ingredients:
		var need: int = recipe.ingredients[item] * times
		var in_bag: int = player.inventory.get_item_count(item)
		if in_bag + int(stored.get(item, 0)) < need and not (item == base_of(recipe) and uses_worn(recipe, player)):
			return Check.MISSING
		from_bag[item] = mini(need, in_bag)
	if lands(recipe, player) == Lands.BAG and not player.inventory.can_add(recipe.result, recipe.result_quantity * times, from_bag):
		return Check.FULL
	return Check.OK


## Quante volte di fila si può creare adesso, coi materiali e lo spazio che ci sono: al massimo `limit`.
static func most_for(recipe: RecipeData, player: Node, limit: int) -> int:
	var times := 0
	while times < limit and check_for(recipe, player, times + 1) == Check.OK:
		times += 1
	return times


static func craft_for(recipe: RecipeData, player: Node) -> bool:
	if check_for(recipe, player) != Check.OK:
		return false
	var where := lands(recipe, player)
	for item in recipe.ingredients:
		Supplies.take(item, recipe.ingredients[item], player)   # il pezzo che ha addosso non è qui: lo sostituisce quello nuovo
	match where:
		Lands.BODY:
			player.restore({recipe.result.slot: recipe.result}, player.held, player.held_wear)
		Lands.HAND:
			player.restore({}, recipe.result)
		_:
			player.inventory.add_item(recipe.result, recipe.result_quantity)
	return true
