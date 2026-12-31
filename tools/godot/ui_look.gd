extends SceneTree
## Foto e costo di HUD e pannelli, dal gioco vero (docs/ui.md → «Guardare la UI»). Con una finestra, in secondo piano:
##   tools/godot/godot_bg.sh --path . --resolution 1608x720 --script tools/godot/ui_look.gd -- --out=C:/cartella/ [opzioni]
## --what=cost,hud,panels   cost = chiamate di disegno e ms della HUD, pezzo per pezzo; hud = una foto; panels = una foto per pannello
## --panels=HeroPanel,...   quali pannelli (nomi dei nodi in Hud/Root); senza, i sette che si aprono dalla HUD
## --place=pine_forest      in quale terra (senza: la base)      --snow=0.8  --atmosphere=night
## --scene=combat|chest|map combat = un nemico accanto e due raccolte; chest = accanto a un baule; map = minimappa grande
## --fx                     cinque effetti attivi, uno di ogni tipo (buono, che torna, cattivo)
## --wear=raven --weapon=weapon_sword_raven   cosa ha addosso e in mano     --items = zaino da 30 caselle, pieno (senza: quello della partita)
## --big                    2412×1080, come il telefono           --name=foto   nome del file della HUD
## Non tocca la partita: con --script SaveGame lavora su una copia.

const PANELS := ["InventoryPanel", "CraftingPanel", "SettingsPanel", "HeroPanel", "SagaPanel", "CheatPanel", "BuildPanel"]
const ITEMS := {"res_wood_base": 38, "res_stone_base": 24, "res_resin_base": 6, "res_fiber_base": 17, "res_leather_base": 5, "res_ore_iron_base": 12,
		"res_ingot_iron_base": 3, "res_rope_base": 4, "res_bone_base": 9, "res_berry_base": 14}

var a := {out = "", what = "cost,hud", panels = "", place = "", scene = "", snow = "", atmosphere = "", wear = "", weapon = "", name = "hud"}
var main: Node
var hud: CanvasLayer
var player: Node3D


func _initialize() -> void:
	_run.call_deferred()


func wait(seconds: float) -> void:
	await create_timer(seconds, true).timeout


func shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a.out + file + ".png")


func calls() -> int:
	return RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,
			RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)


func settled() -> int:
	var all := []
	for i in 12:
		await process_frame
		all.append(calls())
	all.sort()
	return all[6]


func gpu() -> float:
	var all := []
	for i in 160:
		await process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	all.sort()
	return all[80]


func scripted(node: Node, file: String) -> bool:
	var script: Script = node.get_script()
	while script:
		if script.resource_path.ends_with(file):
			return true
		script = script.get_base_script()
	return false


