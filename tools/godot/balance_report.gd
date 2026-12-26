extends SceneTree
## Conto dell'economia (docs/balance.md): per ogni ricetta e pezzo della Costruzione il tempo di lavoro attivo
## (prezzi delle risorse grezze qui sotto) e il tempo passivo delle stazioni; poi i traguardi del ritmo deciso, la Forza di
## ogni grado di equipaggiamento e cosa apre ogni livello di Fama (niente livelli vuoti, niente ricette fuori posto);
## quanto valgono i bauli di una visita, terra per terra, e che quota sono di quello che la visita rende; quanto la cambia un
## presagio e in quante visite si prende il materiale della sua tacca; quanto se ne va in riparazioni; infine quanto coprono gli
## aiuti di casa, orto e taglialegna (regola 7).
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
	&"res_mushroom_base": 3.0,
	&"res_mushroom_red": 12.0,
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
	["Vestiti del battitore", {&"studded": 1}, 13.0, 20.0],
	["Vestiti del veterano", {&"bulwark": 1}, 13.0, 20.0],
	["Vestiti dell'esploratore", {&"explorer": 1}, 34.0, 52.0],
	["Vestiti del corvo", {&"raven": 1}, 34.0, 52.0],
	["Vestiti del custode", {&"runekeeper": 1}, 90.0, 130.0],
	["Vestiti del signore dei lupi", {&"wolf": 1}, 90.0, 130.0],
	["Vestiti dello jarl", {&"jarl": 1}, 90.0, 130.0],
	["Lancia d'osso", {&"weapon_spear_bone": 1}, 1.5, 4.0],
	["Arma di ferro", {&"weapon_sword_steel": 1}, 5.0, 12.0],
	["Seax di ferro", {&"weapon_seax_iron": 1}, 5.0, 12.0],
	["Arco di tasso", {&"weapon_bow_base": 1}, 1.5, 3.0],
	["Arco di corno", {&"weapon_bow_horn": 1}, 5.0, 12.0],
	["Arco del corvo", {&"weapon_bow_raven": 1}, 15.0, 32.0],
	["Arma del guardiano", {&"weapon_sword_warden": 1}, 15.0, 32.0],
	["Arma del custode", {&"weapon_sword_runekeeper": 1}, 38.0, 75.0],
	["Attrezzo rinforzato", {&"tool_pickaxe_hard": 1}, 15.0, 28.0],
	["Zaino di cuoio", {&"bag_backpack_hide": 1}, 4.0, 8.0],
	["Zaino del guardiano", {&"bag_backpack_warden": 1}, 7.0, 12.0],
	["Zaino del custode", {&"bag_backpack_runekeeper": 1}, 12.0, 20.0],
]

const PIECES := ["helmet", "coat", "bracers", "trousers", "boots"]
## Gradi di equipaggiamento: vestiti (più d'uno = si sceglie), armi, Forza dell'insieme (la stessa con ogni arma del grado) e livelli di Fama con cui
## si gioca l'anello di terre che li dà (docs/progression.md): le ricette del grado stanno tutte lì dentro, così un pezzo si
## apre quando i suoi materiali si trovano già, e il grado è finito prima dell'anello dopo.
const TIERS := [
	[["hunter"], [&"weapon_spear_bone", &"weapon_bow_base"], 20, 1, 7],
	[["studded", "bulwark"], [&"weapon_sword_steel", &"weapon_seax_iron", &"weapon_axe_war", &"weapon_bow_horn"], 40, 7, 12],
	[["explorer", "raven"], [&"weapon_spear_warden", &"weapon_sword_warden", &"weapon_axe_warden", &"weapon_bow_raven"], 60, 12, 18],
	[["runekeeper", "wolf", "jarl"], [&"weapon_spear_runekeeper", &"weapon_sword_runekeeper", &"weapon_axe_runekeeper"], 80, 18, 25],
]
const GROWING := 25          ## livelli che devono aprire qualcosa (Progress.GROWING)
## Danno al secondo di un'arma tenendo premuto, per grado (docs/balance.md → «Armi»): dalla lancia di legno, +30% a ogni grado,
## con qualunque arma. Chi è lento colpisce più forte, chi è largo ne prende di più: a parità di grado nessuna arma è uno sbaglio.
## Armi che si trovano soltanto (lo scrigno di un re) → il loro grado, da 0.
const UNIQUES := {&"weapon_hammer_smith": 3}
const FIRST_WEAPON := &"weapon_spear_base"
const WEAPON_STEP := 1.3
const WEAPON_SPREAD := 0.07  ## scarto ammesso dalla scala
const FROM_AFAR := 0.85      ## quota della scala per un arco: chi tira sta al sicuro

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
const OMEN_WORTH := [-0.35, 0.35]  ## quanto un presagio può cambiare quello che rende una visita
const GUARDED_WORTH := 90.0  ## un baule sorvegliato dove di solito non ce n'è: il più ricco di quelli misurati
const WANDERER_SHARE := 0.12 ## le borse dei viandanti, per chi li ammazza tutti: mai più di questa quota di una visita
const NOTCH_VISITS := [4.0, 8.0]   ## visite per il materiale della tacca di una terra
const NOTCH_WOOD := 2.0      ## legna: chi viene per quella ne porta via due pile
const BAG_WOOD := 20         ## legna e pietra che ci si porta via da una visita (una pila di ognuna): il resto si lascia lì

