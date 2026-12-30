extends SceneTree
## Conto dell'economia (docs/balance.md): per ogni ricetta e pezzo della Costruzione il tempo di lavoro attivo
## (prezzi delle risorse grezze qui sotto) e il tempo passivo delle stazioni; poi i traguardi del ritmo deciso, la Forza di
## ogni grado di equipaggiamento e cosa apre ogni livello di Fama (niente livelli vuoti, niente ricette fuori posto);
## quanto valgono i bauli di una visita, terra per terra, e che quota sono di quello che la visita rende; quanto la cambia un
## presagio e in quante visite si prende il materiale della sua tacca; quante uscite chiede al minimo ogni atto, contando quello che
## le sue terre danno davvero (OFFERTA); quanto fa aspettare ogni stazione (GIRO); quanto se ne va in riparazioni; infine quanto coprono gli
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
	&"res_ring_iron": 60.0,
}

## Traguardi: nome, cosa serve (id ricetta o pezzo → quanti), fascia di lavoro attivo in minuti. Il lavoro attivo è
## circa metà del tempo di gioco (il resto: camminare, esplorare, combattere, aspettare le stazioni), quindi le fasce
## sono la metà del ritmo deciso (docs/balance.md → «Traguardi»). Quanto un materiale è raro qui non si vede: lo dice OFFERTA.
const MILESTONES := [
	["Attrezzi di pietra", {&"tool_pickaxe_base": 1, &"tool_axe_base": 1, &"weapon_spear_base": 1}, 1.5, 3.0],
	["Stanza e baule", {&"build_floor_wood": 4, &"build_wall_wood": 8, &"build_chest_wood": 1}, 5.0, 10.0],
	["Banco e fucina", {&"build_workbench": 1, &"build_forge": 1}, 6.0, 11.0],   # la fucina chiede il minerale: dopo la prima Pietraia
	["Piccone di ferro", {&"tool_pickaxe_iron": 1}, 6.0, 12.0],
	["Conceria e piccone", {&"build_tannery": 1, &"tool_pickaxe_iron": 1}, 16.0, 25.0],   # le strisce si fanno alla conceria (gradino 3, 2026-12-21)
	["Telaio e bende", {&"build_loom": 1, &"con_bandage_base": 2}, 16.0, 25.0],   # telaio da metà gioco, gradino 4 (2026-12-21)
	["Primo zaino", {&"build_tannery": 1, &"bag_backpack_base": 1}, 10.0, 18.0],   # obiettivo vicino: conceria per il cuoio; il tessuto prima del telaio viene dai draugr
	["Zaino da viaggio", {&"bag_backpack_travel": 1}, 7.0, 12.0],   # raro, da 20 a 25 caselle: due cripte per gli anelli
	["Set di ferro", {&"tool_axe_iron": 1, &"weapon_sword_steel": 1}, 20.0, 32.0],
	["Vestiti da cacciatore", {&"hunter": 1}, 7.0, 11.0],
	["Vestiti del battitore", {&"studded": 1}, 26.0, 40.0],
	["Vestiti del veterano", {&"bulwark": 1}, 28.0, 42.0],
	["Vestiti del veggente", {&"seer": 1}, 26.0, 40.0],
	["Vestiti dell'esploratore", {&"explorer": 1}, 75.0, 110.0],
	["Vestiti del corvo", {&"raven": 1}, 80.0, 120.0],
	["Vestiti del cervo", {&"stag": 1}, 75.0, 115.0],
	["Vestiti del signore dei lupi", {&"wolf": 1}, 180.0, 260.0],
	["Vestiti dello jarl", {&"jarl": 1}, 180.0, 260.0],
	["Vestiti della brace", {&"cinder": 1}, 180.0, 260.0],
	["Lancia d'osso", {&"weapon_spear_bone": 1}, 1.5, 4.0],
	["Arma di ferro", {&"weapon_sword_steel": 1}, 11.0, 19.0],
	["Seax di ferro", {&"weapon_seax_iron": 1}, 11.0, 19.0],
	["Arco di tasso", {&"weapon_bow_base": 1}, 1.5, 3.0],
	["Arco di corno", {&"weapon_bow_horn": 1}, 12.0, 20.0],
	["Bastone di brace", {&"weapon_staff_base": 1}, 1.5, 3.0],
	["Bastone del veggente", {&"weapon_staff_seer": 1}, 12.0, 20.0],
	["Spada del corvo", {&"weapon_sword_raven": 1}, 36.0, 56.0],
	["Arco del corvo", {&"weapon_bow_raven": 1}, 38.0, 60.0],
	["Bastone del cervo", {&"weapon_staff_stag": 1}, 38.0, 60.0],
	["Bastone del drago", {&"weapon_staff_cinder": 1}, 90.0, 140.0],
	["Attrezzo rinforzato", {&"tool_pickaxe_hard": 1}, 25.0, 40.0],
]

