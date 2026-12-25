class_name BasePlot
extends Marker3D
## Recinto della base (docs/gameplay.md → "Costruzione della base"): griglia di `cells`×`cells` caselle da CELL m
## centrata su questo nodo, alla sua quota (radura spianata da bake_base_draft.gd --plot).
## Pavimenti sulle caselle, muri sui bordi (N = lato a -Z della casella, W = lato a -X) con un pavimento accanto,
## bauli su una casella con pavimento (spot Vector3i(x, z, SPOT_CHEST), verso 0–3 di 90°, al massimo Hearth.max_chests()),
## stazioni (banco, fucina) su una casella libera, una per tipo (spot Vector3i(x, z, SPOT_STATION), verso come i bauli),
## arredi di casa (tavolo, pelliccia, trofei) su una casella libera, quanti se ne vuole (SPOT_DECOR).
## Il focolare (BaseHearth) c'è sempre, su `hearth_cell`: su quella casella non si mette niente, attorno sì. Si sposta come gli
## altri pezzi (spot Vector3i(x, z, SPOT_HEARTH)), ma non si toglie.
## Spostare (`move`) tiene lo stesso nodo: il baule resta pieno e la stazione continua il suo lavoro.
## La scelta di casella e bordo è matematica di griglia sul piano del recinto, non fisica.
## Stato salvato da SaveGame (parte `base`): pezzi {piece, cell, edge, data}; `data` terrà il contenuto dei bauli.
## Personaggio nuovo (nessun pezzo salvato) = `starter_layout`, la casa in rovina da rimettere in piedi.
## Livelli: si costruisce il pezzo della colonna (livello 1), Potenzia (`upgrade`) lo sostituisce sul posto col pezzo
## successivo della catena `BuildPieceData.upgrade`; smantellando torna tutto quello pagato per arrivare a quel livello.
## Alberi e rocce in piedi bloccano la casella o il bordo; ceppi e raccoglibili sotto un pezzo nuovo spariscono per
## sempre (GameMap, il genitore).

signal changed

const CELL := 2.0
const FLOOR_TOP := 0.03          ## i pezzi stanno su questa quota sopra il nodo (cima del pavimento)
const EDGE_N := 0
const EDGE_W := 1
const SPOT_CHEST := 2            ## terza componente dello spot di un baule: Vector3i(x, z, SPOT_CHEST)
const SPOT_STATION := 3          ## terza componente dello spot di una stazione
const SPOT_DECOR := 4            ## terza componente dello spot di un arredo di casa
const SPOT_HEARTH := 5           ## terza componente dello spot del focolare
const SPOTS := {BuildPieceData.Kind.CHEST: SPOT_CHEST, BuildPieceData.Kind.STATION: SPOT_STATION,
		BuildPieceData.Kind.DECOR: SPOT_DECOR, BuildPieceData.Kind.HEARTH: SPOT_HEARTH}
const PIECE_DIR := "res://data/build/"
const PLAYER_RADIUS := 0.3       ## capsula del PG: un pezzo non si costruisce sopra di lui
## I manichini di chi comincia, nell'angolo in fondo: pezzi come gli altri, si spostano e si smantellano.
const DUMMIES: Array[Dictionary] = [{"piece": "build_dummy_straw", "cell": [1, 10]},
		{"piece": "build_dummy_straw", "cell": [0, 11]}, {"piece": "build_dummy_straw", "cell": [2, 11]}]
const HEARTH := preload("res://game/systems/hearth/base_hearth.tscn")

@export var cells := 12
@export var pieces: Array[BuildPieceData] = []   ## quello che si costruisce, nell'ordine del pannello; i pezzi nuovi di data/build/ si aggiungono da soli in coda
## Focolare: a 4 m da dove nasce il PG, senza alberi né rocce. Una base vecchia con dei pezzi lì lo trova sulla casella
## libera più vicina.
@export var hearth_cell := Vector2i(7, 9)
## La casa in rovina davanti a cui si sveglia il PG: una stanza 2×2 aperta verso il focolare, a cui mancano un pavimento e
## tre muri. Stesso formato del salvataggio.
@export var starter_layout: Array[Dictionary] = [
	{"piece": "build_floor_wood", "cell": [5, 7]}, {"piece": "build_floor_wood", "cell": [6, 7]},
	{"piece": "build_floor_wood", "cell": [5, 8]},
	{"piece": "build_wall_wood", "cell": [5, 7], "edge": "N"}, {"piece": "build_wall_wood", "cell": [6, 7], "edge": "N"},
	{"piece": "build_wall_window_wood", "cell": [5, 7], "edge": "W"}, {"piece": "build_wall_wood", "cell": [5, 8], "edge": "W"},
	{"piece": "build_wall_door_wood", "cell": [5, 9], "edge": "N"},
]

