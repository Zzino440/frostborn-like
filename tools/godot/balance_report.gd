extends SceneTree
## Conto dell'economia (docs/balance.md): per ogni ricetta e pezzo della Costruzione il tempo di lavoro attivo
## (prezzi delle risorse grezze qui sotto) e il tempo passivo delle stazioni; poi i traguardi del ritmo deciso, la Forza di
## ogni grado di equipaggiamento e cosa apre ogni livello di Fama (niente livelli vuoti, niente ricette fuori posto); infine
## quanto valgono i bauli di una visita, terra per terra, e che quota sono di quello che la visita rende.
## Solo lettura: un contenuto nuovo si controlla rilanciandolo.
##   Godot --headless --path . --script tools/godot/balance_report.gd

## Secondi di lavoro attivo per un pezzo di risorsa grezza (docs/balance.md → «Prezzi»).
const PRICES := {
	&"res_wood_base": 4.5,
	&"res_stone_base": 4.5,
	&"res_ore_iron_base": 40.0,
	&"res_ore_copper_base": 50.0,
	&"res_hide_wolf": 45.0,
	&"res_meat_wolf": 0.0,
	&"res_fiber_base": 3.0,
	&"res_berry_base": 3.0,
	&"res_bone_base": 20.0,
	&"res_resin_base": 20.0,
	&"res_scrap_iron_base": 20.0,
	&"res_leather_strip_base": 15.0,
	&"res_wood_hard": 12.0,
	&"res_fur_bear": 70.0,
	&"res_silver_barrow": 60.0,
	&"res_frost_base": 60.0,
	&"res_rune_shard": 90.0,
}

## Traguardi: nome, cosa serve (id ricetta o pezzo → quanti), fascia di lavoro attivo in minuti. Il lavoro attivo è
## circa metà del tempo di gioco (il resto: camminare, esplorare, combattere, aspettare le stazioni), quindi le fasce
## sono la metà del ritmo deciso (docs/balance.md → «Traguardi»).
const MILESTONES := [
	["Attrezzi di pietra", {&"tool_pickaxe_base": 1, &"tool_axe_base": 1, &"weapon_spear_base": 1}, 1.5, 3.0],
	["Stanza e baule", {&"build_floor_wood": 4, &"build_wall_wood": 8, &"build_chest_wood": 1}, 5.0, 10.0],
	["Banco e fucina", {&"build_workbench": 1, &"build_forge": 1}, 4.0, 10.0],   # la fucina chiede il minerale: dopo la prima Pietraia
	["Piccone di ferro", {&"tool_pickaxe_iron": 1}, 6.0, 12.0],
	["Conceria e piccone", {&"build_tannery": 1, &"tool_pickaxe_iron": 1}, 10.0, 18.0],   # le strisce si fanno alla conceria (gradino 3, 2026-12-21)
	["Telaio e bende", {&"build_loom": 1, &"con_bandage_base": 2}, 8.0, 15.0],   # telaio da metà gioco, gradino 4 (2026-12-21)
	["Primo zaino", {&"build_tannery": 1, &"bag_backpack_base": 1}, 4.0, 10.0],   # obiettivo vicino: conceria per il cuoio; il tessuto prima del telaio viene dai draugr
	["Set di ferro", {&"tool_axe_iron": 1, &"weapon_sword_steel": 1}, 12.0, 30.0],
	["Vestiti da cacciatore", {&"hunter": 1}, 5.0, 8.0],
	["Vestiti borchiati", {&"studded": 1}, 13.0, 20.0],
	["Vestiti del guardiano", {&"warden": 1}, 34.0, 52.0],
	["Vestiti del custode", {&"runekeeper": 1}, 90.0, 130.0],
	["Lancia d'osso", {&"weapon_spear_bone": 1}, 1.5, 4.0],
	["Arma di ferro", {&"weapon_sword_steel": 1}, 5.0, 12.0],
	["Arma del guardiano", {&"weapon_sword_warden": 1}, 15.0, 32.0],
	["Arma del custode", {&"weapon_sword_runekeeper": 1}, 38.0, 75.0],
	["Attrezzo rinforzato", {&"tool_pickaxe_hard": 1}, 15.0, 28.0],
	["Zaino di cuoio", {&"bag_backpack_hide": 1}, 4.0, 8.0],
	["Zaino del guardiano", {&"bag_backpack_warden": 1}, 7.0, 12.0],
	["Zaino del custode", {&"bag_backpack_runekeeper": 1}, 12.0, 20.0],
]

