class_name Trader
extends RefCounted
## Gli scambi con Yrsa (docs/folk.md → «Yrsa»): cinque cose sulla coperta e tre che cerca, nuove a ogni ritorno da un viaggio.
## Vende al prezzo del lavoro (Worth), compra a poco più di un terzo: comprare e rivendere ci perde sempre. Niente che si trovi
## solo da lei, niente che scada con l'orologio.

enum Kind { MATERIAL, COMFORT, DEAL }        ## materiale utile, una comodità, l'occasione (una terra più avanti)

const SELL_SHARE := 0.35
const SHOWN := {Kind.MATERIAL: 3, Kind.COMFORT: 1, Kind.DEAL: 1}
const WANTS := 3
const WANT_LOTS := 3                         ## quante volte per viaggio prende la stessa cosa
## Cosa può avere: oggetto, quanti, da quanti re caduti, fino a quanti.
const GOODS := {
	Kind.MATERIAL: [
		[&"res_ingot_iron_base", 2, 1, 2], [&"res_nail_iron_base", 8, 1, 2], [&"res_scrap_iron_base", 6, 1, 2],
		[&"res_leather_base", 4, 1, 4], [&"res_resin_base", 6, 1, 4], [&"res_wood_hard", 10, 1, 4],
		[&"res_plank_hard", 5, 1, 4], [&"res_rope_base", 6, 1, 3], [&"res_cloth_base", 10, 1, 4],
		[&"res_ore_copper_base", 5, 1, 3], [&"res_ingot_copper_base", 2, 2, 4], [&"res_fur_bear", 2, 1, 4],
		[&"res_ingot_steel_base", 1, 2, 4], [&"res_frost_base", 2, 2, 4],
	],
	Kind.COMFORT: [
		[&"con_salve_base", 3, 1, 2], [&"con_bandage_base", 3, 1, 4], [&"con_stew_hunter", 2, 1, 4],
		[&"con_smoked_meat", 3, 1, 4], [&"con_mead_berry", 3, 1, 4],
		[&"build_rug_fur", 1, 1, 4], [&"build_table_wood", 1, 1, 4], [&"build_banner_wool", 1, 1, 4],
	],
	Kind.DEAL: [
		[&"res_rune_shard", 1, 1, 1], [&"res_frost_base", 3, 1, 1], [&"res_ingot_steel_base", 1, 1, 1],
		[&"res_rune_shard", 2, 2, 4], [&"res_ingot_steel_base", 2, 2, 4], [&"res_frost_base", 5, 2, 4],
	],
}
## Cosa può cercare, a mucchi che valgono almeno un argento.
const WANTED := [
	[&"res_hide_wolf", 4, 1, 4], [&"res_bone_base", 9, 1, 4], [&"res_wood_base", 40, 1, 4], [&"res_stone_base", 40, 1, 4],
	[&"res_ore_iron_base", 5, 1, 4], [&"res_scrap_iron_base", 9, 1, 4], [&"res_resin_base", 9, 1, 4],
	[&"res_leather_base", 4, 1, 4], [&"res_wood_hard", 15, 1, 4], [&"res_ore_copper_base", 4, 2, 4], [&"res_fur_bear", 5, 1, 4],
]

var offers: Array[Dictionary] = []           ## {item: ItemData, quantity, kind, sold}
var wants: Array[Dictionary] = []            ## {item: ItemData, quantity, left}


## Una coperta nuova: niente di quello che c'era l'ultima volta (se si può), prima quello che serve al giocatore.
func restock(kings: int, needed: Dictionary) -> void:
	var before := offers.map(func(offer: Dictionary) -> StringName: return offer.item.id)
	var asked := wants.map(func(want: Dictionary) -> StringName: return want.item.id)
	offers.clear()
	wants.clear()
	for kind: Kind in SHOWN:
		var pool: Array = _open(GOODS[kind], kings)
		pool.shuffle()
		pool.sort_custom(func(a: Array, b: Array) -> bool: return _rank(a, before, needed) < _rank(b, before, needed))
		for row: Array in pool:
			if offers.any(func(offer: Dictionary) -> bool: return offer.item.id == row[0]):
				continue
			offers.append({item = Catalog.item(row[0]), quantity = row[1], kind = kind, sold = false})
			if offers.filter(func(offer: Dictionary) -> bool: return offer.kind == kind).size() == SHOWN[kind]:
				break
	var pool := _open(WANTED, kings).filter(func(row: Array) -> bool:   # non cerca quello che vende
		return not offers.any(func(offer: Dictionary) -> bool: return offer.item.id == row[0]))
	pool.shuffle()
	pool.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0] in asked) < int(b[0] in asked))
	for row: Array in pool.slice(0, WANTS):
		wants.append({item = Catalog.item(row[0]), quantity = row[1], left = WANT_LOTS})


## In fila: prima quello che manca al giocatore, poi il resto, in fondo quello dell'ultima volta.
static func _rank(row: Array, before: Array, needed: Dictionary) -> int:
	return 2 if row[0] in before else (0 if needed.has(row[0]) else 1)


static func _open(rows: Array, kings: int) -> Array:
	var reached := clampi(kings, 1, Progress.KINGS.size())
	return rows.filter(func(row: Array) -> bool: return reached >= row[2] and reached <= row[3])


## Quanto argento chiede.
static func price(offer: Dictionary) -> int:
	return maxi(ceili(Worth.in_silver(offer.item, offer.quantity) - 0.001), 1)


## Quanto argento dà per un mucchio.
static func pays(want: Dictionary) -> int:
	return maxi(floori(Worth.in_silver(want.item, want.quantity) * SELL_SHARE), 1)


func to_save() -> Dictionary:
	return {
		"offers": offers.map(func(o: Dictionary) -> Array: return [String(o.item.id), o.quantity, o.kind, o.sold]),
		"wants": wants.map(func(w: Dictionary) -> Array: return [String(w.item.id), w.quantity, w.left]),
	}


func load_saved(saved: Dictionary) -> void:
	offers.clear()
	wants.clear()
	for row: Variant in saved.get("offers", []):
		var item := _saved_item(row, 4)
		if item:
			offers.append({item = item, quantity = maxi(int(row[1]), 1), kind = clampi(int(row[2]), 0, Kind.size() - 1), sold = bool(row[3])})
	for row: Variant in saved.get("wants", []):
		var item := _saved_item(row, 3)
		if item:
			wants.append({item = item, quantity = maxi(int(row[1]), 1), left = clampi(int(row[2]), 0, WANT_LOTS)})


static func _saved_item(row: Variant, size: int) -> ItemData:
	return Catalog.item(StringName(str(row[0]))) if row is Array and row.size() == size else null