var floors: Dictionary[Vector2i, Node3D] = {}
var walls: Dictionary[Vector3i, Node3D] = {}    ## (x, z, EDGE_N | EDGE_W)
var chests: Dictionary[Vector3i, Node3D] = {}   ## (x, z, SPOT_CHEST); verso nella meta `turn`
var stations: Dictionary[Vector3i, Node3D] = {} ## (x, z, SPOT_STATION); CraftingStation, verso nella meta `turn`
var decor: Dictionary[Vector3i, Node3D] = {}    ## (x, z, SPOT_DECOR); verso nella meta `turn`
var hearth: Node3D                              ## BaseHearth
var lifted: Variant = null                      ## il pezzo che si sta spostando: per le regole lì non c'è più, nel salvataggio sì


func _ready() -> void:
	add_to_group(&"base_plot")
	pieces = _with_new(pieces)
	SaveGame.register_base(to_dict, _load)


## I pezzi di data/build/ che la scena non elenca (e che non sono il livello sopra di un altro).
func _with_new(known: Array[BuildPieceData]) -> Array[BuildPieceData]:
	var out: Array[BuildPieceData] = known.duplicate()
	var found: Array[BuildPieceData] = []
	for file in ResourceLoader.list_directory(PIECE_DIR):
		var piece := load(PIECE_DIR + file) as BuildPieceData
		if piece:
			found.append(piece)
	for piece in found:
		if not piece in out and not found.any(func(other: BuildPieceData) -> bool: return other.upgrade == piece):
			out.append(piece)
	return out


## Angolo nord-ovest del recinto, in coordinate globali (quota della cima dei pavimenti).
func corner() -> Vector3:
	return global_position + Vector3(-cells * CELL * 0.5, FLOOR_TOP, -cells * CELL * 0.5)


func cell_at(world: Vector3) -> Vector2i:
	var l := world - corner()
	return Vector2i(floori(l.x / CELL), floori(l.z / CELL))


## Bordo più vicino al punto: N o W di una casella (anche oltre l'ultima riga/colonna, per chiudere il recinto).
func edge_at(world: Vector3) -> Vector3i:
	var l := (world - corner()) / CELL
	var n := Vector3i(floori(l.x), roundi(l.z), EDGE_N)
	var w := Vector3i(roundi(l.x), floori(l.z), EDGE_W)
	return n if absf(l.z - roundf(l.z)) <= absf(l.x - roundf(l.x)) else w


func in_plot(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cells and cell.y < cells


func edge_in_plot(edge: Vector3i) -> bool:
	if edge.z == EDGE_N:
		return edge.x >= 0 and edge.x < cells and edge.y >= 0 and edge.y <= cells
	return edge.x >= 0 and edge.x <= cells and edge.y >= 0 and edge.y < cells


func cell_transform(cell: Vector2i, turn := 0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn * PI / 2), corner() + Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL))


static func is_chest(spot: Variant) -> bool:
	return spot is Vector3i and spot.z == SPOT_CHEST


static func is_station(spot: Variant) -> bool:
	return spot is Vector3i and spot.z == SPOT_STATION


static func is_decor(spot: Variant) -> bool:
	return spot is Vector3i and spot.z == SPOT_DECOR


static func is_hearth(spot: Variant) -> bool:
	return spot is Vector3i and spot.z == SPOT_HEARTH


## Oggetto che sta su una casella (baule, stazione, arredo o focolare), non un muro.
static func is_cell_object(spot: Variant) -> bool:
	return is_chest(spot) or is_station(spot) or is_decor(spot) or is_hearth(spot)