const PIECES := ["helmet", "coat", "bracers", "trousers", "boots"]
## Gradi di equipaggiamento: vestiti (più d'uno = si sceglie), armi, Forza dell'insieme (la stessa con ogni arma del grado) e livelli di Fama con cui
## si gioca l'anello di terre che li dà (docs/progression.md): le ricette del grado stanno tutte lì dentro, così un pezzo si
## apre quando i suoi materiali si trovano già, e il grado è finito prima dell'anello dopo.
const TIERS := [
	[["hunter"], [&"weapon_spear_bone", &"weapon_bow_base", &"weapon_staff_base"], 20, 1, 7],
	[["studded", "bulwark", "seer"], [&"weapon_sword_steel", &"weapon_seax_iron", &"weapon_axe_war", &"weapon_bow_horn", &"weapon_staff_seer"], 40, 7, 12],
	[["explorer", "raven", "stag"], [&"weapon_sword_raven", &"weapon_bow_raven", &"weapon_staff_stag"], 60, 12, 18],
	[["wolf", "jarl", "cinder"], [&"weapon_staff_cinder"], 80, 18, 25],
]
const GROWING := 25          ## livelli che devono aprire qualcosa (Progress.GROWING)
const OPEN_HOLES := []       ## livelli vuoti apposta: nessuno dal 2026-12-30, il 24 apre il bastone del drago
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
const CHEST_SHARE := 0.32    ## i bauli non danno mai più di questa quota di una visita: un premio, non la via più corta
const OMEN_WORTH := [-0.35, 0.35]  ## quanto un presagio può cambiare quello che rende una visita
const GUARDED_WORTH := 90.0  ## un baule sorvegliato dove di solito non ce n'è: il più ricco di quelli misurati
const WANDERER_SHARE := 0.12 ## le borse dei viandanti, per chi li ammazza tutti: mai più di questa quota di una visita
const NOTCH_VISITS := [4.0, 8.0]   ## visite per il materiale della tacca di una terra
const NOTCH_WOOD := 2.0      ## legna: chi viene per quella ne porta via due pile
const BAG_WOOD := 20         ## legna e pietra che ci si porta via da una visita (una pila di ognuna): il resto si lascia lì

## Riparare (docs/balance.md → «Riparare»): quota di quello che costa rifare il pezzo. Dal 2026-12-28 fare un pezzo costa molto di più e
## rimetterlo a nuovo quanto prima, ma più spesso: la lentezza sta nel guadagnarselo. Mai coi materiali rari: rame, acciaio e cristalli non
## se ne vanno in riparazioni.
const MEND_GEAR := [0.15, 0.6]
const MEND_WEAR := [0.07, 0.5]
const NEVER_MEND := [&"res_ingot_copper_base", &"res_plank_hard", &"res_ingot_steel_base", &"res_frost_base", &"res_rune_shard", &"res_silver_barrow", &"res_fur_bear"]
## Con cosa si gioca ogni terra: vestiti, arma, accetta e piccone.
const WORN_IN := {
	"pine_forest": ["hunter", &"weapon_spear_bone", &"tool_axe_base", &"tool_pickaxe_base"],
	"stone_field": ["studded", &"weapon_sword_steel", &"tool_axe_iron", &"tool_pickaxe_iron"],
	"dark_wood": ["explorer", &"weapon_sword_raven", &"tool_axe_hard", &"tool_pickaxe_hard"],
	"rock_gorge": ["explorer", &"weapon_sword_raven", &"tool_axe_hard", &"tool_pickaxe_hard"],
	"dead_forest": ["wolf", &"weapon_sword_raven", &"tool_axe_hard", &"tool_pickaxe_hard"],
	"iron_peaks": ["jarl", &"weapon_hammer_smith", &"tool_axe_hard", &"tool_pickaxe_hard"],
}
## Colpi presi da ogni nemico secondo la mano di chi gioca (`fight_cost.gd`, 2026-12-24): chi schiva spende meno.
const TAKEN := {"solo Attacco": 2.4, "normale": 0.9, "brava": 0.35}
const UPKEEP := [0.05, 0.13]               ## quota di una visita che se ne va in riparazioni, con la mano normale
const LASTS := [2.0, 16.0]                 ## visite che ogni cosa regge prima di essere logora, con la mano normale

