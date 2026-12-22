class_name Catalog
## Dall'id alla sua risorsa in data/: oggetto, pezzo, luogo (null = il gioco non lo conosce). Gli id hanno come prefisso la
## famiglia, le cartelle sono poche: niente elenchi da tenere aggiornati. Quello che si chiede resta in memoria.
## I luoghi no: un PlaceData si porta dietro la mappa intera, e la saga li guarda tutti. Qui ne sta una copia leggera, senza
## mappa; che dica le stesse cose dei .tres lo controlla tools/godot/test_saga.gd.

const ITEM_DIRS := {res = "resources", con = "consumables", tool = "tools", weapon = "weapons", wear = "wear", bag = "bags", build = "build"}
const STATION_PIECES := {&"runes": &"build_rune_altar"}   ## stazioni il cui pezzo non si chiama build_<stazione>
const PLACES := {                               ## titolo, anello, re da abbattere prima, chi ci sta in fondo
	&"place_base": ["Accampamento", 0, 0, &""],
	&"place_pine_forest": ["Bosco di pini", 1, 0, &""],
	&"place_stone_field": ["Pietraia", 1, 0, &""],
	&"place_barrow_hunter": ["Tumulo del Cacciatore", 1, 0, &"enemy_king_hunter"],
	&"place_dark_wood": ["Bosco cupo", 2, 1, &""],
	&"place_rock_gorge": ["Gola delle rocce", 2, 1, &""],
	&"place_barrow_smith": ["Tumulo del Fabbro", 2, 1, &"enemy_king_smith"],
	&"place_dead_forest": ["Foresta morta", 3, 2, &""],
	&"place_iron_peaks": ["Picchi di ferro", 3, 2, &""],
	&"place_barrow_frost": ["Tumulo del Gelo", 3, 2, &"enemy_king_frost"],
	&"place_barrow_nameless": ["Tumulo senza nome", 3, 3, &"enemy_king_nameless"],
}

static var _kept := {}                          ## path → risorsa
static var _places := {}                        ## id → copia leggera


static func item(id: StringName) -> ItemData:
	var family := String(id).get_slice("_", 0)
	return _load("res://data/items/%s/%s.tres" % [ITEM_DIRS[family], id]) as ItemData if ITEM_DIRS.has(family) else null


static func piece(id: StringName) -> BuildPieceData:
	return _load("res://data/build/%s.tres" % id) as BuildPieceData


## Il pezzo della stazione che una ricetta chiede (null = si fa a mano).
static func station(id: StringName) -> BuildPieceData:
	return piece(STATION_PIECES.get(id, StringName("build_" + id))) if id != &"" else null


## Il luogo senza la sua mappa: titolo, anello, re che servono, se la mappa esiste (`is_open`). Non per entrarci.
static func place(id: StringName) -> PlaceData:
	if not PLACES.has(id):
		return null
	if not _places.has(id):
		var light := PlaceData.new()
		light.id = id
		light.title = PLACES[id][0]
		light.difficulty = PLACES[id][1]
		light.kings_needed = PLACES[id][2]
		light.king = PLACES[id][3]
		if light.king != &"":
			light.kind = PlaceData.Kind.BARROW
		if has_map(id):
			light.map_scene = PackedScene.new()   # vuota: conta solo che ci sia
		_places[id] = light
	return _places[id]


static func places() -> Array[PlaceData]:
	var out: Array[PlaceData] = []
	for id: StringName in PLACES:
		out.append(place(id))
	return out


## Il luogo ha una mappa: si guarda a cosa rimanda il suo .tres, senza caricarla.
static func has_map(id: StringName) -> bool:
	return Array(ResourceLoader.get_dependencies("res://data/places/%s.tres" % id)).any(func(path: String) -> bool:
		return path.contains(".tscn"))


static func _load(path: String) -> Resource:
	if not _kept.has(path):
		_kept[path] = load(path) if ResourceLoader.exists(path) else null
	return _kept[path]