## Cosa c'è sulla casella: spot del baule, della stazione o dell'arredo; null = niente.
func object_on(cell: Vector2i) -> Variant:
	for spot: Vector3i in [Vector3i(cell.x, cell.y, SPOT_CHEST), Vector3i(cell.x, cell.y, SPOT_STATION), Vector3i(cell.x, cell.y, SPOT_DECOR)]:
		if node_at(spot) and not is_same(spot, lifted):
			return spot
	return null


func edge_transform(edge: Vector3i) -> Transform3D:
	if edge.z == EDGE_N:
		return Transform3D(Basis.IDENTITY, corner() + Vector3((edge.x + 0.5) * CELL, 0, edge.y * CELL))
	return Transform3D(Basis(Vector3.UP, PI / 2), corner() + Vector3(edge.x * CELL, 0, (edge.y + 0.5) * CELL))


## Il posto del pezzo proprio sotto quel punto: casella (Vector2i) per i pavimenti, bordo (Vector3i) per i muri, casella col
## terzo numero SPOT_* per il resto.
func spot_at(piece: BuildPieceData, world: Vector3) -> Variant:
	return edge_at(world) if piece.kind == BuildPieceData.Kind.WALL else spot_on(piece, cell_at(world))


## Il posto di un pezzo che sta su una casella (tutti tranne i muri).
func spot_on(piece: BuildPieceData, cell: Vector2i) -> Variant:
	return Vector3i(cell.x, cell.y, SPOTS[piece.kind]) if SPOTS.has(piece.kind) else cell


## `turn` (0–3, quarti di giro) conta solo per bauli e stazioni.
func spot_transform(spot: Variant, turn := 0) -> Transform3D:
	if is_cell_object(spot):
		return cell_transform(Vector2i(spot.x, spot.y), turn)
	return cell_transform(spot) if spot is Vector2i else edge_transform(spot)


## "" = si può; altrimenti il motivo da mostrare. Il costo lo controlla chi costruisce. Un pezzo che si sta spostando (`lifted`)
## c'è già: valgono solo le regole del posto.
func check(piece: BuildPieceData, spot: Variant) -> String:
	if lifted == null and not Hearth.allows(piece):
		return Hearth.needs(piece)
	var why := check_grid(piece, spot)
	var most := Hearth.max_chests()   # di più col focolare più alto; non in check_grid: un baule salvato si rimette sempre
	if why == "" and lifted == null and piece.kind == BuildPieceData.Kind.CHEST and chests.size() >= most:
		why = "Massimo %d bauli" % most
	if why == "" and lifted == null and not piece.more_at.is_empty():   # come i bauli: quelli salvati si rimettono sempre
		why = _check_more(piece)
	if why == "" and piece.kind != BuildPieceData.Kind.FLOOR and not (piece.kind != BuildPieceData.Kind.WALL and piece.passable):
		why = _check_player(piece, spot)
	if why != "" or not _map():
		return why
	var node := _map().obstacle(footprint(spot))
	if node:
		return "C'è una roccia" if node is Deposit else "C'è un albero"
	return ""


## Impronta del pezzo sul piano XZ (x, z globali): la casella, o il bordo con 0,3 m di spessore.
func footprint(spot: Variant) -> Rect2:
	var c := corner()
	if spot is Vector2i or is_cell_object(spot):
		return Rect2(c.x + spot.x * CELL, c.z + spot.y * CELL, CELL, CELL)
	if spot.z == EDGE_N:
		return Rect2(c.x + spot.x * CELL, c.z + spot.y * CELL - 0.15, CELL, 0.3)
	return Rect2(c.x + spot.x * CELL - 0.15, c.z + spot.y * CELL, 0.3, CELL)


## Il punto (con un margine) sta sotto un pezzo costruito.
func covers(world: Vector3, radius := 0.0) -> bool:
	var p := Vector2(world.x, world.z)
	for spots: Array in [[hearth_cell], floors.keys(), walls.keys(), chests.keys(), stations.keys(), decor.keys()]:
		for spot in spots:
			if footprint(spot).grow(radius).has_point(p):
				return true
	return false