## Aiuti (docs/balance.md → regola 7). Quello che si va a prendere fuori resta fuori: mai in un orto o su una catasta.
const NEVER := [&"res_ore_iron_base", &"res_ore_copper_base", &"res_scrap_iron_base", &"res_silver_barrow", &"res_frost_base", &"res_rune_shard",
	&"res_hide_wolf", &"res_fur_bear", &"res_bone_base", &"res_mushroom_base", &"res_mushroom_red", &"res_ring_iron"]
const AID_SHARE := 0.9                     ## quota massima del bisogno nell'atto in cui l'aiuto si completa
const AID_FULL := [4.0, 10.0]              ## ore per riempirsi
const AID_LOADS := [1.0, 5.0]              ## carichi pieni che ripagano il pezzo
## Ipotesi, non misure: ore fra una sessione e l'altra (per sessioni al giorno), uscite a sessione, ore che un'uscita dà agli aiuti
## (una, più i 10 minuti veri).
const GAPS := {1: [24.0], 2: [10.0, 14.0], 4: [4.0, 5.0, 5.0, 10.0]}
const TRIPS := 2
const TRIP_HOURS := 7.0 / 6.0
## Cosa si fa in ogni atto: uscite, pezzi nuovi, vestiti [pezzi, nuovo, vecchio già pagato] e pezzi migliorati [nuovo, vecchio], cure e
## piatti a uscita, carne trovata a uscita, fibre a sessione che arrivano già come fune e tessuto dai nemici; ceppo e tettoia, capanni,
## orti; `last` = atto in cui si completano, dove vale AID_SHARE. Per OFFERTA: le terre in cui si va, i re che ci cadono la prima volta, quello
## da cui si può già tornare (ogni discesa è un'uscita e vuole il sigillo di una terra del suo anello), gli assalti che si vincono dal
## focolare di allora e quante uscite devono volerci al minimo, da–a.
## Il rame è poco: dei pezzi rari nell'atto II se ne fanno due, il resto e la spada del corvo coi Picchi (docs/balance.md → «Offerta»).
const ACTS := [
	{name = "I", trips = 21, make = {&"hearth_1": 1, &"hearth_2": 1, &"hearth_3": 1, &"tool_pickaxe_base": 4, &"tool_axe_base": 3, &"weapon_spear_base": 1,
		&"weapon_spear_bone": 2, &"build_floor_wood": 7, &"build_wall_wood": 11, &"build_chest_wood": 4, &"build_workbench": 1, &"build_forge": 1,
		&"build_tannery": 1, &"build_cauldron": 1, &"build_stool_wood": 1, &"build_table_wood": 1, &"build_rug_fur": 1, &"build_trophy_wolf": 1,
		&"build_mending_bench": 1, &"bag_backpack_base": 1, &"tool_pickaxe_iron": 1, &"tool_axe_iron": 1, &"weapon_sword_steel": 1},
		wear = [[PIECES, "studded", ""]], better = [], use = {&"con_salve_base": 4.0, &"con_meat_roast": 1.0}, meat = 2.0, from_foes = 15, helpers = false, huts = 1, gardens = 1, last = true,
		lands = ["pine_forest", "stone_field"], kings = [], raids = [2, 3], least = [14, 20]},
	{name = "II", trips = 22, make = {&"hearth_4": 1, &"hearth_5": 1, &"build_loom": 1, &"build_anvil": 1, &"build_chest_wood": 2, &"build_floor_plank": 12,
		&"build_wall_log": 14, &"build_banner_wool": 1, &"build_trophy_bear": 1, &"weapon_sword_steel": 1, &"tool_axe_iron": 1},
		wear = [[["boots", "bracers"], "explorer", "studded"]], better = [[&"tool_pickaxe_hard", &"tool_pickaxe_iron"], [&"tool_axe_hard", &"tool_axe_iron"]],
		use = {&"con_bandage_base": 3.0, &"con_salve_base": 2.0, &"con_stew_hunter": 1.0, &"con_mead_berry": 0.5}, meat = 5.0, from_foes = 4, helpers = true, huts = 1, gardens = 2, last = true,
		lands = ["dark_wood", "rock_gorge"], kings = ["hunter"], raids = [4, 5], least = [15, 21]},
	{name = "III", trips = 17, make = {&"hearth_6": 1, &"hearth_7": 1, &"build_rune_altar": 1, &"bag_backpack_travel": 1, &"build_forge": 1, &"build_workbench": 1, &"build_chest_wood": 2, &"build_floor_plank": 8, &"build_wall_log": 10},
		wear = [[["boots", "bracers"], "wolf", "explorer"], [["helmet", "coat", "trousers"], "wolf", "studded"]], better = [[&"weapon_sword_raven", &"weapon_sword_steel"]],
		use = {&"con_bandage_base": 4.0, &"con_stew_hunter": 1.0, &"con_mead_berry": 1.0, &"con_broth_bone": 0.5}, meat = 4.5, from_foes = 6, helpers = true, huts = 2, gardens = 2, last = false,
		lands = ["dead_forest", "iron_peaks", "dark_wood", "rock_gorge"], kings = ["smith", "frost"], again = "smith", raids = [6, 7], least = [12, 18]},
	{name = "dopo", trips = 60, make = {&"build_floor_plank": 20, &"build_wall_log": 24, &"tool_pickaxe_hard": 1, &"tool_axe_hard": 1, &"weapon_sword_raven": 1},
		wear = [], better = [], use = {&"con_bandage_base": 4.0, &"con_stew_hunter": 1.0, &"con_mead_berry": 1.0, &"con_broth_bone": 0.5}, meat = 4.5, from_foes = 6,
		helpers = true, huts = 2, gardens = 2, last = false},
]