## Riparare (docs/balance.md → «Riparare»): quota di quello che costa rifare il pezzo. Attrezzi e armi circa la metà, così lasciarli
## rompere non conviene mai. I vestiti meno: non si rompono, e la parte cara (cristalli, argento, schegge) non si paga due volte.
const MEND_GEAR := [0.4, 0.6]
const MEND_WEAR := [0.2, 0.5]
## Con cosa si gioca ogni terra: vestiti, arma, accetta e piccone.
const WORN_IN := {
	"pine_forest": ["hunter", &"weapon_spear_bone", &"tool_axe_base", &"tool_pickaxe_base"],
	"stone_field": ["studded", &"weapon_sword_steel", &"tool_axe_iron", &"tool_pickaxe_iron"],
	"dark_wood": ["explorer", &"weapon_sword_warden", &"tool_axe_hard", &"tool_pickaxe_hard"],
	"rock_gorge": ["explorer", &"weapon_sword_warden", &"tool_axe_hard", &"tool_pickaxe_hard"],
	"dead_forest": ["runekeeper", &"weapon_sword_runekeeper", &"tool_axe_hard", &"tool_pickaxe_hard"],
	"iron_peaks": ["wolf", &"weapon_axe_runekeeper", &"tool_axe_hard", &"tool_pickaxe_hard"],
}
## Colpi presi da ogni nemico secondo la mano di chi gioca (`fight_cost.gd`, 2026-12-24): chi schiva spende meno.
const TAKEN := {"solo Attacco": 2.4, "normale": 0.9, "brava": 0.35}
const UPKEEP := [0.02, 0.1]                ## quota di una visita che se ne va in riparazioni, con la mano normale

## Aiuti (docs/balance.md → regola 7). Quello che si va a prendere fuori resta fuori: mai in un orto o su una catasta.
const NEVER := [&"res_ore_iron_base", &"res_ore_copper_base", &"res_scrap_iron_base", &"res_silver_barrow", &"res_frost_base", &"res_rune_shard",
	&"res_hide_wolf", &"res_fur_bear", &"res_bone_base", &"res_mushroom_base", &"res_mushroom_red"]
