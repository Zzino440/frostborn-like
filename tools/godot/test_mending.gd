extends SceneTree
## Prova headless dell'usura dei vestiti e della riparazione a casa (docs/balance.md → «I vestiti si consumano», «Riparare»): dove
## arrivano i colpi, il pezzo logoro che dà la metà, niente finché non c'è il banco delle riparazioni, poi «Ripara tutto» e «Ripara»
## dallo Zaino coi materiali dei bauli, materiali che non bastano, armi vecchie lasciate stare, due pezzi uguali consumati in modo
## diverso, salvataggio, miglioramento, riga del ritorno.
## Uso: godot --headless --fixed-fps 60 --path . --script tools/godot/test_mending.gd → MENDING ok

const SAVE := "user://test_mending/character.json"
const ITEM := "res://data/items/%s.tres"
const HEAD := 0
const CHEST := 1

var _fails := 0
var _main: Node
var _player: Node
var _hud: Node
var _plot: Node3D
var _mending: GDScript
var _supplies: GDScript
var _rope: ItemData
var _chest: Node                         ## il baule di casa


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var save: Node = root.get_node(^"SaveGame")
	for copy in ["", ".bak", ".day.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + copy))
	save.path = SAVE
	save.enabled = true
	_mending = load("res://game/systems/crafting/mending.gd")
	_supplies = load("res://game/systems/crafting/supplies.gd")
	_rope = load(ITEM % "resources/res_rope_base")
	await _start()
	root.get_node(^"Hearth").level = 4
	root.get_node(^"Progress").level = 18
	_plot.place(load("res://data/build/build_floor_wood.tres"), Vector2i(1, 1))
	_plot.place(load("res://data/build/build_chest_wood.tres"), Vector3i(1, 1, 2))
	await _frames(3)
	_chest = _plot.node_at(Vector3i(1, 1, 2)).get_node("Loot")
	_home()
	_every_item()
	_blows()
	await _worn_out()
	await _no_bench()
	await _mend_all()
	await _scarce()
	await _one_by_one()
	_spare_arms()
	_twins()
	await _reload()
	_upgrade()
	await _homecoming()
	print("MENDING ok" if _fails == 0 else "MENDING: %d NO" % _fails)
	quit(0 if _fails == 0 else 1)


## Ogni vestito, arma e attrezzo si consuma e sa con cosa si ripara.
func _every_item() -> void:
	var bare := PackedStringArray()
	for folder in ["wear", "weapons", "tools"]:
		for file in DirAccess.get_files_at("res://data/items/" + folder):
			var item: ItemData = load("res://data/items/%s/%s" % [folder, file])
			if not _mending.can_mend(item) or item.mend_count < 1:
				bare.append(file)
	_check(bare.is_empty(), "tutti si consumano e si riparano %s" % ", ".join(bare))


func _blows() -> void:
	_dress("hunter")
	for i in 12:
		_hit()
	var wear: Dictionary = _player.equipment.wear
	_check(wear[CHEST] == 4.0 and wear.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0) == 12.0 \
			and [0, 2, 3, 4].all(func(slot: int) -> bool: return wear[slot] == 2.0), "dodici colpi: quattro al torso, due a testa agli altri %s" % [wear])
	_player.unwear(HEAD)
	for i in 6:
		_hit()
	_check(wear[CHEST] == 6.0 and wear[2] == 3.0 and not wear.has(HEAD), "a testa nuda il suo colpo non lo prende nessuno")
	_dress("studded")
	for i in 6:
		_hit()
	_check(is_equal_approx(_player.equipment.wear[CHEST], 1.8), "coi bracciali del battitore si consumano il 10%% in meno (%.2f)" % _player.equipment.wear[CHEST])


func _worn_out() -> void:
	_dress("hunter")
	var coat: ItemData = _player.equipment.get_item(CHEST)
	var defense := _sum(coat, 0)
	var whole: float = _player.equipment.get_stat(0)
	var power: int = _player.power()
	var told: Array[String] = []
	var toasts: Node = _hud.get_node("%ItemToasts")
	_player.equipment.set_item(CHEST, coat, coat.durability - 1.0)
	_player.wear_changed.connect(func(item: ItemData, left: float) -> void: told.append("%s %.2f" % [item.id, left]))
	for i in 12:
		_hit()
	await _frames(2)
	_check(_player.equipment.get_item(CHEST) == coat and _player.equipment.is_worn_out(CHEST), "a zero la casacca resta addosso, logora")
	_check(is_equal_approx(_player.equipment.get_stat(0), whole - defense * 0.5), "e dà la metà della difesa (%.2f, era %.2f)" % [_player.equipment.get_stat(0), whole])
	_check(_player.power() == power - (coat.power - roundi(coat.power * 0.5)), "e la metà della Forza (%d, era %d)" % [_player.power(), power])
	_check(told.count("wear_coat_hunter 0.00") == 1, "l'avviso «Da riparare» parte una volta sola")
	_check(toasts.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == "Da riparare"), "e si legge a schermo")


