class_name BasePlot
extends Marker3D
## Recinto della base (docs/gameplay.md → "Costruzione della base"): griglia di `cells`×`cells` caselle da CELL m
## centrata su questo nodo, alla sua quota (radura spianata da bake_base_draft.gd --plot).
## Pavimenti sulle caselle, muri sui bordi (N = lato a -Z della casella, W = lato a -X) con un pavimento accanto.
## La scelta di casella e bordo è matematica di griglia sul piano del recinto, non fisica.
## Stato salvato da SaveGame (parte `base`): pezzi {piece, cell, edge, data}; `data` terrà il contenuto dei bauli.
## Personaggio nuovo (nessun pezzo salvato) = `starter_layout`, la casetta iniziale.
## Alberi e rocce in piedi bloccano la casella o il bordo; ceppi e raccoglibili sotto un pezzo nuovo spariscono per
## sempre (GameMap, il genitore).

signal changed

const CELL := 2.0
const FLOOR_TOP := 0.03          ## i pezzi stanno su questa quota sopra il nodo (cima del pavimento)
const EDGE_N := 0
const EDGE_W := 1

@export var cells := 12
@export var pieces: Array[BuildPieceData] = []   ## tutto quello che si costruisce, nell'ordine del pannello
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


func _ready() -> void:
	add_to_group(&"base_plot")
	SaveGame.register_base(to_dict, _load)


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


func cell_transform(cell: Vector2i) -> Transform3D:
	return Transform3D(Basis.IDENTITY, corner() + Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL))


func edge_transform(edge: Vector3i) -> Transform3D:
	if edge.z == EDGE_N:
		return Transform3D(Basis.IDENTITY, corner() + Vector3((edge.x + 0.5) * CELL, 0, edge.y * CELL))
	return Transform3D(Basis(Vector3.UP, PI / 2), corner() + Vector3(edge.x * CELL, 0, (edge.y + 0.5) * CELL))


## Dove va il pezzo per il punto toccato: casella (Vector2i) per i pavimenti, bordo (Vector3i) per i muri.
func spot_at(piece: BuildPieceData, world: Vector3) -> Variant:
	return cell_at(world) if piece.kind == BuildPieceData.Kind.FLOOR else edge_at(world)


func spot_transform(spot: Variant) -> Transform3D:
	return cell_transform(spot) if spot is Vector2i else edge_transform(spot)


## "" = si può; altrimenti il motivo da mostrare. Il costo lo controlla chi costruisce.
func check(piece: BuildPieceData, spot: Variant) -> String:
	var why := _check_grid(piece, spot)
	if why != "" or not _map():
		return why
	var node := _map().obstacle(footprint(spot))
	if node:
		return "C'è una roccia" if node is Deposit else "C'è un albero"
	return ""


## Impronta del pezzo sul piano XZ (x, z globali): la casella, o il bordo con 0,3 m di spessore.
func footprint(spot: Variant) -> Rect2:
	var c := corner()
	if spot is Vector2i:
		return Rect2(c.x + spot.x * CELL, c.z + spot.y * CELL, CELL, CELL)
	if spot.z == EDGE_N:
		return Rect2(c.x + spot.x * CELL, c.z + spot.y * CELL - 0.15, CELL, 0.3)
	return Rect2(c.x + spot.x * CELL - 0.15, c.z + spot.y * CELL, 0.3, CELL)


## Il punto (con un margine) sta sotto un pezzo costruito.
func covers(world: Vector3, radius := 0.0) -> bool:
	var p := Vector2(world.x, world.z)
	for spots: Array in [floors.keys(), walls.keys()]:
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
	floors.clear()
	walls.clear()
	_load({})


func _check_grid(piece: BuildPieceData, spot: Variant) -> String:
	if piece.kind == BuildPieceData.Kind.FLOOR:
		if not in_plot(spot):
			return "Fuori dal recinto"
		return "Occupato" if floors.has(spot) else ""
	if not edge_in_plot(spot):
		return "Fuori dal recinto"
	if walls.has(spot):
		return "Occupato"
	return "" if _has_floor_beside(spot, floors) else "Serve un pavimento accanto"


