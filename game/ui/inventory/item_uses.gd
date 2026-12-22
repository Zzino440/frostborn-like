class_name ItemUses
## A cosa serve un oggetto (scheda dell'oggetto: «Serve per»): le ricette che lo chiedono, i pezzi da costruire, i gradini del
## focolare. Si ricava dai dati una volta sola: una ricetta nuova compare qui da sé.

const PIECE_DIR := "res://data/build/"
const HEARTH_DIR := "res://data/hearth/"
const SHOWN := 4                        ## nomi scritti; gli altri come «e altri N»

static var _uses := {}                  ## ItemData → {nome: true}, nell'ordine in cui li si incontra


## «Assi, Fune, Banco da lavoro, Fucina e altri 3»; vuoto = non serve a niente.
static func text(item: ItemData) -> String:
	if _uses.is_empty():
		_read()
	var names: Array = _uses.get(item, {}).keys()
	if names.size() <= SHOWN + 1:
		return ", ".join(names)
	return "%s e altri %d" % [", ".join(names.slice(0, SHOWN)), names.size() - SHOWN]


static func _read() -> void:
	for recipe in RecipeBook.all():
		_note(recipe.ingredients, recipe.result.display_name)
	for file in ResourceLoader.list_directory(PIECE_DIR):
		var piece := load(PIECE_DIR + file) as BuildPieceData if file.ends_with(".tres") else null
		if piece and piece.kind in [BuildPieceData.Kind.FLOOR, BuildPieceData.Kind.WALL]:   # gli arredi costano il loro oggetto
			_note(piece.cost, piece.display_name)
	for file in ResourceLoader.list_directory(HEARTH_DIR):
		var step := load(HEARTH_DIR + file) as HearthLevelData if file.ends_with(".tres") else null
		if step:
			_note(step.cost, "Focolare")


static func _note(cost: Dictionary[ItemData, int], what: String) -> void:
	for item in cost:
		if not _uses.has(item):
			_uses[item] = {}
		_uses[item][what] = true