## Cheat: via tutti i pezzi, torna la casa iniziale (niente rimborso).
func reset_pieces() -> void:
	for built: Dictionary in [floors, walls, chests, stations, decor]:
		for node in built.values():
			node.queue_free()
		built.clear()
	_load({})


## Le regole della griglia da sole: il posto esiste, è vuoto e il pezzo ha quello su cui poggia.
func check_grid(piece: BuildPieceData, spot: Variant) -> String:
	if piece.kind == BuildPieceData.Kind.WALL:
		return "" if swap_at(piece, spot) else _check_edge(spot)
	var cell := Vector2i(spot.x, spot.y)
	if not in_plot(cell):
		return "Fuori dal recinto"
	if cell == hearth_cell and not is_hearth(lifted):
		return "Qui c'è il focolare"
	if piece.kind == BuildPieceData.Kind.FLOOR:
		return "Occupato" if floors.has(cell) and not is_same(cell, lifted) else ""
	if object_on(cell) != null:
		return "Occupato"
	if piece.kind == BuildPieceData.Kind.HEARTH:
		return "Togli prima il pavimento" if floors.has(cell) else ""
	if piece.kind == BuildPieceData.Kind.CHEST:
		return "" if floors.has(cell) else "Serve un pavimento"
	if piece.kind == BuildPieceData.Kind.STATION and lifted == null and piece.more_at.is_empty() and has_piece(piece.id):
		return "Ne hai già uno"
	return ""


## Stazioni che crescono di numero col focolare (`more_at`).
func _check_more(piece: BuildPieceData) -> String:
	var here := stations.values().filter(func(node: Node3D) -> bool: return node.get_meta(&"piece") == piece).size()
	if here >= piece.more_at.size():
		return "Ne bastano %d" % piece.more_at.size()
	return "" if Hearth.level >= piece.more_at[here] else "Un altro al focolare %d" % piece.more_at[here]


func _check_edge(spot: Vector3i) -> String:
	if not edge_in_plot(spot):
		return "Fuori dal recinto"
	if walls.has(spot) and not is_same(spot, lifted):
		return "Occupato"
	return "" if _has_floor_beside(spot, floors) else "Serve un pavimento accanto"


## Un pezzo con questo id sta nel recinto.
func has_piece(id: StringName) -> bool:
	return placed().has(id)


## I pezzi diversi che stanno nel recinto: id → BuildPieceData (stazioni «una per tipo», comodità della casa).
func placed() -> Dictionary[StringName, BuildPieceData]:
	var out: Dictionary[StringName, BuildPieceData] = {}
	for built: Dictionary in [floors, walls, chests, stations, decor]:
		for node: Node3D in built.values():
			var piece: BuildPieceData = node.get_meta(&"piece")
			out[piece.id] = piece
	return out


func place(piece: BuildPieceData, spot: Variant, turn := 0) -> void:
	var node: Node3D = piece.scene.instantiate()
	node.set_meta(&"piece", piece)
	node.set_meta(&"turn", turn)
	add_child(node)
	node.global_transform = spot_transform(spot, turn)
	if spot is Vector2i:
		floors[spot] = node
	elif is_chest(spot):
		chests[spot] = node
		LootContainer.of(node).changed.connect(SaveGame.save_soon)   # il contenuto si salva come il resto della base
	elif is_station(spot):
		stations[spot] = node
		if node is CraftingStation:   # non l'incudine e la pietra delle rune: niente caselle da salvare
			node.changed.connect(SaveGame.save_soon)   # coda e uscita si salvano come il resto della base
	elif is_decor(spot):
		decor[spot] = node
	else:
		walls[spot] = node
	if _map():
		_map().clear(footprint(spot))
	_changed()


## Pezzo costruito sotto il punto: prima un muro se il dito è vicino al suo bordo, poi quello che sta sulla casella, poi il
## pavimento.
func piece_at(world: Vector3) -> Variant:
	var edge := edge_at(world)
	var l := (world - corner()) / CELL
	var off := absf(l.z - roundf(l.z)) if edge.z == EDGE_N else absf(l.x - roundf(l.x))
	if walls.has(edge) and off < 0.25:
		return edge
	var cell := cell_at(world)
	var on: Variant = object_on(cell)
	if on != null:
		return on
	if cell == hearth_cell:
		return Vector3i(cell.x, cell.y, SPOT_HEARTH)
	return cell if floors.has(cell) else null