func place(piece: BuildPieceData, spot: Variant) -> void:
	var node: Node3D = piece.scene.instantiate()
	node.set_meta(&"piece", piece)
	add_child(node)
	node.global_transform = spot_transform(spot)
	if spot is Vector2i:
		floors[spot] = node
	else:
		walls[spot] = node
	if _map():
		_map().clear(footprint(spot))
	_changed()


## Pezzo costruito sotto il punto: prima un muro se il dito è vicino al suo bordo, poi il pavimento.
func piece_at(world: Vector3) -> Variant:
	var edge := edge_at(world)
	var l := (world - corner()) / CELL
	var off := absf(l.z - roundf(l.z)) if edge.z == EDGE_N else absf(l.x - roundf(l.x))
	if walls.has(edge) and off < 0.25:
		return edge
	var cell := cell_at(world)
	return cell if floors.has(cell) else null


## Pezzi che smantellare `spot` toglierebbe: lui e, per un pavimento, i muri che restano senza pavimento accanto.
func removal(spot: Variant) -> Array:
	if spot is Vector3i:
		return [spot]
	var rest := floors.duplicate()
	rest.erase(spot)
	var out := [spot]
	for edge in walls:
		if not _has_floor_beside(edge, rest):
			out.append(edge)
	return out


## Materiali che tornano smantellando `spot` (tutto il costo dei pezzi tolti).
func refund(spot: Variant) -> Dictionary[ItemData, int]:
	var total: Dictionary[ItemData, int] = {}
	for s in removal(spot):
		var piece: BuildPieceData = node_at(s).get_meta(&"piece")
		for item in piece.cost:
			total[item] = total.get(item, 0) + piece.cost[item]
	return total


func remove(spot: Variant) -> void:
	for s in removal(spot):
		node_at(s).queue_free()
		if s is Vector2i:
			floors.erase(s)
		else:
			walls.erase(s)
	_changed()


func node_at(spot: Variant) -> Node3D:
	return floors.get(spot) if spot is Vector2i else walls.get(spot)


func to_dict() -> Dictionary:
	var out := []
	for cell in floors:
		out.append({"piece": String(floors[cell].get_meta(&"piece").id), "cell": [cell.x, cell.y], "data": {}})
	for edge in walls:
		out.append({"piece": String(walls[edge].get_meta(&"piece").id), "cell": [edge.x, edge.y],
				"edge": "N" if edge.z == EDGE_N else "W", "data": {}})
	return {"pieces": out}


func _load(base: Dictionary) -> void:
	var by_id := {}
	for piece in pieces:
		by_id[String(piece.id)] = piece
	for entry in base.get("pieces", starter_layout):
		var piece: BuildPieceData = by_id.get(str(entry.get("piece")))
		var c: Array = entry.get("cell", [])
		if not piece or c.size() != 2:
			push_warning("Recinto: pezzo salvato sconosciuto saltato: %s" % entry)
			continue
		var edge: String = entry.get("edge", "")
		var spot: Variant = Vector2i(int(c[0]), int(c[1])) if edge == "" \
				else Vector3i(int(c[0]), int(c[1]), EDGE_N if edge == "N" else EDGE_W)
		if _check_grid(piece, spot) == "":   # solo la griglia: lo stato del mondo si ripristina dopo (GameMap)
			place(piece, spot)


func _map() -> GameMap:
	return get_parent() as GameMap


func _has_floor_beside(edge: Vector3i, with: Dictionary) -> bool:
	var other := Vector2i(edge.x, edge.y - 1) if edge.z == EDGE_N else Vector2i(edge.x - 1, edge.y)
	return with.has(Vector2i(edge.x, edge.y)) or with.has(other)


func _changed() -> void:
	changed.emit()
	SaveGame.save_soon()
