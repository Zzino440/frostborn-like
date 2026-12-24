class_name PlotSnap
## Dove va un pezzo nel recinto quando non glielo si dice alla lettera (docs/gameplay.md → «Dove va il pezzo»): `under` = sotto
## il dito, `best` = da solo, appena scelto o dopo una conferma, `turn_at` = il verso di un arredo. Solo conti sulla griglia:
## cosa si può e cosa no lo dice BasePlot.

const REACH := 3.0                 ## m: il dito prende il posto buono più vicino fin qui; più in là il pezzo sta dov'è puntato, in rosso
const INNER := 0.6                 ## m in più per un muro fra due pavimenti, o al posto di uno che c'è già: solo puntandolo
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]   ## alle spalle di un arredo, per verso


## Il posto per il punto toccato: quello, o il più vicino dove il pezzo sta in piedi.
static func under(plot: BasePlot, piece: BuildPieceData, at: Vector3) -> Variant:
	var best_spot: Variant = plot.spot_at(piece, at)
	var nearest := REACH
	var finger := Vector2(at.x, at.z)
	for spot in _spots(plot, piece, plot.cell_at(at), 2):
		if plot.check_grid(piece, spot) != "":
			continue
		var area := plot.footprint(spot)
		var far := finger.distance_to(finger.clamp(area.position, area.end)) + finger.distance_to(area.get_center()) * 0.01
		if piece.kind == BuildPieceData.Kind.WALL and (_floors_beside(plot, spot) == 2 or plot.walls.has(spot)):
			far += INNER
		if far < nearest:
			nearest = far
			best_spot = spot
	return best_spot


## Il posto migliore senza che nessuno lo indichi. Pavimento: il buco da riempire, poi la fila che si sta facendo. Muro: il
## contorno della casa, seguendo l'ultimo posato; a contorno chiuso una porta o una finestra prende il posto di un muro. Arredo:
## contro un muro, mai davanti a una porta. A parità, il più vicino a `near`. `last` e `before` = gli ultimi due posati (null =
## appena scelto). null = non c'è altro da fare: contorno chiuso.
static func best(plot: BasePlot, piece: BuildPieceData, near: Vector3, last: Variant = null, before: Variant = null) -> Variant:
	var ranked: Array[Array] = []
	for spot in _spots(plot, piece, Vector2i.ONE * (plot.cells / 2), plot.cells / 2):
		if plot.check_grid(piece, spot) != "":
			continue
		var score := -plot.spot_transform(spot).origin.distance_to(near)
		match piece.kind:
			BuildPieceData.Kind.FLOOR:
				score += _floor_score(plot, spot, last, before)
			BuildPieceData.Kind.WALL:
				if not _worth(plot, piece, spot, last):
					continue
				score += _wall_score(plot, spot, last, before)
			_:
				score += _thing_score(plot, piece, Vector2i(spot.x, spot.y))
		ranked.append([score, spot])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for one in ranked:                     # la regola intera costa (la via d'uscita del PG): solo finché ne trova uno buono
		if plot.check(piece, one[1]) == "":
			return one[1]
	return ranked[0][1] if ranked else null


## Il verso che dà le spalle a un muro: quello di adesso se già va, altrimenti il primo buono. Senza muri accanto non cambia.
static func turn_at(plot: BasePlot, cell: Vector2i, turn: int) -> int:
	for i in 4:
		var wall: Node3D = plot.walls.get(_side(cell, (turn + i) % 4))
		if wall and not wall.get_meta(&"piece").passable:
			return (turn + i) % 4
	return turn


## I posti di quella specie nel quadrato di `reach` caselle attorno a `center`.
static func _spots(plot: BasePlot, piece: BuildPieceData, center: Vector2i, reach: int) -> Array:
	var out := []
	for x in range(center.x - reach, center.x + reach + 1):
		for z in range(center.y - reach, center.y + reach + 1):
			if piece.kind == BuildPieceData.Kind.WALL:
				out.append(Vector3i(x, z, BasePlot.EDGE_N))
				out.append(Vector3i(x, z, BasePlot.EDGE_W))
			else:
				out.append(plot.spot_on(piece, Vector2i(x, z)))
	return out


