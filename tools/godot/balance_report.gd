extends SceneTree
## Conto dell'economia (docs/balance.md): per ogni ricetta e pezzo della Costruzione il tempo di lavoro attivo
## (prezzi delle risorse grezze qui sotto) e il tempo passivo delle stazioni; poi i traguardi del ritmo deciso.
## Solo lettura: un contenuto nuovo si controlla rilanciandolo.
##   Godot --headless --path . --script tools/godot/balance_report.gd

## Secondi di lavoro attivo per un pezzo di risorsa grezza (docs/balance.md → «Prezzi»).
const PRICES := {
	&"res_wood_base": 4.5,
	&"res_stone_base": 4.5,
	&"res_ore_iron_base": 40.0,
	&"res_ore_copper_base": 25.0,
	&"res_hide_wolf": 45.0,
	&"res_meat_wolf": 0.0,
	&"res_fiber_base": 3.0,
	&"res_berry_base": 3.0,
	&"res_bone_base": 20.0,
	&"res_resin_base": 20.0,
	&"res_scrap_iron_base": 20.0,
	&"res_leather_strip_base": 15.0,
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
]

var _recipes := {}   ## id del risultato → RecipeData
var _pieces := {}    ## id del pezzo → BuildPieceData


func _initialize() -> void:
	for f in DirAccess.get_files_at("res://data/recipes"):
		if f.ends_with(".tres"):
			var r: RecipeData = load("res://data/recipes/" + f)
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
	print("BALANCE ok" if bad == 0 else "BALANCE %d fuori fascia" % bad)
	quit(0 if bad == 0 else 1)


## Tempo attivo di un pezzo: prezzo se grezzo, altrimenti somma degli ingredienti (ricetta o costo del pezzo).
func active(id: StringName) -> float:
	if PRICES.has(id):
		return PRICES[id]
	if _pieces.has(id) and not _recipes.has(id):
		return _sum(_pieces[id].cost, 1)
	if _recipes.has(id):
		var r: RecipeData = _recipes[id]
		return _sum(r.ingredients, r.result_quantity)
	push_error("balance_report: prezzo mancante per %s" % id)
	return 0.0


func _sum(items: Dictionary, per: int) -> float:
	var t := 0.0
	for item: ItemData in items:
		t += active(item.id) * items[item]
	return t / per