## "" = si può smantellare; altrimenti il motivo. Baule solo vuoto, stazione senza coda né uscita;
## pavimento non sotto un baule o una stazione.
func removal_block(spot: Variant) -> String:
	if is_hearth(spot):
		return "Il focolare si può solo spostare"
	if is_chest(spot):
		return "" if LootContainer.of(chests[spot]).is_empty() else "Svuota il baule"
	if is_station(spot):
		var station := stations[spot] as CraftingStation
		return "" if not station or station.is_idle() else station.removal_text()
	var on: Variant = object_on(spot) if spot is Vector2i else null
	if on != null:
		return "C'è un baule" if is_chest(on) else ("C'è una stazione" if is_station(on) else "C'è un arredo")
	return ""


## "" = si può spostare; altrimenti il motivo. Baule pieno e stazione al lavoro si spostano come sono; un pavimento solo se non
## ci sta sopra niente e nessun muro resterebbe senza.
func move_block(spot: Variant) -> String:
	if spot is Vector2i and object_on(spot) != null:
		return removal_block(spot)
	return "Regge dei muri" if removal(spot).size() > 1 else ""


## Sposta il pezzo in `from` su `to`: lo stesso nodo, con dentro quello che ha.
func move(from: Variant, to: Variant, turn := 0) -> void:
	lifted = null
	var node := node_at(from)
	if is_hearth(from):
		hearth_cell = Vector2i(to.x, to.y)
		_stand_hearth()
	else:
		for built: Dictionary in [floors, walls, chests, stations, decor]:
			if built.find_key(node) != null:
				built.erase(from)
				built[to] = node
				break
		node.set_meta(&"turn", turn)
		node.global_transform = spot_transform(to, turn)
	if _map():
		_map().clear(footprint(to))
	_changed()


## Pezzi che smantellare `spot` toglierebbe: lui e, per un pavimento, i muri che restano senza pavimento accanto.
func removal(spot: Variant) -> Array:
	if spot is Vector3i:   # muro, baule, stazione o arredo
		return [spot]
	var rest := floors.duplicate()
	rest.erase(spot)
	var out := [spot]
	for edge in walls:
		if not _has_floor_beside(edge, rest):
			out.append(edge)
	return out


## Materiali che tornano smantellando `spot` (tutto il pagato dei pezzi tolti, livelli compresi, e i semi di un orto).
func refund(spot: Variant) -> Dictionary[ItemData, int]:
	var total: Dictionary[ItemData, int] = {}
	for s in removal(spot):
		var node := node_at(s)
		for part: Dictionary in [paid_for(node.get_meta(&"piece")), (node as CraftingStation).leftovers() if node is CraftingStation else {}]:
			for item: ItemData in part:
				total[item] = total.get(item, 0) + part[item]
	return total


## Costo di `piece` più quello dei livelli sotto (dal pezzo della colonna in su lungo la catena `upgrade`).
func paid_for(piece: BuildPieceData) -> Dictionary[ItemData, int]:
	var total: Dictionary[ItemData, int] = {}
	for root in pieces:
		var chain: Array[BuildPieceData] = []
		var p := root
		while p and p != piece:
			chain.append(p)
			p = p.upgrade
		if p == piece:
			chain.append(piece)
			for step in chain:
				for item in step.cost:
					total[item] = total.get(item, 0) + step.cost[item]
			return total
	return piece.cost.duplicate()


## Muro, porta e finestra si scambiano sul posto, al livello che c'è già: costano uguale, quindi è gratis. Quello che ci andrebbe
## scegliendo `piece`; null = lì non c'è un muro, o è già quello.
func swap_at(piece: BuildPieceData, spot: Variant) -> BuildPieceData:
	if piece.kind != BuildPieceData.Kind.WALL or lifted != null or not walls.has(spot):
		return null
	var here: BuildPieceData = walls[spot].get_meta(&"piece")
	var there := piece
	while there and there.level < here.level:
		there = there.upgrade
	return there if there != here else null


