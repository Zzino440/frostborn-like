extends SceneTree
## Conto dell'economia (docs/balance.md): per ogni ricetta e pezzo della Costruzione il tempo di lavoro attivo
## (prezzi delle risorse grezze qui sotto) e il tempo passivo delle stazioni; poi i traguardi del ritmo deciso, la Forza di
## ogni grado di equipaggiamento e cosa apre ogni livello di Fama (niente livelli vuoti, niente ricette fuori posto).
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
	&"res_seed_berry": 6.0,
	&"res_seed_fiber": 6.0,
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

var _recipes := {}   ## id del risultato → RecipeData
var _pieces := {}    ## id del pezzo → BuildPieceData
var _all: Array[RecipeData] = []


func _initialize() -> void:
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