const PIECES := ["helmet", "coat", "bracers", "trousers", "boots"]
## Gradi di equipaggiamento: vestiti, armi, Forza dell'insieme (la stessa con ogni arma del grado) e livelli di Fama con cui
## si gioca l'anello di terre che li dà (docs/progression.md): le ricette del grado stanno tutte lì dentro, così un pezzo si
## apre quando i suoi materiali si trovano già, e il grado è finito prima dell'anello dopo.
const TIERS := [
	["hunter", [&"weapon_spear_bone"], 20, 1, 7],
	["studded", [&"weapon_sword_steel", &"weapon_axe_war"], 40, 7, 12],
	["warden", [&"weapon_spear_warden", &"weapon_sword_warden", &"weapon_axe_warden"], 60, 12, 18],
	["runekeeper", [&"weapon_spear_runekeeper", &"weapon_sword_runekeeper", &"weapon_axe_runekeeper"], 80, 18, 25],
]
const GROWING := 25          ## livelli che devono aprire qualcosa (Progress.GROWING)
## Danno al secondo di un'arma tenendo premuto, per grado (docs/balance.md → «Armi»): dalla lancia di legno, +30% a ogni grado,
## con qualunque arma. Chi è lento colpisce più forte, chi è largo ne prende di più: a parità di grado nessuna arma è uno sbaglio.
const FIRST_WEAPON := &"weapon_spear_base"
const WEAPON_STEP := 1.3
const WEAPON_SPREAD := 0.07  ## scarto ammesso dalla scala

## Bauli: per ogni terra, i punti della partita in cui la si gioca (livello di Fama, re abbattuti).
const LANDS := {
	"pine_forest": [[2, 0], [5, 0], [9, 0]], "stone_field": [[4, 0], [8, 0], [11, 0]],
	"dark_wood": [[12, 1], [15, 1], [17, 1]], "rock_gorge": [[12, 1], [15, 1], [17, 1]],
	"dead_forest": [[18, 2], [20, 2], [23, 2]], "iron_peaks": [[18, 2], [20, 2], [23, 2]],
}
const CHEST_VISITS := 2000   ## visite simulate per ognuno di quei punti
const CHEST_SHARE := 0.28    ## i bauli non danno mai più di questa quota di una visita: un premio, non la via più corta
## Quanto rendevano prima del 2026-12-22 (uno su due visite nelle verdi, quello del luogo unico nelle altre): una visita
## intera non deve rendere oltre CHEST_FASTER in più di allora, o i traguardi si accorciano.
const CHESTS_BEFORE := {"pine_forest": 24.0, "stone_field": 43.0, "dark_wood": 340.0, "rock_gorge": 580.0, "dead_forest": 513.0, "iron_peaks": 766.0}
const CHEST_FASTER := 0.09
const BAG_WOOD := 20         ## legna e pietra che ci si porta via da una visita (una pila di ognuna): il resto si lascia lì

var _recipes := {}   ## id del risultato → RecipeData
var _pieces := {}    ## id del pezzo → BuildPieceData
var _all: Array[RecipeData] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in DirAccess.get_files_at("res://data/recipes"):
		if f.ends_with(".tres"):
			var r: RecipeData = load("res://data/recipes/" + f)
			_all.append(r)
			if not _recipes.has(r.result.id):   # seconda strada per lo stesso prodotto (lingotto dai rottami): conta la prima
				_recipes[r.result.id] = r
	for f in DirAccess.get_files_at("res://data/build"):
		if f.ends_with(".tres"):
			var p: BuildPieceData = load("res://data/build/" + f)
			_pieces[p.id] = p
	print("RICETTE (attivo s / stazione s per pezzo)")
	for id in _recipes:
		var r: RecipeData = _recipes[id]
		print("  %-22s %6.0f  %5.0f%s" % [id, active(id), r.craft_time, "  (%s)" % r.station if r.station else ""])
	print("PEZZI DELLA COSTRUZIONE (attivo s)")
	for id in _pieces:
		print("  %-22s %6.0f" % [id, active(id)])
	print("TRAGUARDI (minuti di lavoro attivo)")
	var bad := 0
	for m in MILESTONES:
		var t := 0.0
		for id in m[1]:
			t += active(id) * m[1][id]
		var ok: bool = t / 60.0 >= m[2] and t / 60.0 <= m[3]
		bad += 0 if ok else 1
		print("  %-20s %5.1f  (%s–%s) %s" % [m[0], t / 60.0, m[2], m[3], "ok" if ok else "FUORI"])
	bad += _tiers()
	bad += _weapons()
	bad += _levels()
	bad += _chests()
	print("BALANCE ok" if bad == 0 else "BALANCE %d fuori fascia" % bad)
	quit(0 if bad == 0 else 1)