## Livello successivo del pezzo in `spot` (null = è già all'ultimo o non si potenzia).
func next_level(spot: Variant) -> BuildPieceData:
	var node := node_at(spot)
	return node.get_meta(&"piece").upgrade if node else null


## I pezzi che si potenziano come quello in `spot`, lui compreso e dal più vicino a lui: i pavimenti, o i muri con porte e finestre,
## che sono al suo stesso livello.
func alike(spot: Variant) -> Array:
	var level: int = node_at(spot).get_meta(&"piece").level
	var at := spot_transform(spot).origin
	var out: Array = (floors if spot is Vector2i else walls).keys().filter(func(s: Variant) -> bool:
		return next_level(s) != null and node_at(s).get_meta(&"piece").level == level)
	out.sort_custom(func(a: Variant, b: Variant) -> bool:
		return spot_transform(a).origin.distance_squared_to(at) < spot_transform(b).origin.distance_squared_to(at))
	return out


## Potenzia: il pezzo in `spot` lascia il posto al suo livello successivo. Il costo lo toglie chi chiama.
func upgrade(spot: Variant) -> void:
	replace(spot, next_level(spot))


## Un altro pezzo al posto di quello in `spot`, nello stesso verso.
func replace(spot: Variant, with: BuildPieceData) -> void:
	var old := node_at(spot)
	var turn := int(old.get_meta(&"turn"))
	old.queue_free()
	place(with, spot, turn)


func remove(spot: Variant) -> void:
	for s in removal(spot):
		node_at(s).queue_free()
		if s is Vector2i:
			floors.erase(s)
		elif is_chest(s):
			chests.erase(s)
		elif is_station(s):
			stations.erase(s)
		elif is_decor(s):
			decor.erase(s)
		else:
			walls.erase(s)
	_changed()


func node_at(spot: Variant) -> Node3D:
	if is_hearth(spot):
		return hearth
	if is_chest(spot):
		return chests.get(spot)
	if is_station(spot):
		return stations.get(spot)
	if is_decor(spot):
		return decor.get(spot)
	return floors.get(spot) if spot is Vector2i else walls.get(spot)


func to_dict() -> Dictionary:
	var out := []
	for cell in floors:
		out.append({"piece": String(floors[cell].get_meta(&"piece").id), "cell": [cell.x, cell.y], "data": {}})
	for edge in walls:
		out.append({"piece": String(walls[edge].get_meta(&"piece").id), "cell": [edge.x, edge.y],
				"edge": "N" if edge.z == EDGE_N else "W", "data": {}})
	for spot in chests:   # dopo i pavimenti: al caricamento il pavimento sotto c'è già
		var node := chests[spot]
		out.append({"piece": String(node.get_meta(&"piece").id), "cell": [spot.x, spot.y],
				"data": {"items": LootContainer.of(node).to_save(), "turn": int(node.get_meta(&"turn"))}})
	for spot in stations:
		var node := stations[spot]
		var data: Dictionary = node.to_save() if node is CraftingStation else {}
		data["turn"] = int(node.get_meta(&"turn"))
		out.append({"piece": String(node.get_meta(&"piece").id), "cell": [spot.x, spot.y], "data": data})
	for spot in decor:
		out.append({"piece": String(decor[spot].get_meta(&"piece").id), "cell": [spot.x, spot.y],
				"data": {"turn": int(decor[spot].get_meta(&"turn"))}})
	return {"pieces": out, "hearth": [hearth_cell.x, hearth_cell.y], "dummies": true}


