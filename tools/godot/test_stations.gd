extends SceneTree
## Prova headless di stazioni e metallo (docs/gameplay.md → «Stazioni e metallo»): banco e fucina nel recinto (una
## per tipo, due dal focolare 3 e ognuna col suo lavoro, anche senza pavimento), il PG le apre come contenitori e si apre il pannello a caselle; assi al
## banco del falegname, lingotti alla fucina (minerale + legna) che vanno avanti col tempo solo se possono lavorare (anche dopo
## salvataggio e rilettura), Ritira, oggetti di ferro nel Crafting solo con la fucina costruita, smantella solo a
## stazione vuota, salvataggi con la coda di prima, livelli dei picconi su ferro e rame, minerali per mappa.
## Salvataggio in un file temporaneo (user://test_stations/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_stations.gd
## Esce con 0 se tutto passa (riga finale `STATIONS ok`), 1 altrimenti.

const SAVE := "user://test_stations/character.json"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")
const HIDE: ItemData = preload("res://data/items/resources/res_hide_wolf.tres")
const ORE_IRON: ItemData = preload("res://data/items/resources/res_ore_iron_base.tres")
const PLANK: ItemData = preload("res://data/items/resources/res_plank_base.tres")
const INGOT: ItemData = preload("res://data/items/resources/res_ingot_iron_base.tres")
const FROST: ItemData = preload("res://data/items/resources/res_frost_base.tres")
const STEEL: ItemData = preload("res://data/items/resources/res_ingot_steel_base.tres")
const PICK_STONE: ItemData = preload("res://data/items/tools/tool_pickaxe_base.tres")
const PICK_IRON: ItemData = preload("res://data/items/tools/tool_pickaxe_iron.tres")
const WORKBENCH: Resource = preload("res://data/build/build_workbench.tres")
const FORGE: Resource = preload("res://data/build/build_forge.tres")
const INGOT_RECIPE: Resource = preload("res://data/recipes/recipe_res_ingot_iron_base.tres")
const PLANK_RECIPE: Resource = preload("res://data/recipes/recipe_res_plank_base.tres")
const STATION_SCRIPT := "res://game/systems/crafting/crafting_station.gd"

## Niente nomi di classe del gioco: con --script si compilano prima degli autoload (SaveGame).
const SPOT_STATION := 3

var _fails := 0
var _main: Node
var _player: CharacterBody3D