## Quello che fa decidere dove andare. INSTEAD: di che cosa fa le veci un pezzo trovato, e quanta.
const SCARCE := [&"res_ore_iron_base", &"res_ore_copper_base", &"res_wood_hard", &"res_fur_bear", &"res_frost_base", &"res_rune_shard",
	&"res_silver_barrow", &"res_hide_wolf", &"res_bone_base", &"res_resin_base"]
const RAID_SHARE := 0.25     ## il baule di un assalto, uno a ogni ritorno: mai più di questa quota di una visita alle terre di allora
const RINGS := ["easy", "medium", "hard"]
const TRIP := 12.0          ## minuti di un'uscita, casa compresa
const SLOW := {&"res_ingot_copper_base": 1.0, &"res_ingot_steel_base": 2.1}   ## uscite che vuole un pezzo alla stazione: il pregiato una, l'acciaio due, tutto il resto mezza
const LONG_LOAD := 6.0      ## ore di un carico pieno, al massimo: una notte corta
const INSTEAD := {&"res_scrap_iron_base": [&"res_ore_iron_base", 0.5], &"res_leather_strip_base": [&"res_hide_wolf", 0.33]}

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
	bad += _supply()
	bad += _loop()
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
			var ok := absf(hurt / (wanted * (FROM_AFAR if weapon.from_afar() else 1.0)) - 1.0) <= WEAPON_SPREAD
			bad += 0 if ok else 1
			print("  %-24s %5.0f  (scala %.0f) %s" % [id, hurt, wanted, "ok" if ok else "FUORI"])
	return bad


func _hurt(weapon: ItemData) -> float:
	var chain: float = weapon.action.links().reduce(func(sum: float, step: ActionData) -> float: return sum + step.cycle(), 0.0)
	var burning := weapon.attack.damage * weapon.staff.burn / weapon.staff.every if weapon.staff else 0.0   # chi è preso di continuo arde sempre
	return weapon.attack.damage * weapon.action.blows_per_second() + weapon.attack.embers * EmberPatch.TICKS / chain + burning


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
		var hole := names.is_empty() and level in OPEN_HOLES
		bad += 1 if names.is_empty() and not hole else 0
		print("  %2d  %s" % [level, ", ".join(names) if not names.is_empty() else "niente, buco noto" if hole else "NIENTE"])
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
		var found_all := {}                  # materiali dei bauli a visita, id → quanti (_supply)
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
							if item.kind == ItemData.Kind.RESOURCE:
								found_all[item.id] = found_all.get(item.id, 0.0) + found.items[item] / float(CHEST_VISITS * LANDS[land].size())
							gear += 1 if item.kind != ItemData.Kind.RESOURCE and item.max_stack == 1 else 0
		var visits: float = CHEST_VISITS * LANDS[land].size()
		var chests := 0.0
		var line := PackedStringArray()
		for kind in 4:
			chests += worth[kind] / visits
			line.append("%.2f × %.0f" % [count[kind] / visits, worth[kind] / maxf(count[kind], 1.0)])
		var rest := _visit_worth(props)
		var share := chests / (chests + rest)
		var ok: bool = share <= CHEST_SHARE
		bad += 0 if ok else 1
		print("  %-12s %s = %3.0f su %4.0f: %2.0f%%, un pezzo pronto ogni %.0f visite  %s" % [land, " + ".join(line), chests, chests + rest,
				share * 100.0, visits / maxf(gear, 1.0), "ok" if ok else "TROPPO"])
		_toil[land] = _visit_toil(props)
		_toil[land].worth = chests + rest
		_toil[land].own = own / visits
		_toil[land].found = found_all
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


