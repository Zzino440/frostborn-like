extends SceneTree
## Prova headless di stazioni e metallo (docs/gameplay.md → «Stazioni e metallo»): banco e fucina nel recinto (una
## per tipo, anche senza pavimento), il PG le apre come contenitori e il Crafting mostra solo le loro ricette, assi e
## cuoio al banco, fusioni in coda alla fucina che vanno avanti col tempo (anche dopo salvataggio e rilettura), Ritira,
## smantella solo a stazione ferma, livelli dei picconi su ferro e rame, minerali per mappa.
## Salvataggio in un file temporaneo (user://test_stations/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_stations.gd
## Esce con 0 se tutto passa (riga finale `STATIONS ok`), 1 altrimenti.

const SAVE := "user://test_stations/character.json"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")
const HIDE: ItemData = preload("res://data/items/resources/res_hide_wolf.tres")
const ORE_IRON: ItemData = preload("res://data/items/resources/res_ore_iron_base.tres")
const PLANK: ItemData = preload("res://data/items/resources/res_plank_base.tres")
const LEATHER: ItemData = preload("res://data/items/resources/res_leather_base.tres")
const INGOT: ItemData = preload("res://data/items/resources/res_ingot_iron_base.tres")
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
	var plot: Node3D = _main.map.get_node("BasePlot")
	var hud: Node = _main.get_node("Hud")
	var crafting: Control = hud.get_node("%CraftingPanel")

	# 1. Piazzamento: una per tipo, anche senza pavimento
	_check(WORKBENCH in plot.pieces and FORGE in plot.pieces, "banco e fucina sono tra i pezzi del recinto")
	var bench_spot := Vector3i(2, 2, SPOT_STATION)
	var forge_spot := Vector3i(4, 2, SPOT_STATION)
	_check(plot.check(WORKBENCH, bench_spot) == "", "banco senza pavimento: si può (%s)" % plot.check(WORKBENCH, bench_spot))
	plot.place(WORKBENCH, bench_spot)
	_check(plot.check(WORKBENCH, Vector3i(3, 2, SPOT_STATION)) == "Ne hai già uno", "il secondo banco: rifiutato")
	_check(plot.check(FORGE, bench_spot) == "Occupato", "fucina sulla casella del banco: occupato")
	plot.place(FORGE, forge_spot, 2)
	var bench: Node3D = plot.node_at(bench_spot)
	var forge: Node3D = plot.node_at(forge_spot)
	_check(bench != null and forge != null, "banco e fucina piazzati")
	_check(plot.piece_at(plot.cell_transform(Vector2i(4, 2)).origin) == forge_spot, "toccando la casella si sceglie la fucina")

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
	_check(crafting.visible and crafting.station == bench, "si apre il Crafting del banco")
	_check(crafting.get_node("%WorkSound").stream == bench.work_sound and bench.work_sound != null, "al banco: sega e pialla durante la barra")
	var ids: Array = crafting._shown.map(func(r: Resource) -> StringName: return r.result.id)
	_check(ids == [&"res_plank_base", &"res_leather_base"], "ricette del banco: assi e cuoio (%s)" % [ids])
	_check(crafting._title.text == "Banco da lavoro", "titolo del banco")

	# 3. Assi e cuoio al banco (barra «Creazione…»)
	_player.inventory.clear()
	_player.inventory.add_item(WOOD, 4)
	_player.inventory.add_item(HIDE, 1)
	crafting._select(0)
	crafting._on_craft()
	await _seconds(PLANK_RECIPE.craft_time + 0.3)
	_check(_player.inventory.get_item_count(PLANK) == 1 and _player.inventory.get_item_count(WOOD) == 2, "2 legno → 1 asse")
	crafting._select(1)
	crafting._on_craft()
	await _seconds(3.3)
	_check(_player.inventory.get_item_count(LEATHER) == 1 and _player.inventory.get_item_count(HIDE) == 0, "pelle → cuoio")

	# 4. Pannello C: solo le ricette senza stazione
	hud._open_crafting(null)
	await _frames(2)
	ids = crafting._shown.map(func(r: Resource) -> StringName: return r.result.id)
	_check(ids == [&"tool_pickaxe_base", &"tool_axe_base", &"weapon_spear_base", &"build_workbench", &"build_forge",
			&"build_chest_wood"], "pannello C: pietra e arredi (%s)" % [ids])

	# 5. Fucina: fusioni in coda, vanno avanti col tempo
	hud._open_crafting(forge)
	await _frames(2)
	ids = crafting._shown.map(func(r: Resource) -> StringName: return r.result.id)
	_check(ids.has(&"res_ingot_iron_base") and ids.has(&"tool_pickaxe_iron") and ids.has(&"weapon_sword_steel"), "ricette della fucina (%s)" % [ids])
	_check(crafting._queue_box.visible, "la fucina mostra la coda")
	_check(crafting.get_node("%WorkSound").stream == crafting._whittle, "la fucina (senza suono di lavoro) torna al coltello")
	var fire: Node = forge.get_node("Fire")
	_check(not fire.is_lit() and not fire.get_node("Light").visible, "fucina ferma: fuoco spento")
	_player.inventory.clear()
	_player.inventory.add_item(ORE_IRON, 6)
	_player.inventory.add_item(WOOD, 3)
	crafting._select(ids.find(&"res_ingot_iron_base"))
	_check(crafting._craft.text == "Metti in coda", "pulsante «Metti in coda» (%s)" % crafting._craft.text)
	for i in 3:
		crafting._on_craft()
	_check(forge.queue.size() == 3 and _player.inventory.get_item_count(ORE_IRON) == 0, "3 fusioni in coda, minerale pagato subito")
	_check(crafting._craft.text == "Mancano materiali", "senza minerale: «Mancano materiali»")
	await create_timer(1.2).timeout
	_check(fire.is_lit() and fire.heat == 1.0 and fire.get_node("Light").visible and fire.get_node("Smoke").emitting,
			"coda piena: fuoco acceso (braci, luce, fumo)")
	_check(fire.get_node("FireSound").playing and fire.get_node("FireSound").bus == &"SFX", "fuoco acceso: loop del fuoco sul bus SFX")
	_check(not fire.get_node("ReadySound").playing, "niente «pronto» prima del lingotto")
	station_script.clock_offset += INGOT_RECIPE.craft_time * 2 + 1.0
	forge.update()
	_check(forge.output.inventory.get_item_count(INGOT) == 2 and forge.queue.size() == 1, "dopo 41 s: 2 lingotti pronti, 1 in coda")
	_check(fire.get_node("ReadySound").playing, "lingotto pronto: tintinnio e sfrigolio")
	_check(plot.removal_block(forge_spot) == "Svuota la stazione", "fucina al lavoro: non si smantella")
	crafting.hide()

	# 6. Salvataggio: coda e uscita restano, il tempo passato fuori conta
	save_game.save()
	await _restart()
	plot = _main.map.get_node("BasePlot")
	hud = _main.get_node("Hud")
	crafting = hud.get_node("%CraftingPanel")
	forge = plot.node_at(forge_spot)
	_check(forge != null and forge.queue.size() == 1 and forge.output.inventory.get_item_count(INGOT) == 2,
			"riletta: 1 in coda, 2 pronti")
	_check(int(forge.get_meta(&"turn")) == 2, "verso della fucina riletto")
	station_script.clock_offset += INGOT_RECIPE.craft_time
	forge.update()
	_check(forge.output.inventory.get_item_count(INGOT) == 3 and forge.queue.is_empty(), "il tempo passato da chiusa conta: 3 lingotti")
	fire = forge.get_node("Fire")
	_check(not fire.is_lit() and not fire.get_node("Smoke").emitting, "coda finita: il fuoco si spegne")
	await create_timer(3.3).timeout
	_check(fire.heat == 0.0 and not fire.get_node("Light").visible and not fire.is_processing(), "spento del tutto dopo 3 s, niente _process")
	_check(not fire.get_node("FireSound").playing, "spenta: il loop del fuoco si ferma")
	_player.inventory.clear()
	hud._open_crafting(forge)
	await _frames(2)
	_check(not crafting._take.disabled, "Ritira acceso")
	crafting._on_take()
	_check(_player.inventory.get_item_count(INGOT) == 3 and forge.is_idle(), "Ritira: 3 lingotti nello zaino")
	_check(plot.removal_block(forge_spot) == "", "fucina ferma e vuota: si smantella")
	crafting.hide()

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
	_check(props.ore_rocks.size() == 1 and props.ore_rocks[0].resource_path.ends_with("rock_iron.tscn") and props.ore_chance > 0.0,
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


func _place(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _seconds(s: float) -> void:
	await create_timer(s).timeout


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