## Una stazione nuova riletta dal salvataggio di quella.
func _copy_of(station: Node) -> Node:
	var copy: Node = load(station.scene_file_path).instantiate()
	copy.collision_layer = 0
	root.add_child(copy)
	copy.load_saved(station.to_save())
	return copy


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	var station_script: GDScript = load(STATION_SCRIPT)
	station_script.clock_offset = 0.0
	await _start()
	root.get_node("Hearth").level = 4   # focolare abbastanza alto per tutte le stazioni (Hearth.allows)
	var plot: Node3D = _main.map.get_node("BasePlot")
	var hud: Node = _main.get_node("Hud")
	var crafting: Control = hud.get_node("%CraftingPanel")
	root.get_node("Progress").level = 18   # tutto il ferro e l'acciaio aperti: i livelli delle ricette si provano in test_gear.gd
	root.get_node("Progress").changed.emit()

	# 1. Piazzamento: una per tipo, anche senza pavimento
	_check(WORKBENCH in plot.pieces and FORGE in plot.pieces, "banco e fucina sono tra i pezzi del recinto")
	var bench_spot := Vector3i(2, 2, SPOT_STATION)
	var forge_spot := Vector3i(4, 2, SPOT_STATION)
	_check(plot.check(WORKBENCH, bench_spot) == "", "banco senza pavimento: si può (%s)" % plot.check(WORKBENCH, bench_spot))
	plot.place(WORKBENCH, bench_spot)
	var hearth: Node = root.get_node("Hearth")
	hearth.level = 2
	_check(plot.check(WORKBENCH, Vector3i(3, 2, SPOT_STATION)) == "Un altro al focolare 3", "il secondo banco al focolare 2: rifiutato")
	hearth.level = 4
	_check(plot.check(FORGE, bench_spot) == "Occupato", "fucina sulla casella del banco: occupato")
	plot.place(FORGE, forge_spot, 2)
	var bench: Node3D = plot.node_at(bench_spot)
	var forge: Node3D = plot.node_at(forge_spot)
	_check(bench != null and forge != null, "banco e fucina piazzati")
	_check(plot.piece_at(plot.cell_transform(Vector2i(4, 2)).origin) == forge_spot, "toccando la casella si sceglie la fucina")

	# 1b. Dal focolare 3 due di ogni stazione (il telaio dal 4, quando si apre; orto e capanno dal 5): ognuna con le sue caselle, anche riletta
	hearth.level = 3
	var second_spot := Vector3i(6, 2, SPOT_STATION)
	_check(plot.check(FORGE, second_spot) == "", "focolare 3: la seconda fucina si può (%s)" % plot.check(FORGE, second_spot))
	plot.place(FORGE, second_spot)
	_check(plot.check(FORGE, Vector3i(8, 2, SPOT_STATION)) == "Ne bastano 2", "la terza no")
	var from := {"workbench": 3, "forge": 3, "tannery": 3, "cauldron": 3, "loom": 4, "garden": 5, "woodcutter": 5}
	for id: String in from:
		var more: Array = load("res://data/build/build_%s.tres" % id).more_at
		_check(more.size() == 2 and more[1] == from[id], "%s: due dal focolare %d" % [id, from[id]])
	var second: Node3D = plot.node_at(second_spot)
	second.put(ORE_IRON, 2)
	second.put(WOOD, 2)
	var saved: Array = plot.to_dict().pieces.filter(func(p: Dictionary) -> bool: return p.piece == "build_forge")
	_check(second != forge and saved.size() == 2 and saved[0].data != saved[1].data, "due fucine: due lavori nel salvataggio")
	_check(not forge.is_working() and second.is_working(), "lavora solo quella riempita")
	plot.remove(second_spot)
	hearth.level = 4

	# 2. Il PG apre il banco: Crafting con le sole ricette del banco
	_place(bench.global_position + Vector3(0.0, 0.0, 1.3))
	await _frames(5)
	_check(_player.container != null and _player.container.get_parent() == bench, "il PG vicino al banco lo ha come contenitore")
	# Gesto alla stazione (Gathering01): si avvicina al bordo e allunga le mani sul piano, poi si apre il pannello
	var opening: Signal = _player.container_opened
	_player._open_container(_player.container)
	await _seconds(0.5)
	var sk: Skeleton3D = _player.model.find_children("*", "Skeleton3D", true, false)[0]
	var hands: Array = [&"LeftHand", &"RightHand"].map(func(b: StringName) -> Vector3:
		return bench.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin)
	var near := Vector2(bench.to_local(_player.global_position).x, bench.to_local(_player.global_position).z).length()
	_check(absf(near - (0.385 + _player.STATION_GAP)) < 0.08, "si avvicina al bordo del banco (%.2f m dal centro)" % near)
	_check(hands.all(func(h: Vector3) -> bool: return h.y > 0.9 and h.y < 1.45 and absf(h.x) < 0.85 and absf(h.z) < 0.6),
			"mani sopra il piano del banco (%s)" % [hands])
	await opening
	await _frames(2)
	var panel: Control = hud.get_node("%StationPanel")
	_check(panel.visible and panel.station == bench and not crafting.visible, "si apre il pannello del banco")
	_check(panel.get_node("%StationTitle").text == "Banco del falegname" and not panel.get_node("%FuelBox").visible,
			"banco: titolo e una casella sola (niente legna)")

	# 3. Banco: legno → assi e pelle → cuoio, a caselle e a tempo
	_player.inventory.clear()
	_player.inventory.add_item(WOOD, 30)
	_player.inventory.add_item(HIDE, 1)
	_player.inventory.add_item(STONE, 5)
	await _frames(1)
	var stone_i := _bag_index(STONE)
	var wood_i := _bag_index(WOOD)
	_check(panel._bag[stone_i].modulate.a < 1.0 and panel._bag[wood_i].modulate.a == 1.0, "zaino: la pietra è sbiadita, il legno no")
	panel._tap(panel.BAG + stone_i)
	panel._tap(panel.BAG + stone_i)
	_check(bench.material.is_empty() and _player.inventory.get_item_count(STONE) == 5, "la pietra non entra nel banco")
	panel._tap(panel.BAG + wood_i)
	root.get_node("Hearth").level = 2   # sotto il gradino 3 la casella tiene 20
	panel._tap(panel.BAG + wood_i)   # doppio tocco: la pila va nella casella, fino a 20
	_check(bench.material.item == WOOD and bench.material.quantity == 20 and _player.inventory.get_item_count(WOOD) == 10,
			"doppio tocco: 20 legno nella casella, 10 restano nello zaino")
	_check(bench.put(WOOD, 5) == 0 and bench.material.quantity == 20, "focolare 2: oltre 20 non entra")
	root.get_node("Hearth").level = 3
	_check(bench.put(WOOD, 30) == 20 and bench.material.quantity == 40, "focolare 3: il banco tiene 40")
	var again: Node = _copy_of(bench)
	_check(again.material.quantity == 40 and again.batches() == 20, "40 legno anche dopo la rilettura: 20 assi")
	again.free()
	_check(forge.cap() == 40 and forge.put(ORE_IRON, 60) == 40, "e la fucina pure: venti lingotti a carico")
	forge.material.clear()
	forge.changed.emit()
	root.get_node("Hearth").level = 4
	bench.material.quantity = 20   # si torna al conto di prima
	bench.changed.emit()
	_check(bench.is_working() and bench.recipe() == PLANK_RECIPE, "il banco lavora: assi")
	_check(panel.get_node("%Status").text == "Assi · ancora 10", "riga: «%s»" % panel.get_node("%Status").text)
	station_script.clock_offset += PLANK_RECIPE.craft_time * 3 + 0.5
	bench.update()
	_check(bench.output.inventory.get_item_count(PLANK) == 3 and bench.material.quantity == 14, "dopo 15 s: 3 assi, 14 legno")
	panel._back(panel.MATERIAL)
	_check(bench.material.is_empty() and not bench.is_working() and _player.inventory.get_item_count(WOOD) == 24,
			"legno ripreso: torna nello zaino e il banco si ferma")
	station_script.clock_offset += 100.0
	bench.update()
	_check(bench.output.inventory.get_item_count(PLANK) == 3, "fermo: il tempo non conta")
	panel._tap(panel.BAG + _bag_index(HIDE))
	panel._tap(panel.BAG + _bag_index(HIDE))
	_check(bench.material.is_empty() and _player.inventory.get_item_count(HIDE) == 1,
			"la pelle non entra nel banco del falegname (va alla conceria)")
	panel._take_output()
	_check(_player.inventory.get_item_count(PLANK) == 3 and bench.is_idle(), "Ritira: 3 assi nello zaino, banco vuoto")

	# 4. Pannello C: niente assi, cuoio e lingotti; il ferro solo con la fucina costruita
	panel.hide()
	hud._open_crafting()
	await _frames(2)
	var ids: Array = crafting._shown.map(func(r: Resource) -> StringName: return r.result.id)
	var here := [&"res_rope_base", &"tool_pickaxe_base", &"tool_axe_base", &"weapon_spear_base", &"con_salve_base",
			&"build_workbench", &"build_forge", &"build_chest_wood", &"build_tannery", &"build_mending_bench", &"build_loom", &"con_bandage_base", &"bag_backpack_base",
			&"tool_pickaxe_iron", &"tool_axe_iron", &"weapon_sword_steel"]
	_check(here.all(func(id: StringName) -> bool: return id in ids), "pannello C con la fucina: pietra, arredi e ferro (%s)" % [ids])
	_check(not [&"res_plank_base", &"res_leather_base", &"res_ingot_iron_base", &"res_cloth_base"].any(
			func(id: StringName) -> bool: return id in ids), "quello che si lavora nelle stazioni nel pannello C non c'è")
	crafting.hide()
	await _frames(1)
	plot.remove(forge_spot)
	hud._open_crafting()
	await _frames(2)
	var iron_recipes: Array = crafting._shown.filter(func(r: Resource) -> bool: return r.result.id in [&"tool_pickaxe_iron", &"weapon_sword_steel"])
	_check(iron_recipes.size() == 2 and iron_recipes.all(func(r: Resource) -> bool: return crafting.why_closed(r) == "Serve la fucina"),
			"senza fucina il ferro si vede ma è chiuso")
	crafting.hide()
	plot.place(FORGE, forge_spot, 2)
	forge = plot.node_at(forge_spot)

	# 5. Fucina: minerale sopra, legna sotto, un lingotto ogni 20 s
	_place(forge.global_position + Vector3(0.0, 0.0, 1.6))
	await _frames(5)
	hud._open_loot(forge.output)
	await _frames(2)
	_check(panel.visible and panel.station == forge and panel.get_node("%FuelBox").visible, "fucina: due caselle (minerale e legna)")
	var bag: Control = hud.get_node("%InventoryPanel")
	await _tab()
	_check(not panel.visible and not bag.visible, "Tab davanti alla fucina: chiude, lo Zaino non si apre")
	await _tab()
	_check(bag.visible, "Tab senza stazione: apre lo Zaino")
	await _tab()
	hud._open_loot(forge.output)
	await _frames(2)
	var fire: Node = forge.get_node("Fire")
	_check(not fire.is_lit() and not fire.get_node("Light").visible, "fucina ferma: fuoco spento")
	_player.inventory.clear()
	_player.inventory.add_item(ORE_IRON, 8)
	_player.inventory.add_item(WOOD, 2)
	await _frames(1)
	panel._put(_bag_index(ORE_IRON))
	_check(forge.material.quantity == 8 and forge.fuel_slot.is_empty() and not forge.is_working(), "solo minerale: ferma")
	_check(panel.get_node("%Status").text == "Sotto manca: Legno", "riga: «%s»" % panel.get_node("%Status").text)
	panel._drop_on_station(Vector2.ZERO, panel.BAG + _bag_index(WOOD))   # trascinata sulla stazione
	_check(forge.fuel_slot.item == WOOD and forge.fuel_slot.quantity == 2 and forge.is_working(), "legna trascinata sotto: lavora")
	await create_timer(1.2).timeout
	_check(fire.is_lit() and fire.heat == 1.0 and fire.get_node("Light").visible and fire.fires.all(func(f: Node3D) -> bool: return f.visible),
			"al lavoro: fuoco acceso (braci, luce, fiamme)")
	_check(fire.get_node("FireSound").playing and fire.get_node("FireSound").bus == &"SFX", "fuoco acceso: loop del fuoco sul bus SFX")
	_check(not fire.get_node("ReadySound").playing, "niente «pronto» prima del lingotto")
	station_script.clock_offset += INGOT_RECIPE.craft_time + 0.5
	forge.update()
	_check(forge.output.inventory.get_item_count(INGOT) == 1 and forge.material.quantity == 6 and forge.fuel_slot.quantity == 1,
			"dopo un lingotto: 6 minerale e 1 legna restano")
	_check(fire.get_node("ReadySound").playing, "lingotto pronto: tintinnio e sfrigolio")
	_check(plot.removal_block(forge_spot) == "Svuota la stazione", "fucina con materiali: non si smantella")
	panel.hide()

	# 6. Salvataggio: caselle e uscita restano, il tempo passato fuori conta
	save_game.save()
	await _restart()
	plot = _main.map.get_node("BasePlot")
	hud = _main.get_node("Hud")
	panel = hud.get_node("%StationPanel")
	forge = plot.node_at(forge_spot)
	_check(forge != null and forge.material.quantity == 6 and forge.fuel_slot.quantity == 1 and forge.is_working()
			and forge.output.inventory.get_item_count(INGOT) == 1, "riletta: 6 minerale, 1 legna, 1 lingotto, lavora")
	_check(int(forge.get_meta(&"turn")) == 2, "verso della fucina riletto")
	station_script.clock_offset += INGOT_RECIPE.craft_time * 5
	forge.update()
	_check(forge.output.inventory.get_item_count(INGOT) == 2 and forge.material.quantity == 4 and forge.fuel_slot.is_empty()
			and not forge.is_working(), "il tempo passato da chiusa conta: finita la legna, 2 lingotti e si ferma")
	fire = forge.get_node("Fire")
	_check(not fire.is_lit(), "ferma: il fuoco si spegne")
	await create_timer(3.3).timeout
	_check(fire.heat == 0.0 and not fire.get_node("Light").visible and not fire.fires.any(func(f: Node3D) -> bool: return f.visible) and not fire.is_processing(),
			"spento del tutto dopo 3 s, niente _process")
	_check(not fire.get_node("FireSound").playing, "spenta: il loop del fuoco si ferma")
	_player.inventory.clear()
	_place(forge.global_position + Vector3(0.0, 0.0, 1.6))
	await _frames(5)
	hud._open_loot(forge.output)
	await _frames(2)
	_check(not panel.get_node("%Take").disabled, "Ritira acceso")
	panel._take_output()
	panel._back(panel.MATERIAL)
	_check(_player.inventory.get_item_count(INGOT) == 2 and _player.inventory.get_item_count(ORE_IRON) == 4 and forge.is_idle(),
			"Ritira e minerale ripreso: fucina vuota")
	_check(plot.removal_block(forge_spot) == "", "fucina vuota: si smantella")
	# Lo stesso lingotto: con la legna fa chiodi, coi cristalli di gelo acciaio
	_player.inventory.clear()
	_player.inventory.add_item(INGOT, 3)
	_player.inventory.add_item(FROST, 6)
	panel._put(_bag_index(INGOT))
	_check(panel.get_node("%Status").text == "Sotto manca: Legno o Cristallo di gelo", "riga: «%s»" % panel.get_node("%Status").text)
	panel._put(_bag_index(FROST))
	_check(forge.recipe().result == STEEL and forge.is_working() and panel.get_node("%FuelLabel").text == FROST.display_name,
			"lingotto e cristalli: la fucina fa acciaio")
	station_script.clock_offset += forge.recipe().craft_time * 2 + 1.0
	forge.update()
	_check(forge.output.inventory.get_item_count(STEEL) == 2 and forge.material.quantity == 1 and forge.fuel_slot.is_empty(),
			"2 lingotti d'acciaio, 1 di ferro resta e i cristalli sono finiti")
	panel._take_output()
	panel._back(panel.MATERIAL)
	_player.inventory.clear()
	panel.hide()
	# Salvataggio di prima (coda già pagata): gli ingredienti tornano nelle caselle
	forge.load_saved({"queue": [INGOT_RECIPE.resource_path, INGOT_RECIPE.resource_path], "started_at": 1.0, "items": []})
	_check(forge.material.item == ORE_IRON and forge.material.quantity == 4 and forge.fuel_slot.quantity == 2,
			"salvataggio vecchio con 2 fusioni in coda: 4 minerale e 2 legna nelle caselle")
	forge.material = forge._slot_load(null)
	forge.fuel_slot = forge._slot_load(null)
	forge.update()

	# 7. Livelli dei picconi: pietra su ferro sì, su rame no; ferro su tutto
	var iron: Node3D = load("res://game/world/rock/rock_iron.tscn").instantiate()
	var copper: Node3D = load("res://game/world/rock/rock_copper.tscn").instantiate()
	_main.map.add_child(iron)
	_main.map.add_child(copper)
	_player.inventory.clear()
	_player.inventory.add_item(PICK_STONE)
	_check(_player.can_gather(iron) and not _player.can_gather(copper), "piccone di pietra: ferro sì, rame no")
	# Avviso «Serve un piccone migliore»: pulsante spento con l'icona del piccone di pietra, al tocco la notifica
	_check(_player.weak_tool_for(copper) == PICK_STONE and _player.weak_tool_for(iron) == null, "rame: piccone troppo debole")
	var weak_got: Array[ItemData] = []
	var on_weak := func(tool: ItemData): weak_got.append(tool)
	_player.tool_too_weak.connect(on_weak)
	_player.target = copper
	_player.container = null            # la fucina è a due passi: lì il pulsante aprirebbe lei
	hud._refresh()
	var gather_button: Button = hud._gather
	_check(gather_button.visible and gather_button.modulate.a < 1.0 and gather_button.icon == PICK_STONE.icon, "pulsante spento col piccone di pietra")
	_player.gathering = true
	_player.gather()
	_player.gather()                    # tenuto premuto: non si ripete
	_player.gathering = false
	var notice := hud.get_node("%ItemToasts").get_child(-1) as ItemToasts.Toast
	_check(weak_got == [PICK_STONE] and notice and notice.item == PICK_STONE and notice.caption == "Troppo duro",
			"tocco su rame: un solo avviso (%s)" % [weak_got])
	_player.tool_too_weak.disconnect(on_weak)
	_player.inventory.clear()
	_check(_player.weak_tool_for(copper) == null, "senza piccone niente avviso")
	_player.inventory.add_item(PICK_STONE)
	_player.inventory.add_item(PICK_IRON)
	_check(_player.weak_tool_for(copper) == null, "con il piccone di ferro niente avviso")
	hud._refresh()
	_check(gather_button.modulate.a == 1.0, "pulsante di nuovo acceso")
	_player.target = null
	_check(_player.can_gather(copper) and _player.tool_for(copper) == PICK_IRON, "piccone di ferro: anche il rame")
	_check(_player.tool_for(iron) == PICK_IRON, "tra due picconi adatti, quello di livello più alto")
	iron.queue_free()
	copper.queue_free()

	# 8. Minerali per mappa: base solo calcare, bosco solo calcare, Pietraia col ferro
	var ores := 0
	for node in _main.map.get_node("Props/Rocks").get_children():
		if node.get("deposit") and node.deposit.id != &"deposit_limestone":
			ores += 1
	_check(ores == 0, "nella base niente ferro né rame (%d)" % ores)
	var pine: Node = load("res://game/world/zones/pine_forest/pine_forest.tscn").instantiate()
	_check(pine.get_node("Props").ore_rocks.is_empty(), "bosco di pini: solo calcare")
	pine.free()
	var field: Node = load("res://game/world/zones/stone_field/stone_field.tscn").instantiate()
	var props: Node = field.get_node("Props")
	_check(props.ore_rocks.size() == 1 and props.ore_rocks[0].resource_path.ends_with("rock_iron.tscn") and props.ore_max > 0,
			"Pietraia: giacimenti di ferro")
	field.free()
	_check(load("res://data/places/place_stone_field.tres").is_open(), "Pietraia aperta sul plastico")

	station_script.clock_offset = 0.0
	print("STATIONS ok" if _fails == 0 else "STATIONS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)


func _restart() -> void:
	_main.queue_free()
	await process_frame
	await _start()


func _bag_index(item: ItemData) -> int:
	for i in _player.inventory.slots.size():
		if _player.inventory.slots[i].item == item:
			return i
	return -1


func _place(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _tab() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.physical_keycode = KEY_TAB
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)


func _seconds(s: float) -> void:
	await create_timer(s).timeout


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