## Quante uscite ci vogliono al minimo per quello che si fa in un atto, scegliendo ogni volta la terra che serve e portando via tutto quello
## che dà: nodi, nemici, bauli, chi porta il sigillo, imprevisti, cripta, la richiesta di un corvo. È qui che si vede se un materiale è raro o
## se avanza. Poi le stesse uscite con un assalto vinto a ogni ritorno, e le ore di lavoro delle stazioni, con una e con due di ognuna.
## Ritorna quanti atti e quanti assalti sono fuori.
func _supply() -> int:
	print("OFFERTA (uscite al minimo per fare tutto quello che si fa in un atto; dopo ogni materiale, quante ne vorrebbe da solo)")
	var gives := {}
	for land: String in LANDS:
		var map: Node = load("res://data/places/place_%s.tres" % land).map_scene.instantiate()
		var props: Node = map.get_node(^"Props")
		var one := {}
		for from: Dictionary in [_visit_gives(props), _toil[land].found, _beyond(land, props)]:
			for id: StringName in from:
				_split(id, from[id], one)
		gives[land] = one
		map.free()
		print("  %-12s %s" % [land, ", ".join(SCARCE.filter(func(id: StringName) -> bool: return one.get(id, 0.0) >= 0.05).map(func(id: StringName) -> String:
			return "%s %.1f" % [String(id).trim_prefix("res_").trim_suffix("_base"), one[id]]))])
	var bad := 0
	for act: Dictionary in ACTS:
		if not act.has("lands"):
			continue
		var need := {}
		var all := _need(act)
		_split(&"res_leather_strip_base", all[&"res_leather_strip_base"], all)
		for id: StringName in SCARCE:
			need[id] = all.get(id, 0.0)
		for king: String in act.kings:               # il baule della prima discesa
			var first := _barrow_gives(king)
			for id: StringName in need:
				need[id] -= first.get(id, 0.0)
		var once := {}                               # e quello che si prende una volta sola: la saga dell'atto, i primi assalti
		for file in DirAccess.get_files_at("res://data/saga"):
			var step: Resource = load("res://data/saga/" + file) if file.ends_with(".tres") else null
			if step and &"rewards" in step and clampi(step.chapter - 1, 0, 2) == ACTS.find(act):   # il risveglio va col Cacciatore, la fine col Gelido
				_add(step.rewards, 1.0, once)
		for level: int in act.raids:
			_add(load("res://data/raids/raid_%d.tres" % level).first_prize, 1.0, once)
		for id: StringName in once:
			if need.has(id):
				need[id] -= once[id]
		var own := {}                                # quello che resta di una visita, tolte le riparazioni
		for land: String in act.lands:
			own[land] = gives[land].duplicate()
			var worn := _worn(land, TAKEN.normale)
			for item: ItemData in worn:
				_split(item.mend_with.id, -item.mend_count * worn[item], own[land])
		if act.has("again"):
			own.again = _barrow_gives(act.again)
		var words := PackedStringArray()
		for id: StringName in SCARCE:
			var most: float = own.values().reduce(func(top: float, from: Dictionary) -> float: return maxf(top, from.get(id, 0.0)), 0.0)
			if need[id] > 0.0:
				words.append("%s %.0f (%.0f)" % [String(id).trim_prefix("res_").trim_suffix("_base"), need[id], need[id] / most if most > 0.0 else INF])
		var trips := _fewest(act.lands, need, own)
		var prize := {}                              # quello che lascia in media un assalto di allora
		var worth := 0.0
		for level: int in act.raids:
			var spoils: Dictionary = load("res://data/raids/raid_%d.tres" % level).spoils
			for item: ItemData in spoils:
				_split(item.id, spoils[item] / float(act.raids.size()), prize)
				worth += active(item.id) * spoils[item] / act.raids.size()
		var helped := {}
		for from: String in own:
			helped[from] = own[from].duplicate()
			for id: StringName in prize:
				helped[from][id] = helped[from].get(id, 0.0) + prize[id]
		var visit: float = act.lands.slice(0, 2).reduce(func(sum: float, land: String) -> float: return sum + _toil[land].worth * 0.5, 0.0)
		bad += _line("atto %s" % act.name, "%d uscite (%d–%d), %d con un assalto a ogni ritorno; servono %s" % [trips, act.least[0], act.least[1],
				_fewest(act.lands, need, helped), ", ".join(words)], trips >= act.least[0] and trips <= act.least[1])
		bad += _line("  assalto", "%.0f s, il %.0f%% di una visita" % [worth, worth / visit * 100.0], worth / visit <= RAID_SHARE)
		var hours := {}
		for id: StringName in act.make:
			_station_time(id, act.make[id], hours)
		for row: Array in act.wear:
			for piece: String in row[0]:
				_station_time(StringName("wear_%s_%s" % [piece, row[1]]), 1.0, hours)
		for pair: Array in act.better:
			_station_time(pair[0], 1.0, hours)
		print("      lavoro delle stazioni: ", ", ".join(hours.keys().map(func(at: StringName) -> String:
			return "%s %.1f h (%.1f in due)" % [at, hours[at] / 3600.0, hours[at] / 7200.0])))
	return bad