func _load(base: Dictionary) -> void:
	_place_hearth(base)
	var by_id := {}
	for piece in pieces:
		var p := piece
		while p:   # anche i livelli sopra, salvati col loro id
			by_id[String(p.id)] = p
			p = p.upgrade
	var layout: Array = base.get("pieces", starter_layout)
	if not base.has("dummies"):   # partita nuova, o di quando stavano nel prato fuori dal recinto (fino al 24 dicembre 2026)
		layout = layout + DUMMIES
	for entry in layout:
		var piece: BuildPieceData = by_id.get(str(entry.get("piece")))
		var c: Array = entry.get("cell", [])
		if not piece or c.size() != 2:
			push_warning("Recinto: pezzo salvato sconosciuto saltato: %s" % entry)
			continue
		var edge: String = entry.get("edge", "")
		var spot: Variant = Vector2i(int(c[0]), int(c[1])) if edge == "" \
				else Vector3i(int(c[0]), int(c[1]), EDGE_N if edge == "N" else EDGE_W)
		var data: Dictionary = entry.get("data", {}) if entry.get("data") is Dictionary else {}
		if piece.kind == BuildPieceData.Kind.CHEST:
			spot = Vector3i(int(c[0]), int(c[1]), SPOT_CHEST)
		elif piece.kind == BuildPieceData.Kind.STATION:
			spot = Vector3i(int(c[0]), int(c[1]), SPOT_STATION)
		elif piece.kind == BuildPieceData.Kind.DECOR:
			spot = Vector3i(int(c[0]), int(c[1]), SPOT_DECOR)
		if check_grid(piece, spot) == "":   # solo la griglia: lo stato del mondo si ripristina dopo (GameMap)
			place(piece, spot, int(data.get("turn", 0)) % 4)
			if is_chest(spot) and data.get("items") is Array:
				LootContainer.of(chests[spot]).load_saved(data["items"])
			elif is_station(spot) and stations[spot] is CraftingStation:
				(stations[spot] as CraftingStation).load_saved(data)
		else:
			var back := paid_for(piece)
			back.merge(Garden.seeds_of(data.get("plants", [])))
			for key in ["material", "fuel"]:   # quello che una stazione stava lavorando
				var slot := CraftingStation._slot_load(data.get(key))
				if slot.item:
					back[slot.item] = back.get(slot.item, 0) + slot.quantity
			_give_back.call_deferred(back, data.get("items"))   # a mappa pronta: serve sapere dov'è il PG


## Un pezzo salvato che qui non può più stare (regole cambiate, il focolare al suo posto) non si perde: materiali e contenuto
## vanno nello zaino, e quello che non entra a terra accanto al PG.
func _give_back(cost: Dictionary[ItemData, int], items: Variant) -> void:
	var player := get_tree().get_first_node_in_group(&"player") if is_inside_tree() else null
	if not player:
		return
	var slots: Array[Inventory.Slot] = []
	for item in cost:
		var slot := Inventory.Slot.new()
		slot.item = item
		slot.quantity = cost[item]
		slots.append(slot)
	for entry: Variant in items if items is Array else []:
		var slot := LootContainer.read_slot(entry)
		if slot:
			slots.append(slot)
	for slot in slots:
		DeathSacks.spill(player, slot.item, slot.quantity - player.inventory.add_from(slot))
	GameEvents.notice.emit(null, "Base sistemata", "Un pezzo non aveva più posto: ne hai di nuovo i materiali")


## Il focolare sulla casella salvata; altrimenti `hearth_cell`, o la migliore lì vicino (base fatta prima che ci fosse).
func _place_hearth(base: Dictionary) -> void:
	var saved: Variant = base.get("hearth")
	if saved is Array and saved.size() == 2 and in_plot(Vector2i(int(saved[0]), int(saved[1]))):
		hearth_cell = Vector2i(int(saved[0]), int(saved[1]))
	elif base.has("pieces"):
		hearth_cell = _free_hearth_cell(base["pieces"])
	if not hearth:
		hearth = HEARTH.instantiate()
		var piece := BuildPieceData.new()   # per spostarlo come gli altri; non sta in data/build/: non si costruisce
		piece.id = &"hearth"
		piece.display_name = "Focolare"
		piece.kind = BuildPieceData.Kind.HEARTH
		piece.made_of = BuildPieceData.Made.STONE
		hearth.set_meta(&"piece", piece)
		hearth.set_meta(&"turn", 0)
		add_child(hearth)
	_stand_hearth()


func _stand_hearth() -> void:
	hearth.global_transform = cell_transform(hearth_cell).translated(Vector3.DOWN * FLOOR_TOP)
	_pave_hearth()


## Il focolare dentro un pavimento sta su una lastra di pietra, sul prato sulla terra battuta.
func _pave_hearth() -> void:
	if hearth:
		hearth.paved = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(
				func(side: Vector2i) -> bool: return floors.has(hearth_cell + side))