## Senza il banco non si ripara, e il gioco dice cosa serve; costruito, ci si va e si apre lo Zaino.
func _no_bench() -> void:
	_dress("hunter")
	_empty()
	_chest.inventory.add_item(_rope, 10)
	_player.equipment.set_item(HEAD, _player.equipment.get_item(HEAD), 9.0)
	var panel: Control = _hud.get_node("%InventoryPanel")
	_hud._toggle(panel, true)
	panel._on_equip_pressed(panel._wear[HEAD])
	await _frames(2)
	var text: String = panel.get_node("%ItemDescription").text
	_check(not panel.get_node("%Mend").visible and not panel.get_node("%MendOne").visible and not _mending.mend_all_and_tell(_player), "senza banco niente pulsanti")
	_check(text == "Consumato: si ripara al banco delle riparazioni (focolare 3).", "la scheda dice dove: «%s»" % text)
	_hud.close_panels()
	var card: Node = _hud.get_node("%Homecoming")
	var lines: Array = card._next_steps().filter(func(l: Dictionary) -> bool: return l.text.contains("banco delle riparazioni"))
	_check(lines.size() == 1, "e tornando a casa la scheda lo propone")
	lines[0].action.call()
	await _frames(3)
	_check(_hud.get_node("%CraftingPanel").visible and _hud.get_node("%CraftingPanel")._shown[_hud.get_node("%CraftingPanel")._selected].result.id == &"build_mending_bench", "un tocco e il Crafting è sulla sua ricetta")
	_hud.close_panels()
	root.get_node(^"Hearth").level = 2
	_check(card._next_steps().all(func(l: Dictionary) -> bool: return not l.text.contains("banco delle riparazioni")), "col focolare al 2 non se ne parla ancora")
	root.get_node(^"Hearth").level = 4
	var piece: Resource = load("res://data/build/build_mending_bench.tres")
	var free := range(100).map(func(i: int) -> Vector3i: return Vector3i(i % 10, i / 10, 3)).filter(func(cell: Vector3i) -> bool: return _plot.check(piece, cell) == "")
	_check(free.size() > 20, "il banco si posa nel recinto (%d caselle)" % free.size())
	var spot: Vector3i = free[0]
	_plot.place(piece, spot)
	await _frames(3)
	_check(_mending.unlocked() and _plot.check(piece, free[-1]) == "Ne hai già uno", "ne basta uno")
	var use: Node = _plot.node_at(spot).get_children().filter(func(n: Node) -> bool: return n.has_signal(&"used"))[0]
	use.use(_player)
	await _frames(2)
	_check(panel.visible and panel.get_node("%Mend").visible, "toccato, apre lo Zaino con «Ripara tutto»")
	_hud.close_panels()


## Zaino aperto in casa: il costo sul pulsante, i materiali dal baule, tutto a nuovo.
func _mend_all() -> void:
	_dress("hunter")
	_empty()
	_player.hold_item(null)
	for i in 12:
		_hit()
	var panel: Control = _hud.get_node("%InventoryPanel")
	_chest.inventory.add_item(_rope, 5)
	_hud._toggle(panel, true)
	await _frames(3)
	var button: Button = panel.get_node("%Mend")
	_check(button.visible and panel.get_node("%Price").get_child(1).text.strip_edges() == "3", "dodici colpi in tutto: tre funi")
	_check(button.size.x >= button.get_combined_minimum_size().x and panel.get_node("%Price").get_global_rect().position.x > button.global_position.x + 120.0,
			"il costo sta nel pulsante, a destra della scritta (%.0f px)" % button.size.x)
	var bench: Node = _plot.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.get("station") == &"mending_bench")[0]
	var stone: Node3D = bench.get_node(^"Model/Grindstone")
	var still := stone.rotation.z
	button.pressed.emit()
	await _frames(3)
	_check(_supplies.count(_rope, _player) == 2 and _player.equipment.wear.values().all(func(w: float) -> bool: return w == 0.0), "tutto come nuovo, tre funi in meno nel baule")
	_check(not button.visible, "e non c'è più niente da riparare")
	_hit()
	panel._refresh()
	_check(not button.visible, "per un colpo solo non lo si propone")
	_player.global_position = _plot.global_position + Vector3(0.0, 0.2, 25.0)
	for i in 6:
		_hit()
	panel._refresh()
	_check(not button.visible and not panel.get_node("%MendOne").visible, "fuori casa non si ripara")
	_home()
	var sound: AudioStreamPlayer3D = bench.get_node(^"Sound")
	_check(stone.rotation.z == still and bench.is_processing() and not sound.playing, "la mola aspetta zitta che si chiuda lo Zaino")
	_hud.close_panels()
	await _frames(60)
	_check(sound.playing and sound.bus == &"SFX", "e si sente")
	_check(stone.rotation.z != still and bench.find_children("*", "CPUParticles3D", true, false).size() > 0, "poi gira e fa scintille")
	await _frames(240)
	_check(not bench.is_processing(), "e si ferma da sola")


