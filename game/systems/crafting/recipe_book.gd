class_name RecipeBook
## Tutte le ricette del gioco, lette una volta da data/recipes/: una ricetta nuova è un .tres in quella cartella, nessun
## elenco da aggiornare. Ordine: categoria, poi `RecipeData.order`, poi nome del file.

const DIR := "res://data/recipes/"

static var _all: Array[RecipeData] = []


static func all() -> Array[RecipeData]:
	if _all.is_empty():
		var files := Array(ResourceLoader.list_directory(DIR)).filter(func(f: String) -> bool: return f.ends_with(".tres"))
		files.sort()
		for file in files:
			var recipe := load(DIR + file) as RecipeData
			if recipe:
				_all.append(recipe)
		var place := {}   # l'ordinamento di Godot non è stabile: a pari posto decide il nome del file
		for i in _all.size():
			place[_all[i]] = [_all[i].category, _all[i].order, i]
		_all.sort_custom(func(a: RecipeData, b: RecipeData) -> bool: return place[a] < place[b])
	return _all


## Si creano dalla schermata Crafting (anche quelle che chiedono una stazione costruita).
static func by_hand() -> Array[RecipeData]:
	return all().filter(func(r: RecipeData) -> bool: return not r.queued)


## Si lavorano nelle caselle di quella stazione.
static func of_station(station: StringName) -> Array[RecipeData]:
	return all().filter(func(r: RecipeData) -> bool: return r.queued and r.station == station)


## Ricette che si aprono a quel livello di Fama (per l'annuncio del livello nuovo e la schermata Eroe).
static func opened_at(level: int) -> Array[RecipeData]:
	return all().filter(func(r: RecipeData) -> bool: return r.level == level and level > 1)


## Ricette che danno quell'oggetto.
static func making(item: ItemData) -> Array[RecipeData]:
	return all().filter(func(r: RecipeData) -> bool: return r.result == item)