const AID_SHARE := 0.9                     ## quota massima del bisogno nell'atto in cui l'aiuto si completa
const AID_FULL := [4.0, 10.0]              ## ore per riempirsi
const AID_LOADS := [1.0, 5.0]              ## carichi pieni che ripagano il pezzo
## Ipotesi, non misure: ore fra una sessione e l'altra (per sessioni al giorno), uscite a sessione, ore che un'uscita dà agli aiuti
## (una, più i 10 minuti veri).
const GAPS := {1: [24.0], 2: [10.0, 14.0], 4: [4.0, 5.0, 5.0, 10.0]}
const TRIPS := 2
const TRIP_HOURS := 7.0 / 6.0
## Cosa si fa in ogni atto: uscite, pezzi nuovi, gradi di vestiti e pezzi migliorati [nuovo, vecchio già pagato], cure e piatti a
## uscita, carne trovata a uscita, fibre a sessione che arrivano già come fune e tessuto dai nemici; ceppo e tettoia, orti; `last`
## = atto in cui si completano, dove vale AID_SHARE.
const ACTS := [
	{name = "I", trips = 16, make = {&"hearth_1": 1, &"hearth_2": 1, &"hearth_3": 1, &"tool_pickaxe_base": 4, &"tool_axe_base": 3, &"weapon_spear_base": 1,
		&"weapon_spear_bone": 2, &"build_floor_wood": 7, &"build_wall_wood": 11, &"build_chest_wood": 4, &"build_workbench": 1, &"build_forge": 1,
		&"build_tannery": 1, &"build_cauldron": 1, &"build_stool_wood": 1, &"build_table_wood": 1, &"build_rug_fur": 1, &"build_trophy_wolf": 1,
		&"bag_backpack_base": 1, &"bag_backpack_hide": 1, &"tool_pickaxe_iron": 1, &"tool_axe_iron": 1, &"weapon_sword_steel": 1},
		wear = ["", "studded"], better = [], use = {&"con_salve_base": 4.0, &"con_meat_roast": 1.0}, meat = 2.0, from_foes = 15, helpers = false, gardens = 1, last = true},
	{name = "II", trips = 16, make = {&"hearth_4": 1, &"hearth_5": 1, &"build_loom": 1, &"build_anvil": 1, &"build_chest_wood": 2, &"build_floor_plank": 12,
		&"build_wall_log": 14, &"build_banner_wool": 1, &"build_trophy_bear": 1, &"bag_backpack_warden": 1, &"weapon_sword_steel": 1, &"tool_axe_iron": 1},
		wear = ["studded", "explorer"], better = [[&"weapon_sword_warden", &"weapon_sword_steel"], [&"tool_pickaxe_hard", &"tool_pickaxe_iron"], [&"tool_axe_hard", &"tool_axe_iron"]],
		use = {&"con_bandage_base": 3.0, &"con_salve_base": 2.0, &"con_stew_hunter": 1.0, &"con_mead_berry": 0.5}, meat = 5.0, from_foes = 4, helpers = true, gardens = 2, last = true},
	{name = "III", trips = 22, make = {&"hearth_6": 1, &"hearth_7": 1, &"build_rune_altar": 1, &"build_chest_wood": 2, &"build_floor_plank": 8, &"build_wall_log": 10,
		&"bag_backpack_runekeeper": 1, &"weapon_sword_warden": 1},
		wear = ["explorer", "runekeeper"], better = [[&"weapon_sword_runekeeper", &"weapon_sword_warden"]],
		use = {&"con_bandage_base": 4.0, &"con_stew_hunter": 1.0, &"con_mead_berry": 1.0, &"con_broth_bone": 0.5}, meat = 4.5, from_foes = 6, helpers = true, gardens = 2, last = false},
	{name = "dopo", trips = 60, make = {&"build_floor_plank": 20, &"build_wall_log": 24, &"tool_pickaxe_hard": 1, &"tool_axe_hard": 1, &"weapon_sword_runekeeper": 1},
		wear = [], better = [], use = {&"con_bandage_base": 4.0, &"con_stew_hunter": 1.0, &"con_mead_berry": 1.0, &"con_broth_bone": 0.5}, meat = 4.5, from_foes = 6,
		helpers = true, gardens = 2, last = false},
]

var _recipes := {}   ## id del risultato → RecipeData
var _pieces := {}    ## id del pezzo → BuildPieceData
var _all: Array[RecipeData] = []
var _toil := {}      ## terra → {worth, foes, life, wood, ore}: quanto rende una visita e quanto ci si consuma (_chests)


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
	bad += _omens()
	bad += _wanderers()
	bad += _notches()
	bad += _mending()
	bad += _aids()
	print("BALANCE ok" if bad == 0 else "BALANCE %d fuori fascia" % bad)
	quit(0 if bad == 0 else 1)


