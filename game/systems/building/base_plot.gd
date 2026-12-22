class_name BasePlot
extends Marker3D
## Recinto della base (docs/gameplay.md → "Costruzione della base"): griglia di `cells`×`cells` caselle da CELL m
## centrata su questo nodo, alla sua quota (radura spianata da bake_base_draft.gd --plot).
## Pavimenti sulle caselle, muri sui bordi (N = lato a -Z della casella, W = lato a -X) con un pavimento accanto,
## bauli su una casella con pavimento (spot Vector3i(x, z, SPOT_CHEST), verso 0–3 di 90°, al massimo Hearth.max_chests()),
## stazioni (banco, fucina) su una casella libera, una per tipo (spot Vector3i(x, z, SPOT_STATION), verso come i bauli).
## La scelta di casella e bordo è matematica di griglia sul piano del recinto, non fisica.
## Stato salvato da SaveGame (parte `base`): pezzi {piece, cell, edge, data}; `data` terrà il contenuto dei bauli.
## Personaggio nuovo (nessun pezzo salvato) = `starter_layout`, la casetta iniziale.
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
const PIECE_DIR := "res://data/build/"
const PLAYER_RADIUS := 0.3       ## capsula del PG: un pezzo non si costruisce sopra di lui

@export var cells := 12
@export var pieces: Array[BuildPieceData] = []   ## quello che si costruisce, nell'ordine del pannello; i pezzi nuovi di data/build/ si aggiungono da soli in coda
## Casetta 2×2 col PG che nasce davanti alla porta (sud della casella 5,8): stesso formato del salvataggio.
@export var starter_layout: Array[Dictionary] = [
	{"piece": "build_floor_wood", "cell": [5, 7]}, {"piece": "build_floor_wood", "cell": [6, 7]},
	{"piece": "build_floor_wood", "cell": [5, 8]}, {"piece": "build_floor_wood", "cell": [6, 8]},
	{"piece": "build_wall_wood", "cell": [5, 7], "edge": "N"}, {"piece": "build_wall_wood", "cell": [6, 7], "edge": "N"},
	{"piece": "build_wall_door_wood", "cell": [5, 9], "edge": "N"}, {"piece": "build_wall_wood", "cell": [6, 9], "edge": "N"},
	{"piece": "build_wall_wood", "cell": [5, 7], "edge": "W"}, {"piece": "build_wall_wood", "cell": [5, 8], "edge": "W"},
	{"piece": "build_wall_window_wood", "cell": [7, 7], "edge": "W"}, {"piece": "build_wall_wood", "cell": [7, 8], "edge": "W"},
]

var floors: Dictionary[Vector2i, Node3D] = {}
var walls: Dictionary[Vector3i, Node3D] = {}    ## (x, z, EDGE_N | EDGE_W)
var chests: Dictionary[Vector3i, Node3D] = {}   ## (x, z, SPOT_CHEST); verso nella meta `turn`
var stations: Dictionary[Vector3i, Node3D] = {} ## (x, z, SPOT_STATION); CraftingStation, verso nella meta `turn`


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


## Oggetto che sta su una casella (baule o stazione), non un muro.
static func is_cell_object(spot: Variant) -> bool:
	return is_chest(spot) or is_station(spot)


func edge_transform(edge: Vector3i) -> Transform3D:
	if edge.z == EDGE_N:
		return Transform3D(Basis.IDENTITY, corner() + Vector3((edge.x + 0.5) * CELL, 0, edge.y * CELL))
	return Transform3D(Basis(Vector3.UP, PI / 2), corner() + Vector3(edge.x * CELL, 0, (edge.y + 0.5) * CELL))


## Dove va il pezzo per il punto toccato: casella (Vector2i) per i pavimenti, bordo (Vector3i) per i muri,
## casella col terzo numero SPOT_CHEST per i bauli.
func spot_at(piece: BuildPieceData, world: Vector3) -> Variant:
	match piece.kind:
		BuildPieceData.Kind.FLOOR:
			return cell_at(world)
		BuildPieceData.Kind.CHEST:
			var cell := cell_at(world)
			return Vector3i(cell.x, cell.y, SPOT_CHEST)
		BuildPieceData.Kind.STATION:
			var cell := cell_at(world)
			return Vector3i(cell.x, cell.y, SPOT_STATION)
	return edge_at(world)