## La casella libera più vicina a `hearth_cell`. Se non ce ne sono: prima un pavimento (torna in materiali), poi davanti a una
## porta (chiuderebbe la casa), mai un baule, una stazione, un albero o una roccia.
func _free_hearth_cell(saved_pieces: Array) -> Vector2i:
	var cost: Dictionary[Vector2i, int] = {}   ## 1 = si perde un pavimento, 2 = davanti a una porta, 4 = c'è altro
	for entry in saved_pieces:
		var c: Array = entry.get("cell", [])
		if c.size() != 2:
			continue
		var cell := Vector2i(int(c[0]), int(c[1]))
		var id := str(entry.get("piece"))
		var edge: String = entry.get("edge", "")
		if edge == "":
			cost[cell] = cost.get(cell, 0) | (1 if id.begins_with("build_floor") else 4)
		elif "_door_" in id:
			for side: Vector2i in [cell, cell + (Vector2i.UP if edge == "N" else Vector2i.LEFT)]:
				cost[side] = cost.get(side, 0) | 2
	for node: Node3D in _map().find_children("*", "StaticBody3D", true, false) if _map() else []:
		if node is ResourceNode and (node as ResourceNode).tool:
			var cell := cell_at(node.global_position)
			cost[cell] = cost.get(cell, 0) | 4
	var best := hearth_cell
	var best_score := [INF, INF]
	for x in cells:
		for z in cells:
			var cell := Vector2i(x, z)
			var score := [float(cost.get(cell, 0)), Vector2(cell - hearth_cell).length()]
			if score < best_score:
				best = cell
				best_score = score
	return best


func _map() -> GameMap:
	return get_parent() as GameMap


## Il PG non deve mai restare bloccato nella base (docs/gameplay.md → «Mai bloccati nella base»): niente pezzo sopra di
## lui e, col pezzo nuovo, dalla sua casella si deve ancora arrivare fuori dal recinto passando fra le caselle (a croce)
## senza attraversare muri (la porta sì) né caselle con un baule, una stazione, il focolare o un arredo (la pelliccia sì).
func _check_player(piece: BuildPieceData, spot: Variant) -> String:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D if is_inside_tree() else null
	if not player:
		return ""
	var at := player.global_position
	if footprint(spot).grow(PLAYER_RADIUS).has_point(Vector2(at.x, at.z)):
		return "Ci sei sopra"
	var start := cell_at(at)
	if not in_plot(start):
		return ""
	var blocked_edge := func(edge: Vector3i) -> bool:
		if edge == spot and piece.kind == BuildPieceData.Kind.WALL:
			return not piece.passable
		return walls.has(edge) and not is_same(edge, lifted) and not walls[edge].get_meta(&"piece").passable
	var blocked_cell := func(cell: Vector2i) -> bool:
		if (cell == hearth_cell and not is_hearth(lifted)) or (is_cell_object(spot) and Vector2i(spot.x, spot.y) == cell):
			return true
		var on: Variant = object_on(cell)
		return on != null and not node_at(on).get_meta(&"piece").passable
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for step in [[Vector2i(0, -1), Vector3i(c.x, c.y, EDGE_N)], [Vector2i(0, 1), Vector3i(c.x, c.y + 1, EDGE_N)],
				[Vector2i(-1, 0), Vector3i(c.x, c.y, EDGE_W)], [Vector2i(1, 0), Vector3i(c.x + 1, c.y, EDGE_W)]]:
			var n: Vector2i = c + step[0]
			if seen.has(n) or blocked_edge.call(step[1]):
				continue
			if not in_plot(n):
				return ""   # fuori dal recinto: c'è una via d'uscita
			if blocked_cell.call(n):
				continue
			seen[n] = true
			todo.append(n)
	return "Ti chiuderesti dentro"


func _has_floor_beside(edge: Vector3i, with: Dictionary) -> bool:
	var other := Vector2i(edge.x, edge.y - 1) if edge.z == EDGE_N else Vector2i(edge.x - 1, edge.y)
	return with.has(Vector2i(edge.x, edge.y)) or with.has(other)


func _changed() -> void:
	_pave_hearth()
	changed.emit()
	SaveGame.save_soon()