## Forza di ogni insieme completo e livelli delle sue ricette. Ritorna quanti sono fuori posto.
func _tiers() -> int:
	print("GRADI (Forza con ogni arma, livelli delle ricette)")
	var bad := 0
	for tier in TIERS:
		var parts: Array = PIECES.map(func(piece: String) -> ItemData: return load("res://data/items/wear/wear_%s_%s.tres" % [piece, tier[0]]))
		var power: int = parts.reduce(func(n: int, item: ItemData) -> int: return n + item.power, 0)
		var paths: Array = PIECES.map(func(piece: String) -> String: return "recipe_wear_%s_%s.tres" % [piece, tier[0]])
		var ok := true
		for id in tier[1]:
			ok = ok and power + _recipes[id].result.power == tier[2]
			paths.append("recipe_%s.tres" % id)
		var levels: Array = _all.filter(func(r: RecipeData) -> bool: return r.resource_path.get_file() in paths).map(
				func(r: RecipeData) -> int: return r.level)
		ok = ok and levels.min() >= tier[3] and levels.max() <= tier[4]
		bad += 0 if ok else 1
		print("  %-12s Forza %d, livelli %d–%d (terre dal %d al %d) %s" % [tier[0], tier[2], levels.min(), levels.max(), tier[3], tier[4],
				"ok" if ok else "FUORI"])
	return bad


## Danno al secondo di ogni arma: ogni grado deve picchiare più del precedente. Ritorna quante sono fuori scala.
func _weapons() -> int:
	print("ARMI (danno al secondo tenendo premuto)")
	var bad := 0
	var wanted := _hurt(_recipes[FIRST_WEAPON].result)
	print("  %-24s %5.0f" % [FIRST_WEAPON, wanted])
	for tier in TIERS:
		wanted *= WEAPON_STEP
		for id in tier[1]:
			var hurt := _hurt(_recipes[id].result)
			var ok := absf(hurt / wanted - 1.0) <= WEAPON_SPREAD
			bad += 0 if ok else 1
			print("  %-24s %5.0f  (scala %.0f) %s" % [id, hurt, wanted, "ok" if ok else "FUORI"])
	return bad


func _hurt(weapon: ItemData) -> float:
	return weapon.attack.damage / (weapon.action.chain_at - weapon.action.chain_from)


## Cosa apre ogni livello: ricette e, dal 3 in su uno sì e uno no, una runa. Ritorna quanti livelli non aprono niente.
func _levels() -> int:
	print("LIVELLI DI FAMA (ricette che si aprono)")
	var bad := 0
	for level in range(1, GROWING + 1):
		var names := PackedStringArray()
		if level >= 3 and level % 2 == 1:
			names.append("una runa")
		for r in _all:
			if r.level == level:
				names.append(r.result.display_name)
		bad += 1 if names.is_empty() else 0
		print("  %2d  %s" % [level, ", ".join(names) if not names.is_empty() else "NIENTE"])
	return bad