## `turn` (0–3, quarti di giro) conta solo per bauli e stazioni.
func spot_transform(spot: Variant, turn := 0) -> Transform3D:
	if is_cell_object(spot):
		return cell_transform(Vector2i(spot.x, spot.y), turn)
	return cell_transform(spot) if spot is Vector2i else edge_transform(spot)


## "" = si può; altrimenti il motivo da mostrare. Il costo lo controlla chi costruisce.
func check(piece: BuildPieceData, spot: Variant) -> String:
	var why := _check_grid(piece, spot)
	if why == "" and piece.kind != BuildPieceData.Kind.FLOOR:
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
	for spots: Array in [floors.keys(), walls.keys(), chests.keys(), stations.keys()]:
		for spot in spots:
			if footprint(spot).grow(radius).has_point(p):
				return true
	return false


## Cheat: via tutti i pezzi, torna la casetta iniziale (niente rimborso).
func reset_pieces() -> void:
	for node in floors.values():
		node.queue_free()
	for node in walls.values():
		node.queue_free()
	for node in chests.values():
		node.queue_free()
	for node in stations.values():
		node.queue_free()
	floors.clear()
	walls.clear()
	chests.clear()
	stations.clear()
	_load({})


func _check_grid(piece: BuildPieceData, spot: Variant) -> String:
	if piece.kind == BuildPieceData.Kind.FLOOR:
		if not in_plot(spot):
			return "Fuori dal recinto"
		return "Occupato" if floors.has(spot) else ""
	if piece.kind == BuildPieceData.Kind.CHEST:
		var cell := Vector2i(spot.x, spot.y)
		if not in_plot(cell):
			return "Fuori dal recinto"
		if chests.has(spot):
			return "Occupato"
		if not floors.has(cell):
			return "Serve un pavimento"
		if stations.has(Vector3i(cell.x, cell.y, SPOT_STATION)):
			return "Occupato"
		var most := Hearth.max_chests()   # di più col focolare più alto (docs/progression.md)
		return "Massimo %d bauli" % most if chests.size() >= most else ""
	if piece.kind == BuildPieceData.Kind.STATION:
		var cell := Vector2i(spot.x, spot.y)
		if not in_plot(cell):
			return "Fuori dal recinto"
		if stations.has(spot) or chests.has(Vector3i(cell.x, cell.y, SPOT_CHEST)):
			return "Occupato"
		for node in stations.values():
			if node.get_meta(&"piece").id == piece.id:
				return "Ne hai già uno"
		return ""
	if not edge_in_plot(spot):
		return "Fuori dal recinto"
	if walls.has(spot):
		return "Occupato"
	return "" if _has_floor_beside(spot, floors) else "Serve un pavimento accanto"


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
		(node as CraftingStation).changed.connect(SaveGame.save_soon)   # coda e uscita si salvano come il resto della base
	else:
		walls[spot] = node
	if _map():
		_map().clear(footprint(spot))
	_changed()


## Pezzo costruito sotto il punto: prima un muro se il dito è vicino al suo bordo, poi baule o stazione, poi il pavimento.
func piece_at(world: Vector3) -> Variant:
	var edge := edge_at(world)
	var l := (world - corner()) / CELL
	var off := absf(l.z - roundf(l.z)) if edge.z == EDGE_N else absf(l.x - roundf(l.x))
	if walls.has(edge) and off < 0.25:
		return edge
	var cell := cell_at(world)
	if chests.has(Vector3i(cell.x, cell.y, SPOT_CHEST)):
		return Vector3i(cell.x, cell.y, SPOT_CHEST)
	if stations.has(Vector3i(cell.x, cell.y, SPOT_STATION)):
		return Vector3i(cell.x, cell.y, SPOT_STATION)
	return cell if floors.has(cell) else null


