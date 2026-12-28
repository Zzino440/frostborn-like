extends SceneTree
## Dalla partita nuova al finale, senza muri: parte a mani vuote col focolare spento e apre, un giro alla volta, tutto quello
## che si può davvero ottenere con ciò che si ha (nodi, nemici, bauli, ricette, stazioni, gradini del focolare, tumuli).
## Se qualcosa resta chiuso per sempre (un materiale che nessuno dà, una ricetta che chiede una stazione che chiede quella
## ricetta…) lo dice. Non guarda tempi e quantità: per quelli c'è balance_report.gd (docs/progression.md → «Il giro»).
##   timeout 90 godot --headless --path . --script tools/godot/test_progression.gd      → PROGRESSION ok
## Con `-- --quiet` stampa solo il risultato.

var _have := {}          ## id degli oggetti ottenibili → giro in cui sono arrivati
var _stations := {}      ## id delle stazioni che si possono costruire
var _tools := {}         ## famiglia dell'attrezzo → gradino migliore
var _hearth := 0
var _kings := 0
var _turn := 0
var _new: Array[String] = []
var _missing := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var items := _load_all("res://data/items/")
	var recipes := _load_all("res://data/recipes/")
	var pieces := _load_all("res://data/build/")
	var hearth := _load_all("res://data/hearth/")
	hearth.sort_custom(func(a: Resource, b: Resource) -> bool: return a.level < b.level)
	var raids := _load_all("res://data/raids/")
	var feats := _load_all("res://data/feats/")
	var places := _load_all("res://data/places/")
	var sources := {}   # luogo → cosa c'è (letto una volta: istanziare una mappa costa)
	for place: Resource in places:
		if place.map_scene:
			sources[place.id] = _sources(place)
	while _turn < 60:
		_turn += 1
		_new = []
		for place: Resource in places:
			if place.map_scene and _kings >= place.kings_needed:
				_visit(place, sources[place.id], sources, places)
		for recipe: Resource in recipes:
			_craft(recipe, pieces)
		for raid: Resource in raids:   # gli assalti danno il loro stendardo, dal gradino che li apre
			if _hearth >= maxi(raid.level, 2):
				for item: Resource in raid.first_prize.keys() + raid.spoils.keys():
					_obtain(item.id)
		for place: Resource in places:   # otto tacche in una terra (Notches): il suo stendardo; serve anche un giuramento, gradino 6
			if place.landmark != "" and _kings >= place.kings_needed and _have.has(place.harvest.id) and _hearth >= 6:
				_obtain(StringName("build_banner_" + String(place.id).trim_prefix("place_")))
		for feat: Resource in feats:   # l'oro di un'impresa; i nomi veri cominciano a tornare dopo il primo re (Fifty)
			if feat.trophy and (feat.event != &"named" or _kings >= 1):
				_obtain(feat.trophy.id)
		if _hearth < hearth.size():
			var next: Resource = hearth[_hearth]
			if next.cost.keys().all(func(item: Resource) -> bool: return _have.has(item.id)) and (next.king == &"" or _king_number(next.king) <= _kings):
				_hearth += 1
				_stations[&"hearth"] = true   # sul fuoco acceso si cuoce a mano
				_new.append("FOCOLARE %d" % _hearth)
		if _new.is_empty():
			break
		if not "--quiet" in OS.get_cmdline_user_args():
			print("giro %2d: %s" % [_turn, ", ".join(_new)])
	_check(_hearth == hearth.size(), "il focolare si ferma al gradino %d" % _hearth)
	_check(_kings == 4, "si abbattono solo %d re" % _kings)
	for item: Resource in items:
		_check(_have.has(item.id), "nessuno dà mai «%s» (%s)" % [item.display_name, item.id])
	for recipe: Resource in recipes:
		var lacks: Array = recipe.ingredients.keys().filter(func(item: Resource) -> bool: return not _have.has(item.id))
		_check(lacks.is_empty(), "ricetta impossibile: %s" % recipe.result.display_name)
		_check(recipe.station == &"" or _stations.has(recipe.station), "ricetta senza la sua stazione: %s chiede %s" % [recipe.result.display_name, recipe.station])
	for piece: Resource in pieces:
		var lacks: Array = piece.cost.keys().filter(func(item: Resource) -> bool: return not _have.has(item.id))
		_check(lacks.is_empty() and piece.unlock_tier <= hearth.size(), "pezzo impossibile: %s" % piece.display_name)
	for place: Resource in places:
		_check(place.map_scene != null, "luogo senza mappa: %s" % place.title)
	print("PROGRESSION ok" if _missing == 0 else "PROGRESSION %d blocchi" % _missing)
	quit(1 if _missing else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_missing += 1
		print("NO  " + what)


func _king_number(id: StringName) -> int:
	return [&"enemy_king_hunter", &"enemy_king_smith", &"enemy_king_frost", &"enemy_king_nameless"].find(id) + 1


## In un luogo aperto si prende ciò che gli attrezzi permettono; un tumulo si affronta se nel suo anello c'è una terra aperta
## (i sigilli li portano i nemici di lì).
func _visit(place: Resource, found: Dictionary, sources: Dictionary, places: Array) -> void:
	if place.kind == PlaceData.Kind.BARROW:
		var ring := places.any(func(other: Resource) -> bool:
			return other.kind != PlaceData.Kind.BARROW and other.difficulty == place.difficulty and sources.has(other.id) and _kings >= other.kings_needed)
		if not ring and place.king != &"enemy_king_nameless":
			return
		if _king_number(place.king) == _kings + 1:
			_kings += 1
			_new.append("RE %d (%s)" % [_kings, place.title])
	for id: StringName in found:
		var needs: Array = found[id]   # [famiglia, gradino]
		if needs[0] == 0 or _tools.get(needs[0], 0) >= needs[1]:
			_obtain(id)
	for plant in _load_all("res://data/plants/"):   # i semi escono dai cespugli e dai ciuffi
		if _have.has(plant.gives.id):
			_obtain(plant.seed_item.id)


func _craft(recipe: Resource, pieces: Array) -> void:
	if _have.has(recipe.result.id) or (recipe.station != &"" and not _stations.has(recipe.station)):
		return
	if not recipe.ingredients.keys().all(func(item: Resource) -> bool: return _have.has(item.id)):
		return
	for piece: Resource in pieces:   # un arredo si crea solo se il focolare lo permette
		if piece.cost.has(recipe.result) and piece.unlock_tier > _hearth:
			return
	_obtain(recipe.result.id)
	if recipe.result.tool_family != 0:
		_tools[recipe.result.tool_family] = maxi(_tools.get(recipe.result.tool_family, 0), recipe.result.tool_tier)
	for piece: Resource in pieces:
		if piece.cost.has(recipe.result) and piece.scene:
			var node: Node = piece.scene.instantiate()
			if &"station" in node:
				_stations[node.station] = true
				_new.append("STAZIONE %s" % node.station)
			node.free()


func _obtain(id: StringName) -> void:
	if not _have.has(id):
		_have[id] = _turn
		_new.append(id)


## Cosa dà una mappa: id dell'oggetto → [famiglia dell'attrezzo, gradino]. Guarda i nodi già messi (base, stanze) e tutte le
## scene che il suo ZoneProps può mettere, più i bauli.
func _sources(place: Resource) -> Dictionary:
	var out := {}
	var map: Node = place.map_scene.instantiate()
	var props := map.get_node_or_null(^"Props")
	_scan(map, out)
	if props:
		for property in props.get_property_list():
			if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				continue
			var value: Variant = props.get(property.name)
			for thing: Variant in (value if value is Array else [value]):
				if thing is PackedScene:
					var node: Node = thing.instantiate()
					_scan(node, out)
					node.free()
				elif thing is ItemData and str(property.name).begins_with("chest"):
					out[thing.id] = [0, 0]
		if &"TREES" in props:
			for scene: PackedScene in props.TREES:
				var tree: Node = scene.instantiate()
				_scan(tree, out)
				tree.free()
		if &"rocks" in props and props.rocks > 0:
			var rock: Node = load("res://game/world/rock/rock.tscn").instantiate()
			_scan(rock, out)
			rock.free()
		for scene_path: String in ["pickup_branch", "pickup_stone"]:
			var pickup: Node = load("res://game/world/pickup/%s.tscn" % scene_path).instantiate()
			_scan(pickup, out)
			pickup.free()
	if place.kind == PlaceData.Kind.BARROW and map.data:   # baule del re e bauli delle stanze (BarrowData)
		for item: Resource in map.data.king_loot.keys() + map.data.side_loot.keys() + map.data.uniques + [map.data.trophy]:
			if item:
				out[item.id] = [0, 0]
		_check(place.king_loot == map.data.king_loot.keys() and place.chests == map.data.uniques, "%s: sulla mappa del mondo il bottino del re è un altro" % place.title)
		_check(not map.data.uniques.is_empty(), "%s: il re non ha un pezzo suo" % place.title)
	var crypts: Dictionary = load("res://game/world/crypt/crypt.gd").BY_RING   # sotto ogni terra può esserci una cripta: il baule del morto col nome
	if place.kind != PlaceData.Kind.BARROW and crypts.has(place.difficulty):
		for item: Resource in crypts[place.difficulty].king_loot:
			out[item.id] = [0, 0]
	if place.king != &"":
		var king: Resource = load("res://data/enemies/%s.tres" % place.king)
		_check(root.get_node(^"Saga").king_name(place.king) == king.display_name, "%s: nei pannelli ha un altro nome" % king.display_name)
		for item: Resource in king.drops.keys() + king.chance_drops.keys():
			out[item.id] = [0, 0]
	map.free()
	return out


func _scan(node: Node, out: Dictionary) -> void:
	for child: Node in [node] + node.find_children("*", "", true, false):
		if &"deposit" in child and child.deposit:   # giacimento: i numeri arrivano dai dati solo nel suo _ready
			_offer(out, child.deposit.drop, child.tool, child.deposit.tier)
			_offer(out, child.deposit.extra_drop, child.tool, child.deposit.tier)
		elif &"drop_per_hit" in child:
			_offer(out, child.drop, child.tool, child.tier)
			_offer(out, child.extra_drop, child.tool, child.tier)
		elif &"data" in child and child.data and &"chance_drops" in child.data:
			for item: Resource in child.data.drops.keys() + child.data.chance_drops.keys():
				_offer(out, item, null, 0)


func _offer(out: Dictionary, item: Resource, tool: Resource, tier: int) -> void:
	if not item:
		return
	var needs := [tool.tool_family if tool else 0, tier if tool else 0]
	if not out.has(item.id) or out[item.id][1] > needs[1]:
		out[item.id] = needs


func _load_all(dir: String) -> Array:
	var out := []
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with("/"):
			out.append_array(_load_all(dir + file))
		elif file.ends_with(".tres"):
			out.append(load(dir + file))
	return out
