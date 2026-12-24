extends SceneTree
## Prova headless del distruggere oggetti nello Zaino (docs/ui.md → «Distruggere oggetti nello Zaino»): cestino con
## conferma e quantità per una pila, selezione multipla dal pulsante, scheda dalla pressione lunga, avviso per gli oggetti
## di valore, trascinamento sul cestino, pannello richiuso che riparte pulito. Salvataggio in un file temporaneo.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_destroy.gd
## Esce con 0 se tutto passa (riga finale `DESTROY ok`), 1 altrimenti.

const SAVE := "user://test_destroy/character.json"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")
const AXE: ItemData = preload("res://data/items/weapons/weapon_axe_war.tres")

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")   # come il gioco: la schermata di caricamento cerca current_scene
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	var inv: Node = _player.inventory
	var hud: Node = _main.get_node("Hud")
	var panel: Control = _main.get_node("Hud/Root/InventoryPanel")
	var dialog: Control = panel.get_node("%DestroyDialog")

	# 1. Inventario: remove_at toglie da caselle precise
	(WOOD as ItemData).set(&"max_stack", 100)                              # solo in memoria: le prove contano su una pila da 30 (in gioco 20)
	inv.clear()
	inv.add_item(WOOD, 30)
	inv.add_item(STONE, 5)
	inv.remove_at({0: 10, 1: 99} as Dictionary[int, int])
	_check(inv.slots[0].quantity == 20 and inv.slots[1].is_empty(), "remove_at: 10 dalla pila, la seconda svuotata")

	# 2. Cestino: conferma di una pila, si sceglie quanti
	hud._toggle(panel, true)
	await _frames(2)
	panel._select(0)
	_check(not panel.get_node("%Trash").disabled, "cestino acceso con un oggetto scelto")
	panel.get_node("%Trash").pressed.emit()
	_check(dialog.visible and dialog.get_node("%Single").visible and dialog.get_node("%Stack").visible, "conferma di una pila, con la quantità")
	var amount: Range = dialog.get_node("%Amount")
	_check(amount.max_value == 20 and amount.value == 20, "parte da tutti (%d / %d)" % [amount.value, amount.max_value])
	_check(not dialog.get_node("%Warn").visible, "legno: nessun avviso")
	dialog.get_node("%Minus").pressed.emit()
	_check(dialog.get_node("%Confirm").text == "Distruggi 19", "meno uno: «%s»" % dialog.get_node("%Confirm").text)
	dialog.get_node("%Cancel").pressed.emit()
	_check(not dialog.visible and inv.get_item_count(WOOD) == 20, "Annulla: niente distrutto")
	panel.get_node("%Trash").pressed.emit()
	amount.value = 7
	dialog.get_node("%Confirm").pressed.emit()
	_check(not dialog.visible and inv.get_item_count(WOOD) == 13, "Distruggi 7: ne restano 13 (%d)" % inv.get_item_count(WOOD))
	panel._select(5)
	_check(panel.get_node("%Trash").disabled, "casella vuota: cestino spento")

	# 3. Selezione multipla dal pulsante, con un oggetto raro
	inv.clear()
	inv.add_item(WOOD, 13)
	inv.add_item(STONE, 5)
	inv.add_item(AXE, 1)
	panel.get_node("%Select").button_pressed = true
	_check(panel._selecting and panel.get_node("%SelectRow").visible and not panel.get_node("%Row").visible, "Seleziona: barra della selezione")
	_check(panel.get_node("%SelectDestroy").disabled, "nessuna casella: Distruggi spento")
	panel._select(1)
	panel._select(2)
	panel._select(4)                                 # vuota: non si spunta
	_check(panel._slots[1]._tick.visible and panel._slots[1]._tick.texture == panel._slots[1].TICK_ON
			and panel._slots[0]._tick.texture == panel._slots[0].TICK_OFF and not panel._slots[4]._tick.visible, "pallini: spuntate, vuote, nessuno sulle caselle vuote")
	_check(panel.get_node("%SelectDestroy").text == "Distruggi (2)", "«%s»" % panel.get_node("%SelectDestroy").text)
	panel.get_node("%SelectDestroy").pressed.emit()
	_check(dialog.visible and dialog.get_node("%Multi").visible and dialog.get_node("%List").get_child_count() == 2, "conferma di più caselle")
	_check(dialog.get_node("%Warn").visible and "Ascia da guerra (raro)" in dialog.get_node("%WarnText").text, "avviso: «%s»" % dialog.get_node("%WarnText").text)
	_check(dialog.get_node("%Summary").text == "2 oggetti · 6 pezzi in tutto", "«%s»" % dialog.get_node("%Summary").text)
	dialog.get_node("%Confirm").pressed.emit()
	_check(inv.get_item_count(STONE) == 0 and inv.get_item_count(AXE) == 0 and inv.get_item_count(WOOD) == 13, "pile intere distrutte, il resto c'è")
	_check(not panel._selecting and not panel.get_node("%Select").button_pressed and panel._slots[0].drag_index == 0, "dopo: selezione spenta, si trascina di nuovo")

	# 4. Pressione lunga: scheda dell'oggetto, niente selezione; il rilascio la chiude e non è un tocco
	var slot0: ItemSlot = panel._slots[0]
	slot0.button_down.emit()
	await create_timer(0.7).timeout
	_check(not panel._selecting and slot0.sheet().visible, "pressione lunga: scheda, niente selezione")
	var picked_before: int = panel._selected
	slot0.button_up.emit()
	panel._select(0)
	_check(not slot0.sheet().visible and panel._selected == picked_before, "rilascio: scheda chiusa, nessun tocco")
	slot0.button_down.emit()
	slot0.button_up.emit()                            # rilasciata prima: niente scheda
	await create_timer(0.7).timeout
	_check(not slot0.sheet().visible, "pressione corta: niente scheda")
	# Ovunque ci sia l'icona: Crafting (ricetta) e slot rapidi (spenta, lì assegna)
	hud._toggle(panel, false)
	var crafting: Control = _main.get_node("Hud/Root/CraftingPanel")
	hud._toggle(crafting, true)
	await _frames(2)
	var tile: ItemSlot = crafting._grid.get_child(0) if "_grid" in crafting else null
	if tile == null:
		for c in crafting.find_children("*", "ItemSlot", true, false):
			if c.item and c.is_visible_in_tree():
				tile = c
				break
	tile.button_down.emit()
	await create_timer(0.7).timeout
	_check(tile.sheet().visible and tile.sheet()._name.text == tile.item.display_name, "Crafting: scheda di «%s»" % tile.item.display_name)
	tile.button_up.emit()
	hud._toggle(crafting, false)
	var quick: ItemSlot = hud._quick[0]
	_check(not quick.tooltip, "slot rapidi: niente scheda (pressione lunga = assegna)")
	hud._toggle(panel, true)
	await _frames(2)

	# 5. Trascinare sul cestino
	_check(panel._trash_can_drop(Vector2.ZERO, 0) and not panel._trash_can_drop(Vector2.ZERO, panel._hand), "il cestino prende le caselle dello zaino, non l'equipaggiamento")
	panel._trash_drop(Vector2.ZERO, 0)
	_check(dialog.visible and panel._selected == 0 and amount.max_value == 13, "trascinato sul cestino: conferma della casella")

	# 6. Richiuso: niente conferma né selezione alla riapertura
	panel.get_node("%Select").button_pressed = true
	hud._toggle(panel, false)
	await _frames(2)
	hud._toggle(panel, true)
	await _frames(2)
	_check(not dialog.visible and not panel._selecting, "riaperto pulito")
	_check(inv.get_item_count(WOOD) == 13, "nulla distrutto chiudendo")

	# 7. Rovistando: le stesse cose dal pannello del Bottino, solo per lo zaino
	hud._toggle(panel, false)
	inv.clear()
	inv.add_item(WOOD, 13)
	inv.add_item(STONE, 5)
	inv.add_item(AXE, 1)
	var chest: Node3D = load("res://data/build/build_chest_wood.tres").scene.instantiate()
	_main.map.add_child(chest)
	chest.global_position = _player.global_position
	var loot: Node = chest.get_node("Loot")
	loot.keep = false                                 # come un cadavere: niente Deposita
	loot.inventory.add_item(WOOD, 4)
	var bin: Control = _main.get_node("Hud/Root/LootPanel")
	var ask: Control = bin.get_node("%DestroyDialog")
	hud._open_loot(loot)
	await _frames(2)
	_check(bin.get_node("%Trash").disabled, "Bottino: niente scelto, cestino spento")
	bin._tap(0)
	_check(bin.get_node("%Trash").disabled, "Bottino: scelta una cosa del cadavere, cestino spento")
	bin._tap(bin.BAG)
	bin.get_node("%Trash").pressed.emit()
	_check(ask.visible and ask.get_node("%Amount").max_value == 13, "Bottino: cestino, conferma della pila dello zaino")
	ask.get_node("%Amount").value = 3
	ask.get_node("%Confirm").pressed.emit()
	_check(inv.get_item_count(WOOD) == 10 and loot.inventory.get_item_count(WOOD) == 4, "Bottino: distrutti 3 dello zaino, il cadavere resta com'era")
	_check(bin._trash_can_drop(Vector2.ZERO, bin.BAG) and not bin._trash_can_drop(Vector2.ZERO, 0), "Bottino: sul cestino solo le cose dello zaino")
	bin.get_node("%Select").button_pressed = true
	bin._tap(0)                                       # del cadavere: non si spunta
	bin._tap(bin.BAG + 1)
	bin._tap(bin.BAG + 2)
	_check(bin.get_node("%SelectDestroy").text == "Distruggi (2)" and not bin.get_node("%Trash").visible and bin._bag[0].drag_index == -1, "Bottino: selezione, due scelti")
	bin.get_node("%SelectDestroy").pressed.emit()
	_check(ask.visible and hud.close_top_panel() and not ask.visible and bin.visible, "Bottino: Esc chiude prima la conferma")
	bin.get_node("%SelectDestroy").pressed.emit()
	ask.get_node("%Confirm").pressed.emit()
	_check(inv.get_item_count(STONE) == 0 and inv.get_item_count(AXE) == 0 and inv.get_item_count(WOOD) == 10 and not bin._selecting, "Bottino: distrutti insieme, selezione spenta")
	bin.get_node("%Select").button_pressed = true
	bin._tap(bin.BAG)
	bin.get_node("%SelectDestroy").pressed.emit()
	bin.hide()
	hud._open_loot(loot)
	await _frames(2)
	_check(not ask.visible and not bin._selecting and inv.get_item_count(WOOD) == 10, "Bottino: riaperto pulito, nulla distrutto")
	bin.hide()

	print("DESTROY ok" if _fails == 0 else "DESTROY: %d errori" % _fails)
	quit(1 if _fails else 0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