## "" = si può smantellare; altrimenti il motivo. Baule solo vuoto, stazione senza coda né uscita;
## pavimento non sotto un baule o una stazione.
func removal_block(spot: Variant) -> String:
	if is_chest(spot):
		return "" if LootContainer.of(chests[spot]).is_empty() else "Svuota il baule"
	if is_station(spot):
		return "" if (stations[spot] as CraftingStation).is_idle() else "Svuota la stazione"
	if spot is Vector2i and chests.has(Vector3i(spot.x, spot.y, SPOT_CHEST)):
		return "C'è un baule"
	if spot is Vector2i and stations.has(Vector3i(spot.x, spot.y, SPOT_STATION)):
		return "C'è una stazione"
	return ""


## Pezzi che smantellare `spot` toglierebbe: lui e, per un pavimento, i muri che restano senza pavimento accanto.
func removal(spot: Variant) -> Array:
	if spot is Vector3i:   # muro, baule o stazione
		return [spot]
	var rest := floors.duplicate()
	rest.erase(spot)
	var out := [spot]
	for edge in walls:
		if not _has_floor_beside(edge, rest):
			out.append(edge)
	return out


## Materiali che tornano smantellando `spot` (tutto il pagato dei pezzi tolti, livelli compresi).
func refund(spot: Variant) -> Dictionary[ItemData, int]:
	var total: Dictionary[ItemData, int] = {}
	for s in removal(spot):
		var paid := paid_for(node_at(s).get_meta(&"piece"))
		for item in paid:
			total[item] = total.get(item, 0) + paid[item]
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


## Livello successivo del pezzo in `spot` (null = è già all'ultimo o non si potenzia).
func next_level(spot: Variant) -> BuildPieceData:
	var node := node_at(spot)
	return node.get_meta(&"piece").upgrade if node else null


## Potenzia: il pezzo in `spot` lascia il posto al suo livello successivo (stesso posto e verso). Il costo lo toglie
## chi chiama.
func upgrade(spot: Variant) -> void:
	var old := node_at(spot)
	var next: BuildPieceData = old.get_meta(&"piece").upgrade
	var turn := int(old.get_meta(&"turn"))
	old.queue_free()
	place(next, spot, turn)


func remove(spot: Variant) -> void:
	for s in removal(spot):
		node_at(s).queue_free()
		if s is Vector2i:
			floors.erase(s)
		elif is_chest(s):
			chests.erase(s)
		elif is_station(s):
			stations.erase(s)
		else:
			walls.erase(s)
	_changed()


func node_at(spot: Variant) -> Node3D:
	if is_chest(spot):
		return chests.get(spot)
	if is_station(spot):
		return stations.get(spot)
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
		var data: Dictionary = (node as CraftingStation).to_save()
		data["turn"] = int(node.get_meta(&"turn"))
		out.append({"piece": String(node.get_meta(&"piece").id), "cell": [spot.x, spot.y], "data": data})
	return {"pieces": out}


func _load(base: Dictionary) -> void:
	var by_id := {}
	for piece in pieces:
		var p := piece
		while p:   # anche i livelli sopra, salvati col loro id
			by_id[String(p.id)] = p
			p = p.upgrade
	for entry in base.get("pieces", starter_layout):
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
		if _check_grid(piece, spot) == "":   # solo la griglia: lo stato del mondo si ripristina dopo (GameMap)
			place(piece, spot, int(data.get("turn", 0)) % 4)
			if is_chest(spot) and data.get("items") is Array:
				LootContainer.of(chests[spot]).load_saved(data["items"])
			elif is_station(spot):
				(stations[spot] as CraftingStation).load_saved(data)


func _map() -> GameMap:
	return get_parent() as GameMap


## Il PG non deve mai restare bloccato nella base (docs/gameplay.md → «Mai bloccati nella base»): niente pezzo sopra di
## lui e, col pezzo nuovo, dalla sua casella si deve ancora arrivare fuori dal recinto passando fra le caselle (a croce)
## senza attraversare muri (la porta sì) né caselle con un baule o una stazione.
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
		return walls.has(edge) and not walls[edge].get_meta(&"piece").passable
	var blocked_cell := func(cell: Vector2i) -> bool:
		return (is_cell_object(spot) and Vector2i(spot.x, spot.y) == cell) \
				or chests.has(Vector3i(cell.x, cell.y, SPOT_CHEST)) or stations.has(Vector3i(cell.x, cell.y, SPOT_STATION))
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
	changed.emit()
	SaveGame.save_soon()