func loaded() -> void:
	await wait(1.0)
	while main.get_node("LoadingScreen").visible:
		await wait(0.3)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		a[pair[0]] = pair[1] if pair.size() > 1 else "si"
	if a.has("big"):
		root.borderless = true
		root.size = Vector2i(2412, 1080)
	change_scene_to_file("res://game/main/main.tscn")
	await wait(1.0)
	main = current_scene
	hud = main.get_node("Hud")
	player = main.get_node("Player")
	while main.get_node("LoadingScreen").visible or main._world_map:
		if main._world_map and not main.get_node("LoadingScreen").visible:
			main.go_home()
		await wait(0.3)
	if a.place:
		if main._world_map == null:
			main._show_world_map(false)
			await wait(0.5)
		main._on_place_entered(load("res://data/places/place_%s.tres" % a.place))
		await loaded()
	if a.snow:
		root.get_node("Seasons").show_snow(float(a.snow))
	if a.atmosphere:
		main.map.get_node("Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % a.atmosphere))
	player.health.invulnerable = true
	dress()
	await stage()
	for node in root.find_children("*", "CanvasLayer", true, false):
		if scripted(node, "debug_overlay.gd"):
			node.hide()
	player.shield(0.0)
	if a.has("fx"):
		effects()
	await wait(1.0 if a.scene else 4.0)
	if "cost" in a.what:
		await cost()
	if "hud" in a.what:
		if a.scene == "combat":
			var toasts: ItemToasts = hud.get_node("%ItemToasts")
			toasts.collect(load("res://data/items/resources/res_wood_base.tres"), 3)
			toasts.collect(load("res://data/items/resources/res_resin_base.tres"), 1)
			await wait(0.5)
		await shot(a.name)
	if "panels" in a.what:
		for panel: String in a.panels.split(",") if a.panels else PANELS:
			hud._toggle(hud.get_node("Root/" + panel), true)
			await wait(1.3)
			await shot("panel_" + panel)
			print("PANEL %s draw call %d" % [panel, await settled()])
			hud.close_panels()
			await wait(0.5)
	quit()


## Quello che ha addosso, in mano e nello zaino.
func dress() -> void:
	if a.wear:
		for part in ["helmet", "coat", "bracers", "trousers", "boots"]:
			var file := "res://data/items/wear/wear_%s_%s.tres" % [part, a.wear]
			if ResourceLoader.exists(file):
				player.inventory.add_item(load(file), 1)
				player.wear_item(load(file))
	if a.weapon:
		player.inventory.add_item(load("res://data/items/weapons/%s.tres" % a.weapon), 1)
		player.hold_item(load("res://data/items/weapons/%s.tres" % a.weapon))
	if a.has("items"):
		player.inventory.grow_to(30)
		for id: String in ITEMS:
			player.inventory.add_item(load("res://data/items/resources/%s.tres" % id), ITEMS[id])


## Mette il PG nella situazione chiesta, coi nemici fermi.
func stage() -> void:
	var foes := get_nodes_in_group(&"targets").map(func(foe: Node) -> Node3D: return foe as Node3D if foe is Node3D else foe.get_parent())
	if a.place:
		for foe: Node3D in foes:
			foe.set_physics_process(false)
			foe.set_process(false)
	var camera := root.get_viewport().get_camera_3d()
	var near := ((camera.global_position - player.global_position) * Vector3(1, 0, 1)).normalized()
	var right := near.cross(Vector3.UP).normalized() * -1.0
	if a.scene == "combat":
		var foe: Node3D = foes[0]
		player.global_position = foe.global_position + right * 2.3 - near * 0.3 + Vector3.UP * 0.1
		var health: Node = foe.get_node(^"Health")
		health.health = health.max_health * 0.62
		health.health_changed.emit(health.health, health.max_health)
		player.set_enemy_target(health, true)
	elif a.scene == "chest":
		for chest: Node3D in main.map.find_children("*", "Node3D", true, false).filter(scripted.bind("ruin_chest.gd")):
			for side: Vector3 in [near * 0.5 - right * 1.1, near * 0.5 + right * 1.1, near * 1.1, -right * 1.2, right * 1.2]:
				if not player.container:
					player.global_position = chest.global_position + side + Vector3.UP * 0.1
					await wait(0.35)
	elif a.scene == "map":
		hud.get_node("%Minimap").enlarge(true)
	main.get_node("Camera").snap()


func effects() -> void:
	var stew: ItemData = load("res://data/items/consumables/con_stew_hunter.tres")
	var gives := func(stat: StatModifier.Stat, value: float) -> Array[StatModifier]: return [StatModifier.make(stat, value)] as Array[StatModifier]
	var none: Array[StatModifier] = []
	player.stats.add_buff(&"food", stew.display_name, stew.icon, stew.buffs, 412.0)
	player.stats.add_buff(&"tyr_fury", "Furia", load("res://assets/ui/icons/ui_fury.tres"), gives.call(StatModifier.Stat.WEAPON_DAMAGE, 0.12), 10.0, "+12%")
	player.stats.add_buff(&"iron_wall", "Muro di ferro", load("res://assets/ui/icons/ui_shield.tres"), none, 12.0, "", "Torna fra poco: il prossimo colpo lo ferma", PlayerStats.Kind.WAIT)
	player.stats.add_buff(&"chilled", "Rallentato", load("res://assets/ui/icons/ui_slow.tres"), gives.call(StatModifier.Stat.MOVE_SPEED, -0.35), 4.0, "", "", PlayerStats.Kind.BAD)


func cost() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	root.disable_3d = true
	await wait(0.5)
	var on := await gpu()
	var full := await settled()
	hud.hide()
	await wait(0.3)
	var off := await gpu()
	var none := await settled()
	hud.show()
	root.disable_3d = false
	await wait(0.3)
	print("COSTO HUD: GPU %.3f ms, draw call %d (senza HUD %d)" % [on - off, full, none])
	full = await settled()
	for piece: Node in hud.get_node("Root").get_children() + hud.get_node("Root/Play").get_children() + [hud.get_node("Joystick")]:
		if piece is CanvasItem and piece.is_visible_in_tree():
			var was: float = piece.modulate.a
			piece.modulate.a = 0.0
			await process_frame
			await process_frame
			var now := calls()
			piece.modulate.a = was
			if full > now:
				print("  %s %d" % [piece.name, full - now])
