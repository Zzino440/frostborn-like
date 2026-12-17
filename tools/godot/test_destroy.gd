extends SceneTree
## Prova headless del distruggere oggetti nello Zaino (docs/ui.md → «Distruggere oggetti nello Zaino»): cestino con
## conferma e quantità per una pila, selezione multipla dal pulsante e dalla pressione lunga, avviso per gli oggetti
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

	# 4. Pressione lunga: entra in selezione con la casella spuntata; il rilascio non la toglie
	panel._on_slot_down(0)
	await create_timer(0.7).timeout
	_check(panel._selecting and panel._checked.has(0), "pressione lunga: selezione con la casella")
	panel._on_slot_up()
	panel._select(0)
	await process_frame
	_check(panel._checked.has(0), "il rilascio della pressione lunga non la toglie")
	panel._select(0)
	_check(not panel._checked.has(0), "tocco dopo: la toglie")
	panel._on_slot_down(0)                            # in selezione la pressione lunga non fa nulla
	panel.get_node("%SelectCancel").pressed.emit()
	_check(not panel._selecting, "Annulla: fuori dalla selezione")
	panel._on_slot_down(0)
	panel._on_slot_up()                               # rilasciata prima: niente selezione
	await create_timer(0.7).timeout
	_check(not panel._selecting, "pressione corta: niente selezione")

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

	print("DESTROY ok" if _fails == 0 else "DESTROY: %d errori" % _fails)
	quit(1 if _fails else 0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
