class_name Crafting
extends RefCounted
## Creazione degli oggetti dalle ricette (RecipeData) con lo zaino del giocatore. Nessuno stato: solo funzioni statiche.

enum Check { OK, MISSING, FULL }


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