static func _floor_score(plot: BasePlot, cell: Vector2i, last: Variant, before: Variant) -> float:
	var beside := SIDES.filter(func(side: Vector2i) -> bool: return plot.floors.has(cell + side)).size()
	var score := (12.0 if beside > 0 else 0.0) + (6.0 if beside > 1 else 0.0)
	if last != null and absi(cell.x - last.x) + absi(cell.y - last.y) == 1:
		score += 40.0 + (20.0 if beside > 1 else 0.0)
		if before != null and cell - last == last - before:
			score += 10.0
	return score


## Un muro qui si propone da solo. Di seguito a un altro mai fra due pavimenti, a meno di continuare un tramezzo, né al posto di
## quelli che ci sono; appena scelto, al posto di un muro pieno può proporsi una porta o una finestra, mai il contrario.
static func _worth(plot: BasePlot, piece: BuildPieceData, edge: Vector3i, last: Variant) -> bool:
	if plot.walls.has(edge):
		return last == null and plot.walls[edge].get_meta(&"piece").toughness > plot.swap_at(piece, edge).toughness
	return last == null or _floors_beside(plot, edge) == 1 or _goes_on(plot, edge, last)


static func _wall_score(plot: BasePlot, edge: Vector3i, last: Variant, before: Variant) -> float:
	if last == null:
		var joined := plot.walls.keys().any(func(other: Vector3i) -> bool: return _touch(edge, other))
		return (-50.0 if plot.walls.has(edge) else 0.0) + (-100.0 if _floors_beside(plot, edge) == 2 else 0.0) + (6.0 if joined else 0.0)
	if not _touch(edge, last):
		return 0.0
	var score := 45.0 if edge.z == last.z else 40.0      # dritto, se la casa continua
	if before != null and _touch(last, before) and not _touch(edge, before):
		score += 20.0                                    # avanti, non indietro
	return score


static func _thing_score(plot: BasePlot, piece: BuildPieceData, cell: Vector2i) -> float:
	var score := 8.0 if plot.floors.has(cell) != piece.outdoors else 0.0
	var backed := false
	for turn in 4:
		var wall: Node3D = plot.walls.get(_side(cell, turn))
		if wall and wall.get_meta(&"piece").passable:
			score -= 20.0
		elif wall:
			backed = true
	return score + (4.0 if backed and not piece.outdoors else 0.0)


## Il bordo della casella che resta alle spalle di un arredo con quel verso (il davanti dei modelli è +Z).
static func _side(cell: Vector2i, turn: int) -> Vector3i:
	match turn:
		0:
			return Vector3i(cell.x, cell.y, BasePlot.EDGE_N)
		1:
			return Vector3i(cell.x, cell.y, BasePlot.EDGE_W)
		2:
			return Vector3i(cell.x, cell.y + 1, BasePlot.EDGE_N)
	return Vector3i(cell.x + 1, cell.y, BasePlot.EDGE_W)


static func _floors_beside(plot: BasePlot, edge: Vector3i) -> int:
	var other := Vector2i(edge.x, edge.y - 1) if edge.z == BasePlot.EDGE_N else Vector2i(edge.x - 1, edge.y)
	return int(plot.floors.has(Vector2i(edge.x, edge.y))) + int(plot.floors.has(other))


## Un tramezzo che continua dritto quello appena posato.
static func _goes_on(plot: BasePlot, edge: Vector3i, last: Vector3i) -> bool:
	return _floors_beside(plot, last) == 2 and edge.z == last.z and _touch(edge, last)


## I due bordi hanno un capo in comune.
static func _touch(a: Vector3i, b: Vector3i) -> bool:
	return _ends(a).any(func(end: Vector2i) -> bool: return end in _ends(b))


static func _ends(edge: Vector3i) -> Array[Vector2i]:
	var from := Vector2i(edge.x, edge.y)
	return [from, from + (Vector2i.RIGHT if edge.z == BasePlot.EDGE_N else Vector2i.DOWN)]