## Quello che una visita dà oltre alla terra e ai suoi bauli: il più forte col sigillo al posto di uno dei suoi (SealBearer), gli imprevisti
## (ZoneFinds), la cripta quando c'è (CryptLog.ODDS), e una richiesta dei corvi di quell'anello a uscita.
func _beyond(land: String, props: Node) -> Dictionary:
	var place: Resource = load("res://data/places/place_%s.tres" % land)
	var out := {}
	var strong: Dictionary = load("res://game/world/enemies/seal_bearer.gd").STRONG
	var kinds: Array = props.enemies.filter(func(scene: PackedScene) -> bool: return strong.has(scene.resource_path.get_file().get_basename()))
	for scene: PackedScene in kinds:
		var chief := scene.resource_path.get_base_dir().path_join("%s.tscn" % strong[scene.resource_path.get_file().get_basename()])
		_drops((load(chief) as PackedScene).instantiate(), 1.0 / kinds.size(), out)
		_drops(scene.instantiate(), -1.0 / kinds.size(), out)
	var finds: GDScript = load("res://game/world/zones/finds/zone_finds.gd")
	var odds: float = (1.0 + finds.SECOND) / (finds.OTHERS.size() + (0 if place.cold >= finds.ALWAYS_FIRE else 1))
	for path: String in finds.OTHERS:
		var find: Node = (load(path) as PackedScene).instantiate()
		if find.has_method(&"guest"):
			for n in 20:
				_drops(find.guest(place), odds / 20.0, out)
		else:
			if find.from_land:
				_table(props.chest_items, props.chest_counts, props.chest_odds, odds, out)
			_table(find.items, find.counts, find.odds, odds, out)
		find.free()
	var crypt: Resource = load("res://data/crypts/crypt_%s.tres" % RINGS[place.difficulty - 1])
	var deep: float = load("res://game/world/crypt/crypt_log.gd").ODDS
	_add(crypt.king_loot, deep, out)
	out[&"res_silver_barrow"] = out.get(&"res_silver_barrow", 0.0) + deep * (_mid(crypt.silver) + load("res://game/world/crypt/crypt.gd").NO_SEAL)
	var asked := []
	for file in DirAccess.get_files_at("res://data/requests"):
		var request: Resource = load("res://data/requests/" + file) if file.ends_with(".tres") else null
		if request and request.chapter == place.difficulty - 1:
			asked.append(request.rewards)
	for rewards: Dictionary in asked:
		_add(rewards, 1.0 / asked.size(), out)
	return out


## Il baule in fondo al tumulo di un re.
func _barrow_gives(king: String) -> Dictionary:
	var place: Resource = load("res://data/barrows/barrow_%s.tres" % king)
	var out := {&"res_silver_barrow": _mid(place.silver)}
	for item: ItemData in place.king_loot:
		_split(item.id, place.king_loot[item], out)
	return out


func _add(items: Dictionary, many: float, out: Dictionary) -> void:
	for item: ItemData in items:
		out[item.id] = out.get(item.id, 0.0) + items[item] * many