## Una fune sola per tre pezzi: va al più malridotto.
func _scarce() -> void:
	_dress("hunter")
	_empty()
	_chest.inventory.add_item(_rope, 1)
	var worn: Dictionary = _player.equipment.worn
	_player.equipment.set_item(HEAD, worn[HEAD], 12.0)
	_player.equipment.set_item(2, worn[2], 6.0)
	_check(_mending.mend_all_and_tell(_player) and _player.equipment.wear[HEAD] == 8.0 and _player.equipment.wear[2] == 6.0 and _supplies.count(_rope, _player) == 0,
			"una fune: il cappello che stava peggio torna su di quattro colpi")
	_check(not _mending.mend_all_and_tell(_player) and _player.equipment.wear[HEAD] == 8.0, "finite le funi non si ripara")
	await _frames(2)


## Il pezzo scelto nello Zaino, col martello nella scheda.
func _one_by_one() -> void:
	_dress("hunter")
	_empty()
	var sword: ItemData = load(ITEM % "weapons/weapon_sword_steel")
	var iron: ItemData = load(ITEM % "resources/res_ingot_iron_base")
	_player.inventory.add_worn(sword, 300.0)
	_player.inventory.add_item(iron, 5)
	_player.equipment.set_item(CHEST, _player.equipment.get_item(CHEST), 24.0)
	var panel: Control = _hud.get_node("%InventoryPanel")
	_hud._toggle(panel, true)
	await _frames(2)
	panel._select(0)
	var text: Label = panel.get_node("%ItemDescription")
	_check(panel.get_node("%MendOne").visible and text.text == "Si ripara con 3 Lingotto di ferro", "spada consumata: «%s»" % text.text)
	panel.get_node("%MendOne").pressed.emit()
	await _frames(2)
	_check(_player.inventory.slots[0].wear == 0.0 and _supplies.count(iron, _player) == 2 and not panel.get_node("%MendOne").visible, "riparata con tre lingotti")
	_check(text.text == sword.description, "e torna la sua descrizione")
	panel._on_equip_pressed(panel._wear[CHEST])
	_check(text.text == "Dà la metà finché non si ripara: 6 Fune, ne hai 0", "casacca logora: «%s»" % text.text)
	panel.get_node("%MendOne").pressed.emit()
	_check(_player.equipment.is_worn_out(CHEST), "senza funi resta com'è")
	_chest.inventory.add_item(_rope, 6)
	panel.get_node("%MendOne").pressed.emit()
	_check(_player.equipment.condition(CHEST) == 1.0 and _supplies.count(_rope, _player) == 0, "con sei funi torna nuova")
	_hud.close_panels()


## «Ripara tutto» guarda le armi e gli attrezzi che si usano, non i vecchi.
func _spare_arms() -> void:
	_dress("hunter")
	_empty()
	for id: String in ["weapons/weapon_spear_base", "weapons/weapon_sword_steel", "weapons/weapon_axe_war", "tools/tool_axe_base", "tools/tool_axe_iron", "tools/tool_pickaxe_base"]:
		var item: ItemData = load(ITEM % id)
		_player.inventory.add_worn(item, item.durability * 0.5)
	var names: Array = _mending.due(_player).map(func(piece: RefCounted) -> String: return piece.item.id)
	names.sort()
	_check(names == ["tool_axe_iron", "tool_pickaxe_base", "weapon_axe_war", "weapon_sword_steel"], "solo le armi più forti e l'attrezzo migliore di ogni tipo: %s" % [names])


