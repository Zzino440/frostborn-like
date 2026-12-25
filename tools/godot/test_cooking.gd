extends SceneTree
## Prova headless della cucina (docs/gameplay.md → «Cucina»): arrosto a mano solo col focolare acceso, paiolo che cuoce da
## solo carne, ossa, bacche e funghi con la legna, un piatto alla volta, effetto che finisce, valori sotto i tetti di
## docs/balance.md. Salvataggio in un file temporaneo (user://test_cooking/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_cooking.gd
## Esce con 0 se tutto passa (riga finale `COOKING ok`), 1 altrimenti.

const SAVE := "user://test_cooking/character.json"
const RES := "res://data/items/resources/res_%s.tres"
const DISH := "res://data/items/consumables/%s.tres"
const SPOT_STATION := 3
const CAPS := {2: 30.0, 3: 0.6, 4: 0.1, 5: 0.05, 6: 5.0, 7: 0.1}   ## il più che un piatto può dare, per StatModifier.Stat (niente nomi di classe con --script)

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	var hearth: Node = root.get_node("Hearth")
	var plot: Node3D = _main.map.get_node("BasePlot")
	var crafting: Control = _main.get_node("Hud/Root/CraftingPanel")

	# 1. Arrosto a mano: serve il fuoco, non una stazione
	_check(not hearth.has_station(&"hearth"), "focolare spento: niente cucina")
	hearth.level = 3
	_check(hearth.has_station(&"hearth") and not hearth.has_station(&"cauldron"), "acceso: il fuoco c'è, il paiolo no")
	_main.get_node("Hud")._open_crafting()
	crafting.open_tab(5)
	await _frames(3)
	var ids: Array = crafting._shown.map(func(r: Resource) -> StringName: return r.result.id)
	var closed: Array = crafting._shown.filter(func(r: Resource) -> bool: return crafting.why_closed(r) != "").map(func(r: Resource) -> StringName: return r.result.id)
	_check(ids.has(&"con_meat_roast") and not closed.has(&"con_meat_roast") and not ids.has(&"con_stew_hunter"), "«Cibo e cure» col fuoco acceso: %s, chiuse %s" % [ids, closed])
	_main.get_node("Hud").close_panels()

	root.get_node("Saga").feats._all.clear()   # un'impresa darebbe Fama e un livello, cioè vita massima, a metà dei conti
	# 2. Paiolo: carne sopra, legna sotto, uno stufato al minuto anche da soli
	var piece: Resource = load("res://data/build/build_cauldron.tres")
	_check(plot.check(piece, Vector3i(3, 3, SPOT_STATION)) == "", "paiolo al terzo gradino")
	plot.place(piece, Vector3i(3, 3, SPOT_STATION))
	var pot: Node3D = plot.node_at(Vector3i(3, 3, SPOT_STATION))
	await _frames(3)
	_check(hearth.has_station(&"cauldron"), "il paiolo è una stazione della base")
	var dishes := {}
	for recipe: Resource in pot.recipes:
		dishes[recipe.result.id] = recipe
	_check(dishes.size() == 5, "nel paiolo: %s" % [dishes.keys()])
	for id: StringName in dishes:
		var recipe: Resource = dishes[id]
		var main_item: ItemData = recipe.ingredients.keys().filter(func(i: ItemData) -> bool: return i != pot.fuel)[0]
		pot.put(main_item, recipe.ingredients[main_item] * 2)
		pot.put(pot.fuel, recipe.ingredients[pot.fuel] * 2)
		_check(pot.is_working() and pot.recipe() == recipe, "%s: cuoce" % recipe.result.display_name)
		pot.clock_offset += recipe.craft_time * 2.0 + 1.0
		pot.update()
		_check(pot.output.inventory.get_item_count(recipe.result) == 2 and pot.material.is_empty(), "%s: due porzioni in %d s" % [recipe.result.display_name, recipe.craft_time * 2])
		pot.output.take_all(_player)
		_check(_player.inventory.get_item_count(recipe.result) == 2, "%s nello zaino" % recipe.result.display_name)

	# 3. Mangiare: vita man mano, un effetto a tempo, un piatto alla volta
	var stew: ItemData = load(DISH % "con_stew_hunter")
	var broth: ItemData = load(DISH % "con_broth_bone")
	var health: Node = _player.health
	var full: float = health.max_health
	await _frames(3)                     # i livelli dei piatti appena fatti riempiono la vita: adesso, non a metà dei conti
	health.health = 20.0
	for i in 40:                         # il gesto: mezzo secondo camminando piano; chi picchietta non lo fa ricominciare
		_player.use_item(stew)
		await _frames(1)
	await _frames(50)
	_check(health.health < 20.0 + stew.heal * 0.5, "stufato: la vita sale man mano (%.1f)" % health.health)
	await _frames(ceili(stew.heal_time * 60.0))
	_check(health.health >= 20.0 + stew.heal - 0.1, "stufato: +%d di vita in %d secondi (%.1f)" % [stew.heal, stew.heal_time, health.health])
	_check(is_equal_approx(health.max_health, full + 20.0) and _player.stats.has_buff(&"food"), "stufato: vita massima %d" % health.max_health)
	await _frames(60)
	_player.use_item(broth)
	await _frames(90)
	_check(is_equal_approx(health.max_health, full) and _player.stats.value(3) > 0.5, "il brodo prende il posto dello stufato")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(_player.stats.state()))   # come passa dal file
	_player.stats.restore({})
	_check(not _player.stats.has_buff(&"food"), "partita nuova: nessun effetto")
	_player.stats.restore(kept)
	_check(_player.stats.has_buff(&"food") and _player.stats.value(3) > 0.5, "chiudendo il gioco il pasto non si perde")
	_player.stats._process(broth.buff_time + 1.0)
	_check(not _player.stats.has_buff(&"food"), "finito il tempo l'effetto passa")

	# 4. Ogni piatto: icona, un effetto solo (il brodo due: è l'unico che scalda), 5–10 minuti, sotto i tetti
	for id in ["con_meat_roast", "con_smoked_meat", "con_stew_hunter", "con_broth_bone", "con_mead_berry", "con_soup_mushroom"]:
		var dish: ItemData = load(DISH % id)
		var fine: bool = dish.icon != null and dish.is_food and dish.buffs.size() == (2 if id == "con_broth_bone" else 1) and dish.buff_time >= 300.0 and dish.buff_time <= 600.0
		for buff: Resource in dish.buffs:
			fine = fine and buff.value > 0.0 and buff.value <= CAPS.get(buff.stat, 0.0)
		_check(fine, "%s: %d di vita, %d minuti" % [dish.display_name, dish.heal, dish.buff_time / 60.0])

	# 5. L'infuso del berserkr è l'eccezione: niente vita, il doppio del tetto sul danno, corto, e si paga prendendo di più
	var brew: ItemData = load(DISH % "con_brew_berserker")
	_player.stats.restore({})
	var bare: float = _player.stats.value(4)
	var plain: float = _hurt(20.0)
	_player.inventory.add_item(brew)
	health.health = health.max_health
	_player.use_item(brew)               # a vita piena si beve lo stesso
	await _frames(90)
	_check(is_equal_approx(_player.stats.value(4), bare + 0.2) and is_equal_approx(health.health, health.max_health), "infuso: danno +20%, niente vita")
	var mad: float = _hurt(20.0)
	_check(mad > plain * 1.1 and mad < plain * 1.25, "e un colpo da 20 ne toglie %.1f invece di %.1f" % [mad, plain])
	_player.stats._process(brew.buff_time + 1.0)
	_check(brew.buff_time == 180.0 and is_equal_approx(_player.stats.value(4), bare), "dopo tre minuti passa")

	print("COOKING ok" if _fails == 0 else "COOKING %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Quanta vita toglie un colpo al PG, che poi torna com'era.
func _hurt(amount: float) -> float:
	var health: Node = _player.health
	health.health = health.max_health
	health.damage(amount)
	var lost: float = health.max_health - health.health
	health.health = health.max_health
	return lost


func _frames(n: int) -> void:
	for f in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