## Forza di ogni insieme completo e livelli delle sue ricette. Ritorna quanti sono fuori posto.
func _tiers() -> int:
	print("GRADI (Forza con ogni arma, livelli delle ricette)")
	var bad := 0
	for tier in TIERS:
		for outfit: String in tier[0]:
			var parts: Array = PIECES.map(func(piece: String) -> ItemData: return load("res://data/items/wear/wear_%s_%s.tres" % [piece, outfit]))
			var power: int = parts.reduce(func(n: int, item: ItemData) -> int: return n + item.power, 0)
			var paths: Array = PIECES.map(func(piece: String) -> String: return "recipe_wear_%s_%s.tres" % [piece, outfit])
			var ok := true
			for id in tier[1]:
				ok = ok and power + _recipes[id].result.power == tier[2]
				paths.append("recipe_%s.tres" % id)
			var levels: Array = _all.filter(func(r: RecipeData) -> bool: return r.resource_path.get_file() in paths).map(
					func(r: RecipeData) -> int: return r.level)
			ok = ok and levels.min() >= tier[3] and levels.max() <= tier[4]
			bad += 0 if ok else 1
			print("  %-12s Forza %d, livelli %d–%d (terre dal %d al %d) %s" % [outfit, tier[2], levels.min(), levels.max(), tier[3], tier[4],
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
		var found: Array = UNIQUES.keys().filter(func(id: StringName) -> bool: return TIERS[UNIQUES[id]] == tier)
		for id: StringName in tier[1] + found:
			var weapon: ItemData = load("res://data/items/weapons/%s.tres" % id)
			var hurt := _hurt(weapon)
			var ok := absf(hurt / (wanted * (FROM_AFAR if weapon.bow else 1.0)) - 1.0) <= WEAPON_SPREAD
			bad += 0 if ok else 1
			print("  %-24s %5.0f  (scala %.0f) %s" % [id, hurt, wanted, "ok" if ok else "FUORI"])
	return bad


func _hurt(weapon: ItemData) -> float:
	var chain: float = weapon.action.links().reduce(func(sum: float, step: ActionData) -> float: return sum + step.cycle(), 0.0)
	return weapon.attack.damage * weapon.action.blows_per_second() + weapon.attack.embers * EmberPatch.TICKS / chain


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
		var own := 0                         # quanto del materiale della tacca sta nei bauli
		var gear := 0
		for stage: Array in LANDS[land]:
			var reach := {level = stage[0], kings = stage[1], best = {}, made = {}}
			var tier: int = loot.tier_of(place.difficulty, reach)
			if tier > 1:                     # veste già il grado prima, tranne due pezzi: quelli può trovarli
				for piece: String in ["helmet", "trousers"]:
					var item: ItemData = load("res://data/items/wear/wear_%s_%s.tres" % [piece, loot.TIER_WEAR[tier - 1][0]])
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
							own += found.items[item] if item == place.harvest else 0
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
		_toil[land] = _visit_toil(props)
		_toil[land].worth = chests + rest
		_toil[land].own = own / visits
		_toil[land].given = worth.map(func(sum: float) -> float: return sum / visits)
		_toil[land].each = range(4).map(func(kind: int) -> float: return worth[kind] / maxf(count[kind], 1.0) if count[kind] else GUARDED_WORTH)
		map.free()
	return bad


## Cosa si consuma in una visita: nemici e loro vita, colpi d'accetta e di piccone (i nodi della terra e una pila di legna e una di
## pietra, un pezzo a colpo).
func _visit_toil(props: Node) -> Dictionary:
	var out := {foes = 0.0, life = 0.0, wood = float(BAG_WOOD), ore = float(BAG_WOOD)}
	for i in props.enemies.size():
		var enemy: Node = props.enemies[i].instantiate()
		out.foes += _mid(props.enemy_counts[i])
		out.life += enemy.data.max_health * _mid(props.enemy_counts[i])
		enemy.free()
	for i in props.ore_rocks.size():
		out.ore += _node_hits(props.ore_rocks[i]) * (_mid(props.ore_counts[i]) if not props.ore_counts.is_empty() \
				else (props.ore_min + props.ore_max) * 0.5 / props.ore_rocks.size())
	for i in props.rare_trees.size():
		out.wood += _node_hits(props.rare_trees[i]) * _mid(props.rare_tree_counts[i])
	return out


func _node_hits(scene: PackedScene) -> int:
	var node: Node = scene.instantiate()
	var hits: int = (node.deposit if &"deposit" in node and node.deposit else node).hits
	node.free()
	return hits


## Quanto rende una visita col presagio addosso, contro una senza: di più o di meno, mai una via molto più corta. Ritorna quanti sono fuori.
func _omens() -> int:
	print("PRESAGI (quanto rende la visita, in più o in meno; quanti nemici)")
	var rules: GDScript = load("res://game/systems/seasons/omens.gd")
	var bad := 0
	for file in DirAccess.get_files_at("res://data/omens"):
		if not file.ends_with(".tres"):
			continue
		var omen: Resource = load("res://data/omens/" + file)
		var line := PackedStringArray()
		var fine := true
		for land: String in LANDS:
			if not omen.lands.is_empty() and not StringName("place_" + land) in omen.lands:
				continue
			var map: Node = load("res://data/places/place_%s.tres" % land).map_scene.instantiate()
			var props: Node = map.get_node(^"Props")
			var foes := _count_foes(props)
			var chests := [_mid(props.simple_chests), props.guarded_chance, props.good_chance, _mid(props.sacks)]
			rules.dress(props, omen)
			var worth: float = _visit_worth(props) + omen.branches * active(&"res_wood_base")
			var now := [_mid(props.simple_chests), props.guarded_chance, props.good_chance, _mid(props.sacks)]
			var each: Array = _toil[land].each
			var before: float = _toil[land].worth
			for kind in 4:                       # il campo dei predoni ha già il suo baule sorvegliato
				worth += each[kind] * now[kind]
				before += each[kind] * chests[kind] - _toil[land].given[kind]
			var more: float = worth / before - 1.0
			fine = fine and more >= OMEN_WORTH[0] and more <= OMEN_WORTH[1]
			line.append("%s %+.0f%% (%.0f→%.0f)" % [land, more * 100.0, foes, _count_foes(props)])
			map.free()
		bad += 0 if fine else 1
		print("  %-20s %s  %s" % [omen.title, ", ".join(line), "ok" if fine else "FUORI"])
	return bad


## Le borse dei viandanti, con metà di quello che raccolgono lì (di solito li si incontra a metà giro): quanto valgono, e quanto della
## visita per chi li ammazza tutti e per chi risponde solo a chi attacca. Ritorna quante terre sono fuori.
func _wanderers() -> int:
	print("VIANDANTI (una borsa in secondi di lavoro; quota della visita ammazzandoli tutti, o solo chi attacca)")
	var road: GDScript = load("res://game/world/wanderers/wanderers.gd")
	var picked: float = load("res://game/world/wanderers/wanderer.gd").BAG * 0.5 * active(&"res_wood_base")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var bad := 0
	for land: String in LANDS:
		var place: Resource = load("res://data/places/place_%s.tres" % land)
		var map: Node = place.map_scene.instantiate()
		var props: Node = map.get_node(^"Props")
		var worth := 0.0
		for stage: Array in LANDS[land]:
			for n in CHEST_VISITS:
				var found: Dictionary = road.pack(props, place.difficulty, {level = stage[0], kings = stage[1], best = {}, made = {}}, rng)
				for item: ItemData in found.items:
					worth += active(item.id) * found.items[item]
		worth = worth / (CHEST_VISITS * LANDS[land].size()) + picked
		var odds: Dictionary = road.LANDS[place.difficulty]
		var all: float = worth * (odds.one + odds.two) / _toil[land].worth
		var ok: bool = all <= WANDERER_SHARE
		bad += 0 if ok else 1
		print("  %-12s %4.0f s; %4.1f%% tutti, %4.1f%% chi attacca  %s" % [land, worth, all * 100.0, worth * odds.one * odds.foes / _toil[land].worth * 100.0, "ok" if ok else "TROPPO"])
		map.free()
	return bad


func _count_foes(props: Node) -> float:
	var out := 0.0
	for count: Vector2i in props.enemy_counts:
		out += _mid(count)
	return out


## In quante visite si prende il materiale della tacca di una terra (docs/progression.md → «Le terre conosciute»). Ritorna quante sono fuori.
func _notches() -> int:
	print("TACCHE (visite per prendere quello che una terra dà)")
	var bad := 0
	for land: String in LANDS:
		var place: Resource = load("res://data/places/place_%s.tres" % land)
		var map: Node = place.map_scene.instantiate()
		var one: float = _visit_gives(map.get_node(^"Props")).get(place.harvest.id, 0.0) * (NOTCH_WOOD if place.harvest.id == &"res_wood_base" else 1.0) \
				+ _toil[land].own
		var visits: float = place.harvest_count / one
		var ok := visits >= NOTCH_VISITS[0] and visits <= NOTCH_VISITS[1]
		bad += 0 if ok else 1
		print("  %-12s %3d di %-20s %4.1f a visita, %.1f visite  %s" % [land, place.harvest_count, place.harvest.display_name, one, visits, "ok" if ok else "FUORI"])
		map.free()
	return bad


## Quanto costa riparare un pezzo rispetto a rifarlo, e che quota di una visita se ne va in riparazioni con tre mani diverse.
## Ritorna quanti sono fuori.
func _mending() -> int:
	print("RIPARARE (s di lavoro da consumato a nuovo, quota di quello che costa rifarlo)")
	var bad := 0
	for tier: Array in TIERS:
		for outfit: String in tier[0]:
			var parts := _parts(outfit)
			var price: float = parts.reduce(func(sum: float, item: ItemData) -> float: return sum + _mend_price(item), 0.0)
			var uses: int = parts.reduce(func(sum: int, item: ItemData) -> int: return sum + item.durability, 0)
			var share := price / active(StringName(outfit))
			bad += _line(outfit, "%5.0f, %2.0f%%, regge %d colpi" % [price, share * 100.0, uses],
					share >= MEND_WEAR[0] and share <= MEND_WEAR[1] and parts.all(func(item: ItemData) -> bool: return item.durability > 0 and item.mend_with != null))
	for id: StringName in _recipes:
		var item: ItemData = _recipes[id].result
		if item.can_equip() or item.tool_family != ItemData.ToolFamily.NONE:
			var share := _mend_price(item) / active(id)
			bad += _line(id, "%5.0f, %2.0f%%" % [_mend_price(item), share * 100.0], share >= MEND_GEAR[0] and share <= MEND_GEAR[1])
	print("MANUTENZIONE (s a visita: vestiti + arma + attrezzi, su quello che rende)")
	for land: String in WORN_IN:
		var with: Array = WORN_IN[land]
		var visit: Dictionary = _toil[land]
		var a_blow := 0.0                    # quanto costa un colpo preso, in media sui posti dove arriva (Equipment.HITS)
		for item: ItemData in _parts(with[0]):
			a_blow += _mend_price(item) / item.durability * Equipment.HITS.count(item.slot) / float(Equipment.HITS.size())
		var weapon: ItemData = _recipes[with[1]].result
		var arm: float = visit.life / weapon.attack.damage * _mend_price(weapon) / weapon.durability
		var axe: ItemData = _recipes[with[2]].result
		var pick: ItemData = _recipes[with[3]].result
		var tools: float = visit.wood * _mend_price(axe) / axe.durability + visit.ore * _mend_price(pick) / pick.durability
		var words := PackedStringArray()
		var ok := true
		for hand: String in TAKEN:
			var total: float = visit.foes * TAKEN[hand] * a_blow + arm + tools
			words.append("%s %.0f (%.0f%%)" % [hand, total, total / visit.worth * 100.0])
			if hand == "normale":
				ok = total / visit.worth >= UPKEEP[0] and total / visit.worth <= UPKEEP[1]
		bad += _line(land, "%.0f nemici: un colpo preso %.1f, arma %.0f, attrezzi %.0f → %s su %.0f" % [visit.foes, a_blow, arm, tools, ", ".join(words), visit.worth], ok)
	return bad


func _parts(outfit: String) -> Array:
	return PIECES.map(func(piece: String) -> ItemData: return load("res://data/items/wear/wear_%s_%s.tres" % [piece, outfit]))


func _mend_price(item: ItemData) -> float:
	return active(item.mend_with.id) * item.mend_count if item.mend_with else 0.0


func _has_spot(scene: PackedScene) -> bool:
	var node := scene.instantiate()
	var spot := node.has_node(^"ChestSpot")
	node.free()
	return spot


func _visit_worth(props: Node) -> float:
	var gives := _visit_gives(props)
	return gives.keys().reduce(func(sum: float, id: StringName) -> float: return sum + active(id) * gives[id], 0.0)


## Quello che ci si porta via da una visita oltre ai bauli, id → quanti: giacimenti, alberi contati, ciuffi e cespugli, il bottino
## dei nemici, e una pila di legna e una di pietra.
func _visit_gives(props: Node) -> Dictionary:
	var out := {&"res_wood_base": float(BAG_WOOD), &"res_stone_base": float(BAG_WOOD)}
	for i in props.ore_rocks.size():
		_node_gives(props.ore_rocks[i], _mid(props.ore_counts[i]) if not props.ore_counts.is_empty() \
				else (props.ore_min + props.ore_max) * 0.5 / props.ore_rocks.size(), out)
	for i in props.rare_trees.size():
		_node_gives(props.rare_trees[i], _mid(props.rare_tree_counts[i]), out)
	for i in props.extra_pickups.size():
		_node_gives(props.extra_pickups[i], _mid(props.extra_pickup_counts[i]), out)
	for i in props.enemies.size():
		var enemy: Node = props.enemies[i].instantiate()
		for drops: Dictionary in [enemy.data.drops, enemy.data.chance_drops]:
			for item: ItemData in drops:
				out[item.id] = out.get(item.id, 0.0) + drops[item] * _mid(props.enemy_counts[i])
		enemy.free()
	return out


## Minerale o legno pregiato di `many` nodi interi (la pietra di contorno è già nella pila).
func _node_gives(scene: PackedScene, many: float, out: Dictionary) -> void:
	var node: Node = scene.instantiate()
	var from: Object = node.deposit if &"deposit" in node and node.deposit else node
	out[from.drop.id] = out.get(from.drop.id, 0.0) + from.drop_per_hit * from.hits * many
	node.free()


func _mid(count: Vector2i) -> float:
	return (count.x + count.y) * 0.5


## Orto e taglialegna: cosa danno, quanto ci mettono a riempirsi, quando si ripagano e quanta parte del bisogno coprono a ogni
## atto. Ritorna quanti sono fuori dalla regola 7.
func _aids() -> int:
	print("AIUTI (docs/balance.md → regola 7)")
	var bad := 0
	var wood := Woodcutter.WOOD.id
	var gives: Array = PlantData.all().map(func(plant: PlantData) -> StringName: return plant.gives.id)
	for id: StringName in gives + [wood]:
		bad += _line("dà %s" % id, "", not id in NEVER)
	# [pezzo, pezzi l'ora, tetto, valore di un carico]: il ceppo rende i legni in più nel tempo di un carico
	var a_plant := Garden.PLOTS * 3600.0 / Garden.EVERY
	var plants := Garden.PLOTS * Garden.EACH
	var a_wood := 3600.0 / Woodcutter.EVERY
	var quick := a_wood / Woodcutter.QUICK
	var stack := Woodcutter.STACK
	var tall := stack + Woodcutter.SHED
	for row: Array in [
			[&"build_garden", a_plant, plants, plants * active(gives[0])],
			[&"build_woodcutter", a_wood, stack, stack * active(wood)],
			[&"build_chopping_block", quick, stack, stack * (quick / a_wood - 1.0) * active(wood)],
			[&"build_woodshed", quick, tall, Woodcutter.SHED * active(wood)]]:
		var hours: float = row[2] / row[1]
		var loads: float = active(row[0]) / row[3]
		var slow := "" if row[0] == &"build_garden" else ", senza cibo %.1f h" % (hours * Woodcutter.HUNGRY)
		bad += _line(row[0], "pieno in %.1f h%s, ripagato in %.1f carichi" % [hours, slow, loads],
				hours >= AID_FULL[0] and hours <= AID_FULL[1] and loads >= AID_LOADS[0] and loads <= AID_LOADS[1])
	var meal: int = load("res://game/systems/homestead/homestead.gd").FOOD[&"res_meat_wolf"]
	for act: Dictionary in ACTS:
		var need := _need(act)
		var sessions: float = act.trips / float(TRIPS)
		var wood_need: float = need[wood] / sessions
		var plant_need: float = gives.reduce(func(sum: float, id: StringName) -> float: return sum + need[id], 0.0) / sessions - act.from_foes
		for visits: int in GAPS:
			var rate := quick if act.helpers else a_wood
			var cap := tall if act.helpers else stack
			var fed := _per_session(rate, cap, visits)
			var hungry := _per_session(rate / Woodcutter.HUNGRY, cap, visits)
			var plants_got: float = act.gardens * _per_session(a_plant, plants, visits)
			var ok: bool = not act.last or maxf(fed / wood_need, plants_got / plant_need) <= AID_SHARE
			bad += _line("atto %s, %d al giorno" % [act.name, visits], "legna %.0f–%.0f su %.0f (%.0f–%.0f%%), piante %.0f su %.0f (%.0f%%), carne che mangia %.1f su %.1f" % [
					hungry, fed, wood_need, hungry / wood_need * 100.0, fed / wood_need * 100.0, plants_got, plant_need, plants_got / plant_need * 100.0,
					fed / meal, act.meat * TRIPS - need[&"res_meat_wolf"] / sessions], ok)
	return bad


func _line(what: String, how: String, ok: bool) -> int:
	print("  %-24s %s %s" % [what, how, "ok" if ok else "FUORI"])
	return 0 if ok else 1


## Pezzi ritirati a sessione: quelli fatti da un'altra all'altra, più quelli di ogni uscita. Il tetto taglia tutti e due.
func _per_session(an_hour: float, cap: float, visits: int) -> float:
	var total := 0.0
	for gap: float in GAPS[visits]:
		total += minf(cap, gap * an_hour) + TRIPS * minf(cap, TRIP_HOURS * an_hour)
	return total / GAPS[visits].size()


## Materiali grezzi di un atto intero: id → quanti.
func _need(act: Dictionary) -> Dictionary:
	var out := {}
	for id: StringName in PRICES:
		out[id] = 0.0
	for id: StringName in act.make:
		_raw(id, act.make[id], out)
	for id: StringName in act.use:
		_raw(id, act.use[id] * act.trips, out)
	for pair: Array in act.better:
		_raw(pair[0], 1.0, out)
		_raw(pair[1], -1.0, out)
	if not act.wear.is_empty():
		for piece: String in PIECES:
			_raw(StringName("wear_%s_%s" % [piece, act.wear[1]]), 1.0, out)
			if act.wear[0] != "":
				_raw(StringName("wear_%s_%s" % [piece, act.wear[0]]), -1.0, out)
	return out


## Scompone fino alle risorse grezze (le strisce di pelle si fanno: contano come cuoio).
func _raw(id: StringName, quantity: float, out: Dictionary) -> void:
	var cost: Dictionary
	if _recipes.has(id):
		cost = _recipes[id].ingredients
		quantity /= _recipes[id].result_quantity
	elif PRICES.has(id):
		out[id] += quantity
		return
	elif id.begins_with("hearth_"):
		cost = load("res://data/hearth/%s.tres" % id).cost
	else:
		cost = _pieces[id].cost
	for item: ItemData in cost:
		_raw(item.id, cost[item] * quantity, out)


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
	return TIERS.any(func(tier: Array) -> bool: return String(id) in tier[0])


func _sum(items: Dictionary, per: int) -> float:
	var t := 0.0
	for item: ItemData in items:
		t += active(item.id) * items[item]
	return t / per