## Quanto rendono i bauli e i sacchi di una visita, in secondi di lavoro attivo, e che quota sono del tutto. Un'arma o un
## attrezzo consumati contano interi: finiscono lo stesso dentro il pezzo del grado dopo. Ritorna quante terre rendono troppo.
func _chests() -> int:
	print("BAULI (secondi di lavoro attivo a visita: semplici + sorvegliati + buoni + sacchi, su quello che rende la visita)")
	var loot: GDScript = load("res://game/world/zones/chests/chest_loot.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad := 0
	for land: String in LANDS:
		var place: Resource = load("res://data/places/place_%s.tres" % land)
		var map: Node = place.map_scene.instantiate()   # fuori dall'albero: niente si dispone, si leggono solo le tabelle
		var props: Node = map.get_node(^"Props")
		var camp: bool = props.landmarks.any(func(scene: PackedScene) -> bool: return _has_spot(scene))
		var worth := [0.0, 0.0, 0.0, 0.0]
		var count := [0, 0, 0, 0]
		var gear := 0
		for stage: Array in LANDS[land]:
			var reach := {level = stage[0], kings = stage[1], best = {}, made = {}}
			var tier: int = loot.tier_of(place.difficulty, reach)
			if tier > 1:                     # veste già il grado prima, tranne due pezzi: quelli può trovarli
				for piece: String in ["helmet", "trousers"]:
					var item: ItemData = load("res://data/items/wear/wear_%s_%s.tres" % [piece, loot.TIER_WEAR[tier - 1]])
					reach.best[item.slot] = item.power
			for n in CHEST_VISITS:
				for kind in 4:
					var many := 0
					match kind:
						0: many = rng.randi_range(props.simple_chests.x, props.simple_chests.y)
						1: many = 1 if camp or rng.randf() < props.guarded_chance else 0
						2: many = 1 if rng.randf() < props.good_chance else 0
						3: many = rng.randi_range(props.sacks.x, props.sacks.y)
					for k in many:
						var found: Dictionary = loot.contents(kind, props, place.difficulty, reach, rng)
						count[kind] += 1
						for item: ItemData in found.items:
							worth[kind] += active(item.id) * found.items[item]
							gear += 1 if item.kind != ItemData.Kind.RESOURCE and item.max_stack == 1 else 0
		var visits: float = CHEST_VISITS * LANDS[land].size()
		var chests := 0.0
		var line := PackedStringArray()
		for kind in 4:
			chests += worth[kind] / visits
			line.append("%.2f × %.0f" % [count[kind] / visits, worth[kind] / maxf(count[kind], 1.0)])
		var rest := _visit_worth(props)
		var share := chests / (chests + rest)
		var faster: float = (chests - CHESTS_BEFORE[land]) / (rest + CHESTS_BEFORE[land])
		var ok: bool = share <= CHEST_SHARE and faster <= CHEST_FASTER
		bad += 0 if ok else 1
		print("  %-12s %s = %3.0f su %4.0f: %2.0f%%, visita %+.0f%%, un pezzo pronto ogni %.0f visite  %s" % [land, " + ".join(line), chests, chests + rest,
				share * 100.0, faster * 100.0, visits / maxf(gear, 1.0), "ok" if ok else "TROPPO"])
		map.free()
	return bad


func _has_spot(scene: PackedScene) -> bool:
	var node := scene.instantiate()
	var spot := node.has_node(^"ChestSpot")
	node.free()
	return spot


## Quello che ci si porta via da una visita oltre ai bauli: giacimenti, alberi contati, ciuffi e cespugli, il bottino dei
## nemici, e una pila di legna e una di pietra.
func _visit_worth(props: Node) -> float:
	var total := 2.0 * BAG_WOOD * float(PRICES[&"res_wood_base"])
	for i in props.ore_rocks.size():
		total += _node_worth(props.ore_rocks[i]) * (_mid(props.ore_counts[i]) if not props.ore_counts.is_empty() \
				else (props.ore_min + props.ore_max) * 0.5 / props.ore_rocks.size())
	for i in props.rare_trees.size():
		total += _node_worth(props.rare_trees[i]) * _mid(props.rare_tree_counts[i])
	for i in props.extra_pickups.size():
		total += _node_worth(props.extra_pickups[i]) * _mid(props.extra_pickup_counts[i])
	for i in props.enemies.size():
		var enemy: Node = props.enemies[i].instantiate()
		var one := 0.0
		for item: ItemData in enemy.data.drops:
			one += _price(item) * enemy.data.drops[item]
		for item: ItemData in enemy.data.chance_drops:
			one += _price(item) * enemy.data.chance_drops[item]
		total += one * _mid(props.enemy_counts[i])
		enemy.free()
	return total


## Minerale o legno pregiato di un nodo intero (la pietra di contorno è già nella pila).
func _node_worth(scene: PackedScene) -> float:
	var node: Node = scene.instantiate()
	var from: Object = node.deposit if &"deposit" in node and node.deposit else node
	var worth: float = _price(from.drop) * from.drop_per_hit * from.hits
	node.free()
	return worth


func _price(item: ItemData) -> float:
	return active(item.id)


func _mid(count: Vector2i) -> float:
	return (count.x + count.y) * 0.5


## Tempo attivo di un pezzo: prezzo se grezzo, altrimenti somma degli ingredienti (ricetta o costo del pezzo).
func active(id: StringName) -> float:
	if PRICES.has(id):
		return PRICES[id]
	if _is_outfit(id):
		var t := 0.0
		for r in _all:
			if r.resource_path.get_file().begins_with("recipe_wear_") and r.resource_path.get_basename().ends_with("_" + id):
				t += _sum(r.ingredients, 1)
		return t
	if _recipes.has(id):
		var r: RecipeData = _recipes[id]
		return _sum(r.ingredients, r.result_quantity)
	if _pieces.has(id):   # un arredo costa sé stesso: senza ricetta è un premio (le pietre dei re) e non chiede lavoro
		return _sum(_pieces[id].cost, 1) if _pieces[id].cost.keys()[0].id != id else 0.0
	push_error("balance_report: prezzo mancante per %s" % id)
	return 0.0


func _is_outfit(id: StringName) -> bool:
	return TIERS.any(func(tier: Array) -> bool: return tier[0] == String(id))


func _sum(items: Dictionary, per: int) -> float:
	var t := 0.0
	for item: ItemData in items:
		t += active(item.id) * items[item]
	return t / per
