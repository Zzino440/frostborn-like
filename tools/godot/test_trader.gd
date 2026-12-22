extends SceneTree
## Prova headless degli scambi con Yrsa (docs/folk.md → «Yrsa»): i prezzi sono quelli di balance_report.gd, le offerte valgono in
## ogni momento della storia, si compra e si vende, comprare per rivendere ci perde sempre.
## Uso: timeout 60 godot --headless --path . --script tools/godot/test_trader.gd
## Esce con 0 se tutto passa (riga finale `TRADER ok`), 1 altrimenti.

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("SaveGame").enabled = false
	var worth: GDScript = load("res://game/systems/folk/worth.gd")
	var trader_script: GDScript = load("res://game/systems/folk/trader.gd")
	var prices: Dictionary = load("res://tools/godot/balance_report.gd").get_script_constant_map()["PRICES"]
	var off := []
	for id: StringName in worth.RAW:
		if prices.has(id) and not is_equal_approx(float(prices[id]), worth.RAW[id]):
			off.append("%s %s≠%s" % [id, worth.RAW[id], prices[id]])
	_check(off.is_empty(), "i prezzi grezzi sono quelli del bilancio %s" % [off])
	var trader: RefCounted = trader_script.new()
	for kings in 5:
		var good := true
		var sums := []
		for i in 80:
			var before: Array = trader.offers.map(func(o: Dictionary) -> StringName: return o.item.id)
			trader.restock(kings, {})
			good = good and trader.offers.size() == 5 and trader.wants.size() == 3
			for offer: Dictionary in trader.offers:
				good = good and offer.item != null and worth.seconds(offer.item) > 0.0
				sums.append(trader_script.price(offer))
				if not good:
					print("       ", offer.item.id if offer.item else "senza oggetto")
			for want: Dictionary in trader.wants:
				good = good and want.item != null and not trader.offers.any(func(o: Dictionary) -> bool: return o.item.id == want.item.id)
				good = good and trader_script.pays(want) * worth.RAW[worth.SILVER] <= worth.seconds(want.item) * want.quantity
		_check(good, "%d re caduti: cinque offerte e tre richieste valide, da %d a %d d'argento" % [kings, sums.min(), sums.max()])
	var best := 0.0
	for row: Array in trader_script.WANTED:
		var item: Resource = _item(row[0])
		best = maxf(best, trader_script.pays({item = item, quantity = row[1]}) / (worth.seconds(item) * row[1] / worth.RAW[worth.SILVER]))
	_check(best < 1.0, "comprare e rivendere ci perde: rende al massimo il %d%%" % roundi(best * 100.0))
	trader.restock(1, {&"res_resin_base": true})
	trader.offers.clear()
	trader.restock(1, {&"res_resin_base": true})
	_check(trader.offers[0].item.id == &"res_resin_base", "prima quello che ti serve")
	_deal(trader_script)
	print("TRADER ok" if _bad == 0 else "TRADER NO: %d" % _bad)
	quit(1 if _bad else 0)


## Un giocatore finto con uno zaino vero: compra, non ricompra, vende tre volte e basta.
func _deal(trader_script: GDScript) -> void:
	var folk: Node = root.get_node("Folk")
	var player: Node = load("res://game/player/player.tscn").instantiate()
	root.add_child(player)
	var silver: Resource = folk.SILVER
	folk.here.assign([&"folk_yrsa"])
	folk.trader.restock(1, {})
	var offer: Dictionary = folk.trader.offers[0]
	_check(folk.why_not_buy(offer, player) == "Poco argento" and not folk.buy(offer, player), "senza argento non si compra")
	player.inventory.add_item(silver, 60)
	var cost: int = trader_script.price(offer)
	_check(folk.buy(offer, player) and player.inventory.get_item_count(offer.item) == offer.quantity and player.inventory.get_item_count(silver) == 60 - cost,
			"comprato %s ×%d per %d" % [offer.item.display_name, offer.quantity, cost])
	_check(not folk.buy(offer, player) and folk.why_not_buy(offer, player) == "Preso", "una volta sola")
	var want: Dictionary = folk.trader.wants[0]
	var had: int = player.inventory.get_item_count(silver)
	var sold := 0
	for i in 5:
		player.inventory.add_item(want.item, want.quantity)
		sold += int(folk.sell(want, player))
	_check(sold == 3 and player.inventory.get_item_count(silver) == had + 3 * trader_script.pays(want), "venduto tre volte, poi «Basta così»")


func _item(id: StringName) -> Resource:
	for dir in ["resources", "consumables", "build"]:
		var path := "res://data/items/%s/%s.tres" % [dir, id]
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _check(ok: bool, what: String) -> void:
	print("  ok  " if ok else "  NO  ", what)
	if not ok:
		_bad += 1