## Il bottino medio di un nemico (che qui serve solo a questo).
func _drops(enemy: Node, many: float, out: Dictionary) -> void:
	_add(enemy.data.drops, many, out)
	_add(enemy.data.chance_drops, many, out)
	enemy.free()


func _table(what: Array, counts: Array, odds: PackedFloat32Array, many: float, out: Dictionary) -> void:
	for i in what.size():
		out[what[i].id] = out.get(what[i].id, 0.0) + _mid(counts[i]) * odds[i] * many


## Le uscite che bastano: più uscite danno sempre di più, quindi si cerca a metà.
func _fewest(lands: Array, need: Dictionary, own: Dictionary) -> int:
	var low := 0
	var high := 99
	while low < high:
		var half := (low + high) >> 1
		if _with_descents(lands, half, need, own):
			high = half
		else:
			low = half + 1
	return low


## Con quante discese si vuole da un re già caduto (`own.again`), ognuna col sigillo di un'uscita in una terra arancione (le ultime due).
func _with_descents(lands: Array, trips: int, need: Dictionary, own: Dictionary) -> bool:
	if not own.has("again"):
		return _enough(lands, trips, need, own)
	for deep in (trips >> 1) + 1:
		var left := {}
		for id: StringName in need:
			left[id] = need[id] - deep * own.again.get(id, 0.0)
		for id: StringName in left:                  # le uscite dei sigilli: metà e metà fra le due terre
			left[id] -= deep * (own[lands[-1]].get(id, 0.0) + own[lands[-2]].get(id, 0.0)) * 0.5
		if _enough(lands, trips - deep * 2, left, own):
			return true
	return false


## `trips` uscite, divise fra le terre come conviene, danno tutto quello che serve.
func _enough(lands: Array, trips: int, need: Dictionary, own: Dictionary) -> bool:
	var most := {}                                   # nemmeno andando ogni volta dove ce n'è di più: inutile provare
	for land: String in lands:
		for id: StringName in need:
			most[id] = maxf(most.get(id, 0.0), own[land].get(id, 0.0))
	for id: StringName in need:
		if need[id] > trips * most[id] + 0.001:
			return false
	if lands.size() == 1:
		return true
	for n in trips + 1:
		var left := {}
		for id: StringName in need:
			left[id] = need[id] - n * own[lands[0]].get(id, 0.0)
		if _enough(lands.slice(1), trips - n, left, own):
			return true
	return false


## Un materiale trovato già lavorato conta per quello che c'è dentro; i rottami e le strisce per il minerale e la pelle che risparmiano.
func _split(id: StringName, many: float, out: Dictionary) -> void:
	if id in INSTEAD:
		out[INSTEAD[id][0]] = out.get(INSTEAD[id][0], 0.0) + many * INSTEAD[id][1]
		return
	var raw := {}
	for each: StringName in PRICES:
		raw[each] = 0.0
	_raw(id, many, raw)
	for each: StringName in raw:
		if raw[each] != 0.0:
			out[each] = out.get(each, 0.0) + raw[each]


## Secondi di stazione per un pezzo e per quello che ci va dentro: stazione → secondi.
func _station_time(id: StringName, many: float, out: Dictionary) -> void:
	if not _recipes.has(id):
		return
	var recipe: RecipeData = _recipes[id]
	if recipe.queued:
		out[recipe.station] = out.get(recipe.station, 0.0) + recipe.craft_time * many / recipe.result_quantity
	for item: ItemData in recipe.ingredients:
		_station_time(item.id, recipe.ingredients[item] * many / recipe.result_quantity, out)


