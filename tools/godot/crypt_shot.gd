extends SceneTree
## Fotografa l'ingresso di una cripta in una terra vera, dalla camera del gioco (docs/dungeon.md → «Cripte»). Non tocca il salvataggio.
##   timeout 90 tools/godot/godot_bg.sh --path . --resolution 1280x720 --script tools/godot/crypt_shot.gd -- --place=pine_forest --out=C:/cartella --seed=7
## In più: --atmosphere=overcast|sunset|night|rain|snowfall|blizzard, --snow=0–1, --turn=180,20 (girato di tanti gradi: una foto per ognuno),
## --stand=x,z (dove sta il PG, in metri dalla cripta nel verso della camera: 0,3 = tre passi davanti), --near=8 (camera più vicina),
## --go (scende davvero: scatti a --at=0.2,0.5,0.9 secondi dal tocco), --up (scende e risale, stessi scatti al ritorno). Le foto si chiamano
## <luogo>_<atmosfera>[_<gradi>][_giu|_su_<secondi>].png. Serve la finestra (non --headless).

const SET := ["helmet", "coat", "bracers", "trousers", "boots"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := {place = "pine_forest", out = "user://", seed = "7", atmosphere = "overcast"}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		a[pair[0]] = pair[1] if pair.size() > 1 else "si"
	var save = root.get_node("SaveGame")
	save.path = "user://crypt_shot/character.json"
	save.enabled = false
	seed(int(a.seed))
	load("res://game/world/crypt/crypt_log.gd").always = true
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var player = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.set_script(load("res://game/player/player_camera.gd"))
	camera.set(&"target", player)
	world.add_child(camera)
	await process_frame
	player.inventory.grow_to(30)
	for path: String in ["weapons/weapon_sword_steel"] + SET.map(func(part: String) -> String: return "wear/wear_%s_hunter" % part):
		var item = load("res://data/items/%s.tres" % path)
		player.inventory.add_item(item, 1)
		if item.kind == 3:
			player.wear_item(item)
		else:
			player.hold_item(item)
	var place = load("res://data/places/place_%s.tres" % a.place)
	var map = place.map_scene.instantiate()
	load("res://game/world/zones/zone_rules.gd").prepare(map, place)
	world.add_child(map)
	load("res://game/world/ambience/snow_skin.gd").apply(map)
	map.lay_snow()
	var seasons := root.get_node("Seasons")
	seasons.show_snow(float(a.snow) if a.has("snow") else seasons.snow_at(place))
	map.get_node("Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % a.atmosphere))
	map.enter(player)
	player.health.invulnerable = true
	camera.make_current()
	if a.has("near"):
		camera.set(&"distance", float(a.near))
	for enemy in get_nodes_in_group(&"enemies") + get_nodes_in_group(&"enemy"):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	var way: Node3D = map.find_child("CryptEntrance*", true, false)
	if way == null:
		print("NIENTE CRIPTA in ", a.place)
		quit(1)
		return
	print("CRIPTA %s: girata di %d°" % [a.place, roundi(rad_to_deg(way.global_rotation.y))])
	var off: PackedStringArray = String(a.get("stand", "0.6,4.6")).split(",")
	_stand(player, map, way.global_position + Vector3(float(off[0]), 0.0, float(off[1])))
	player.visual.global_rotation.y = PI
	camera.call(&"snap")
	for turn: String in String(a.get("turn", "")).split(","):
		var name := "%s_%s" % [a.place, a.atmosphere]
		if turn:
			way.global_rotation.y = deg_to_rad(float(turn))
			name += "_%s" % turn
		for n in int(a.get("wait", "10")):
			await process_frame
		if a.has("go") or a.has("up"):
			await _travel(player, way, a, name)
			continue
		root.get_texture().get_image().save_png("%s/%s.png" % [a.out, name])
		print("FOTO %s: %d draw call, %d primitive" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()


func _stand(player: Node3D, map: Node, at: Vector3) -> void:
	player.global_position = Vector3(at.x, load("res://game/world/terrain/ground.gd").height(map.terrain.data, at) + 0.1, at.z)


## Il viaggio vero, coi suoi tempi: --at sono i secondi dal tocco (con --up, dal passo che fa uscire).
func _travel(player: Node3D, way: Node3D, a: Dictionary, name: String) -> void:
	var step: Node3D = way.get_node(^"Doorstep")
	player.global_position = Vector3(step.global_position.x, player.global_position.y, step.global_position.z)
	var label := "giu"
	if a.has("up"):
		label = "su"
		await way.go_down(player)
		way.come_up()
	else:
		way.go_down(player)
	var begun := Time.get_ticks_msec()
	for when: String in String(a.get("at", "0.3,0.6,1.0")).split(","):
		while Time.get_ticks_msec() - begun < float(when) * 1000.0:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [a.out, name, label, when])
	print("FOTO %s %s" % [name, label])