## Due berretti uguali: si mette quello scelto, e ognuno si tiene la sua usura.
func _twins() -> void:
	_dress("hunter")
	_empty()
	var hat: ItemData = _player.equipment.get_item(HEAD)
	_player.equipment.set_item(HEAD, hat, 10.0)
	_player.inventory.add_worn(hat, 6.0)
	_player.inventory.add_worn(hat, 2.0)
	_player.wear_item(hat, _player.inventory.slots[0])
	_check(_player.equipment.wear[HEAD] == 6.0 and _player.inventory.slots[0].wear == 10.0 and _player.inventory.get_item_count(hat) == 2, "scambiato con quello scelto")
	_player.unwear(HEAD)
	_check(_player.equipment.get_item(HEAD) == null and _player.inventory.slots.any(func(slot: RefCounted) -> bool: return slot.item == hat and slot.wear == 6.0), "tolto, si tiene la sua usura")
	_player.wear_item(hat)
	_check(_player.equipment.wear[HEAD] == 2.0, "senza sceglierlo si mette il più intero")


func _reload() -> void:
	_dress("hunter")
	_empty()
	_player.equipment.set_item(CHEST, _player.equipment.get_item(CHEST), 20.5)
	root.get_node(^"SaveGame").save()
	_main.queue_free()
	await _frames(3)
	await _start()
	_check(_player.equipment.wear[CHEST] == 20.5 and _player.equipment.wear[HEAD] == 0.0, "chiuso e riaperto: l'usura è la stessa (%s)" % [_player.equipment.wear])
	_main.queue_free()
	await _frames(3)
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	old.player.erase("worn_wear")
	FileAccess.open(SAVE, FileAccess.WRITE).store_string(JSON.stringify(old))
	await _start()
	_check(_player.equipment.get_item(CHEST) != null and _player.equipment.wear[CHEST] == 0.0, "un salvataggio di prima: i vestiti sono nuovi")
	_chest = _plot.node_at(Vector3i(1, 1, 2)).get_node("Loot")
	_home()


func _upgrade() -> void:
	_dress("hunter")
	_empty()
	var recipe: Resource = load("res://data/recipes/recipe_wear_helmet_studded.tres")
	_player.equipment.set_item(HEAD, _player.equipment.get_item(HEAD), 12.0)
	for item: ItemData in recipe.ingredients:
		if not item.can_wear():
			_player.inventory.add_item(item, recipe.ingredients[item])
	var crafting: GDScript = load("res://game/systems/crafting/crafting.gd")
	_check(crafting.craft_for(recipe, _player) and _player.equipment.get_item(HEAD) == recipe.result and _player.equipment.condition(HEAD) == 1.0, "migliorato, un cappello logoro torna nuovo")


## Rientrando con un pezzo sotto la metà la scheda propone di riparare; un tocco e basta.
func _homecoming() -> void:
	var card: Node = _hud.get_node("%Homecoming")
	_dress("hunter")
	_empty()
	_chest.inventory.add_item(_rope, 10)
	_player.equipment.set_item(HEAD, _player.equipment.get_item(HEAD), 4.0)
	_check(not _mending.is_urgent(_player), "un pezzo al 67% non è urgente")
	_player.equipment.set_item(HEAD, _player.equipment.get_item(HEAD), 7.0)
	var line: Dictionary = card._next_steps()[0]
	_check(line.text == "Ripara tutto: 2 Fune", "al 42%% sì: «%s»" % line.text)
	line.action.call()
	_check(_player.equipment.condition(HEAD) == 1.0 and _supplies.count(_rope, _player) == 8, "toccata, riparato")
	_check(not card._next_steps().any(func(l: Dictionary) -> bool: return l.text.begins_with("Ripara")), "e la riga non c'è più")
	await _frames(2)


# --- di servizio -------------------------------------------------------------------------------------------------

func _hit() -> void:
	_player.health.health = _player.health.max_health
	_player.health.damage(1.0)


## Un outfit intero e nuovo addosso, con un giro di colpi intero davanti.
func _dress(outfit: String) -> void:
	for slot: String in ["helmet", "coat", "bracers", "trousers", "boots"]:
		var item: ItemData = load("res://data/items/wear/wear_%s_%s.tres" % [slot, outfit])
		_player.restore({item.slot: item}, _player.held, _player.held_wear)
	_player.equipment._hits.clear()


## Zaino, mani e baule vuoti.
func _empty() -> void:
	_player.restore({}, null)
	_player.inventory.clear()
	_chest.inventory.clear()


func _sum(item: ItemData, stat: int) -> float:
	return item.modifiers.reduce(func(total: float, m: Resource) -> float: return total + (m.value if m.stat == stat else 0.0), 0.0)


func _home() -> void:
	_player.global_position = _plot.global_position + Vector3(2.0, 0.2, 4.0)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_plot = _main.map.get_node("BasePlot")
	await _frames(10)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["  ok  " if ok else "  NO  ", what])