## Il giro (docs/balance.md → «Il giro prima di tutto»): a ogni ritorno la stazione ha un pezzo pronto, e un carico pieno dura una pausa o
## una notte. Ritorna quanti sono fuori.
func _loop() -> int:
	print("GIRO (un pezzo alla stazione, e il carico pieno dal focolare 3)")
	var bad := 0
	var caps := {}
	for recipe: RecipeData in _all:
		if not recipe.queued:
			continue
		if not caps.has(recipe.station):
			var station: Node = (load("res://game/systems/building/pieces/build_%s.tscn" % recipe.station) as PackedScene).instantiate()
			caps[recipe.station] = maxi(station.slot_cap, station.big_cap)
			station.free()
		var pieces: int = recipe.ingredients.values().map(func(n: int) -> int: return caps[recipe.station] / n).min()
		var minutes := recipe.craft_time / 60.0
		bad += _line(recipe.resource_path.get_file().get_basename().trim_prefix("recipe_"), "%.1f min, %.2f uscite; %d in %.1f h" % [minutes, minutes / TRIP, pieces, pieces * minutes / 60.0],
				minutes <= TRIP * SLOW.get(recipe.result.id, 0.5) and pieces * minutes / 60.0 <= LONG_LOAD)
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
					share >= MEND_WEAR[0] and share <= MEND_WEAR[1] and parts.all(func(item: ItemData) -> bool: return item.durability > 0 and item.mend_with != null and not item.mend_with.id in NEVER_MEND))
	for id: StringName in _recipes:
		var item: ItemData = _recipes[id].result
		if item.can_equip() or item.tool_family != ItemData.ToolFamily.NONE:
			var share := _mend_price(item) / active(id)
			bad += _line(id, "%5.0f, %2.0f%%" % [_mend_price(item), share * 100.0], share >= MEND_GEAR[0] and share <= MEND_GEAR[1] and item.mend_with != null and not item.mend_with.id in NEVER_MEND)
	for id: StringName in UNIQUES:                 # non si rifà, quindi niente quota: basta che non chieda un materiale raro
		var item: ItemData = load("res://data/items/weapons/%s.tres" % id)
		bad += _line(id, "%5.0f, non si rifà" % _mend_price(item), item.mend_with != null and not item.mend_with.id in NEVER_MEND)
	print("MANUTENZIONE (s a visita su quello che rende; cosa se ne va, e quante visite regge ogni cosa con la mano normale)")
	for land: String in WORN_IN:
		var visit: Dictionary = _toil[land]
		var words := PackedStringArray()
		var ok := true
		for hand: String in TAKEN:
			var worn := _worn(land, TAKEN[hand])
			var total := 0.0
			for item: ItemData in worn:
				total += _mend_price(item) * worn[item]
			words.append("%s %.0f (%.0f%%)" % [hand, total, total / visit.worth * 100.0])
			if hand == "normale":
				ok = total / visit.worth >= UPKEEP[0] and total / visit.worth <= UPKEEP[1]
		bad += _line(land, "%s su %.0f" % [", ".join(words), visit.worth], ok)
		var usual := _worn(land, TAKEN.normale)
		var spent := {}
		var lasts := PackedStringArray()
		ok = true
		for item: ItemData in usual:
			_split(item.mend_with.id, item.mend_count * usual[item], spent)
			var visits: float = 1.0 / usual[item]
			ok = ok and visits >= LASTS[0] and visits <= LASTS[1]
			lasts.append("%s %.1f" % [String(item.id).trim_prefix("wear_").trim_prefix("weapon_").trim_prefix("tool_"), visits])
		bad += _line("  se ne va", ", ".join(spent.keys().map(func(id: StringName) -> String:
			return "%s %.1f" % [String(id).trim_prefix("res_").trim_suffix("_base"), spent[id]])), true)
		bad += _line("  regge", ", ".join(lasts), ok)
	return bad


## Quanta parte della sua durata ogni cosa di chi gioca una terra perde in una visita, con `taken` colpi presi da ogni nemico.
func _worn(land: String, taken: float) -> Dictionary[ItemData, float]:
	var with: Array = WORN_IN[land]
	var visit: Dictionary = _toil[land]
	var out: Dictionary[ItemData, float] = {}
	for item: ItemData in _parts(with[0]):         # i colpi arrivano dove dice Equipment.HITS
		out[item] = visit.foes * taken * Equipment.HITS.count(item.slot) / float(Equipment.HITS.size()) / item.durability
	var weapon: ItemData = load("res://data/items/weapons/%s.tres" % with[1])
	out[weapon] = visit.life / weapon.attack.damage / weapon.durability
	for tool: Array in [[with[2], visit.wood], [with[3], visit.ore]]:
		var item: ItemData = _recipes[tool[0]].result
		out[item] = tool[1] / item.durability
	return out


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
			var fed: float = act.huts * _per_session(rate, cap, visits)
			var hungry: float = act.huts * _per_session(rate / Woodcutter.HUNGRY, cap, visits)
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
	for row: Array in act.wear:
		for piece: String in row[0]:
			_raw(StringName("wear_%s_%s" % [piece, row[1]]), 1.0, out)
			if row[2] != "":
				_raw(StringName("wear_%s_%s" % [piece, row[2]]), -1.0, out)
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
