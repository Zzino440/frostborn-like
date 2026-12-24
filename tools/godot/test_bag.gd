extends SceneTree
## Prova headless delle comodità dello zaino: slot rapidi con cibo e cure (posto fisso, scelta, salvataggio, tasti spenti sotto un
## pannello), «Ordina», «Dividi», «Deposita uguali», scheda dell'oggetto (a cosa serve, confronto), quello che non entra a terra.
## Uso: godot --headless --fixed-fps 60 --path . --script tools/godot/test_bag.gd → BAG ok

const SAVE := "user://test_bag/character.json"
const RES := "res://data/items/resources/"

var _fails := 0
var _main: Node
var _player
var _hud


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["  ok  " if ok else "  NO  ", what])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var save := root.get_node(^"SaveGame")
	for copy in ["", ".bak", ".day.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + copy))
	save.path = SAVE
	save.enabled = true
	await _start()
	var wood: ItemData = load(RES + "res_wood_base.tres")
	var stone: ItemData = load(RES + "res_stone_base.tres")
	var salve: ItemData = load("res://data/items/consumables/con_salve_base.tres")
	var bandage: ItemData = load("res://data/items/consumables/con_bandage_base.tres")
	var spear: ItemData = load("res://data/items/weapons/weapon_spear_base.tres")
	var sword: ItemData = load("res://data/items/weapons/weapon_sword_steel.tres")
	var pick: ItemData = load("res://data/items/tools/tool_pickaxe_base.tres")
	var bag: Inventory = _player.inventory
	_player.hold_item(null)
	bag.clear()

	# 1. Slot rapidi: armi da sinistra, cure da destra, posto fisso
	var quick: Node = _hud.get_node("%QuickSlots")
	bag.add_item(spear)
	bag.add_item(sword)
	bag.add_item(salve, 3)
	bag.add_item(wood, 10)
	bag.add_item(pick)
	await _frames(2)
	_check(quick.slots[0].item == spear and quick.slots[1].item == sword and quick.slots[4].item == salve, "armi a sinistra, unguento a destra")
	_check(quick.slots[2].item == null and quick.slots[3].item == null, "legno e piccone non ci vanno")
	_check(quick.slots[4]._quantity.text == "3", "si vede quanti ne restano")
	quick.use(1)
	await _frames(2)
	_check(_player.held == sword and quick.slots[1].item == sword and quick.slots[0].item == spear, "impugnata la spada: nessuno cambia posto")
	var arc: Node = _hud.get_node(^"Root/Attack/Wear")
	var fresh: float = arc._left
	_player.use_up(sword, sword.durability * 0.8)
	await _frames(2)
	_check(is_equal_approx(fresh, 1.0) and arc._left > 0.0 and arc._left < 0.25, "l'usura della spada si vede nel cerchio di Attacco (%.2f, era %.2f)" % [arc._left, fresh])
	_player.health.damage(50.0)
	var hurt: float = _player.health.health
	quick.use(4)
	await create_timer(1.5).timeout
	_check(_player.health.health > hurt and bag.get_item_count(salve) == 2, "un tocco sull'unguento cura (%.0f, erano %.0f)" % [_player.health.health, hurt])

	# 2. Scelta a mano: pressione lunga, scambio, slot che resta suo anche finito
	quick.slots[4].button_down.emit()
	await create_timer(0.7).timeout
	var box: Rect2 = quick.picker._panel.get_global_rect()
	_check(quick.picker.visible and Rect2(0, 0, 1280, 720).encloses(box) and box.end.y <= quick.slots[4].global_position.y, "pressione lunga: si sceglie, sopra lo slot")
	quick.slots[4].button_up.emit()
	quick.slots[4].pressed.emit()
	_check(bag.get_item_count(salve) == 2, "il rilascio non usa niente")
	quick.picker._pick(spear)
	await _frames(2)
	_check(quick.slots[4].item == spear and quick.slots[0].item == salve and not quick.picker.visible, "lancia nel quinto, l'unguento prende il suo posto")
	quick._choose(2, salve)
	bag.remove_item(salve, 2)
	await _frames(2)
	_check(quick.slots[2].item == salve and quick.slots[2].modulate.a < 0.9, "scelto e finito: resta lì, spento")
	bag.add_item(bandage, 2)
	await _frames(2)
	await _restart()
	bag = _player.inventory
	quick = _hud.get_node("%QuickSlots")
	_check(quick.slots[4].item == spear and quick.slots[2].item == salve and quick._chosen[2], "dopo il riavvio i posti sono gli stessi")

	# 3. Sotto un pannello i tasti di gioco non contano
	var panel: Control = _hud.get_node("%InventoryPanel")
	_hud._toggle(panel, true)
	await _frames(2)
	var held: ItemData = _player.held
	_key(KEY_0)
	_key(KEY_SPACE)
	_check(_player.held == held and not _player.attacking, "zaino aperto: 0 e Spazio non fanno niente")

	# 4. Ordina e Dividi
	bag.clear()
	for i in [7, 9, 12]:
		bag.slots[i].item = wood
		bag.slots[i].quantity = 5
	bag.slots[3].item = stone
	bag.slots[3].quantity = 4
	bag.slots[14].item = spear
	bag.slots[14].quantity = 1
	bag.changed.emit()
	panel.get_node("%Sort").pressed.emit()
	_check(bag.slots[0].item == spear and bag.slots[1].item == wood and bag.slots[1].quantity == 15 and bag.slots[2].item == stone \
			and bag.slots[3].is_empty(), "Ordina: arma davanti, pile unite, vuote in fondo")
	panel._select(1)
	_check(panel._action.text == "Dividi" and not panel._action.disabled, "materiale scelto: «Dividi»")
	panel._on_action()
	_check(bag.slots[1].quantity == 8 and bag.slots[3].item == wood and bag.slots[3].quantity == 7 and panel._selected == 3, "metà pila in una casella vuota")

	# 5. Scheda: a cosa serve, che cos'è, confronto con l'arma in mano
	_player.hold_item(null)
	_player.hold_item(spear)
	var sheet: ItemTooltip = panel._slots[0].sheet()
	sheet.show_for(sword, panel._slots[0])
	await _frames(2)
	var texts := sheet._stats.get_children().map(func(l: Label) -> String: return l.text)
	_check("Danno" in texts and "+%d" % roundi(sword.attack.damage - spear.attack.damage) in texts, "spada contro lancia: %s" % ", ".join(texts))
	sheet.show_for(wood, panel._slots[0])
	_check(sheet._uses.visible and "Piccone" in sheet._uses.text and "altri" in sheet._uses.text, "legno: «%s»" % sheet._uses.text)
	_check(ItemTooltip.kind_name(salve) == "Cura" and ItemTooltip.kind_name(wood) == "Materiale", "unguento = Cura, legno = Materiale")
	sheet.hide()

	# 5b. Forza, targhette e freccia «più forte di adesso»
	bag.clear()
	var hat: ItemData = load("res://data/items/wear/wear_helmet_hunter.tres")
	var axe: ItemData = load("res://data/items/weapons/weapon_axe_war.tres")
	bag.add_item(axe)
	bag.add_item(hat)
	bag.add_item(pick)
	await create_timer(0.6).timeout
	_check(panel._power.text == str(_player.power()) and panel.get_node("%Stats").get_child(0).is_ancestor_of(panel._power), "pillola Forza %s, la prima" % panel._power.text)
	_check(panel._slots[0]._better.visible and panel._slots[1]._better.visible and not panel._slots[2]._better.visible, "freccia su ascia e berretto, non sul piccone")
	panel._select(0)
	var facts := panel.get_node("%Facts").get_children().map(func(l: Label) -> String: return l.text)
	_check("Forza %d » %d" % [spear.power, axe.power] in facts and panel._description.max_lines_visible == 1, "ascia scelta: %s" % ", ".join(facts))
	panel._set_selecting(true)
	_check(not panel._slots[0]._better.visible, "coi pallini della selezione la freccia non si vede")
	panel._set_selecting(false)
	_check(panel._slots[0]._better.visible, "finita la selezione torna")
	var strength: int = _player.power()
	panel._on_action()
	await create_timer(0.6).timeout
	_check(_player.held == axe and panel._slots.all(func(s: ItemSlot) -> bool: return s.item != spear or not s._better.visible), "impugnata: sulla lancia niente freccia")
	_check(_player.power() == strength + axe.power - spear.power and panel._power.text == str(_player.power()), "la Forza conta fino a %d" % _player.power())
	panel._select(bag.slots.find_custom(func(s: Inventory.Slot) -> bool: return s.item == pick))
	_check(not panel.get_node("%Facts").visible and panel._description.max_lines_visible == 3, "un attrezzo non ha targhette")
	bag.clear()
	bag.add_item(wood, 15)
	bag.add_item(stone, 4)

	# 6. Baule: Deposita uguali
	var chest := LootContainer.new()
	_main.map.add_child(chest)
	chest.fill({wood: 2})
	chest.keep = true
	_check(chest.put_same(_player) == 15 and chest.inventory.get_item_count(wood) == 17, "Deposita uguali: tutto il legno")
	_check(bag.has_item(stone, 4), "la pietra, che nel baule non c'è, resta")
	chest.free()

	# 7. Zaino pieno: quello che non entra è a terra
	bag.clear()
	for slot in bag.slots:
		slot.item = pick
		slot.quantity = 1
	bag.changed.emit()
	_check(_player.gather_item(stone, 6) == 6, "zaino pieno: non entra")
	await _frames(2)
	var ground := get_nodes_in_group(LootContainer.GROUP).filter(func(n: Node) -> bool: return n is DeathSack)
	_check(ground.size() == 1 and LootContainer.of(ground[0]).inventory.get_item_count(stone) == 6, "le 6 pietre sono in un sacchetto ai piedi")

	print("BAG ok" if _fails == 0 else "BAG %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		_hud._unhandled_input(event)


func _restart() -> void:
	root.get_node(^"SaveGame").save()
	_main.queue_free()
	await _frames(3)
	await _start()


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED or _main.get_node("LoadingScreen").visible:
		await process_frame
	await _frames(5)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
