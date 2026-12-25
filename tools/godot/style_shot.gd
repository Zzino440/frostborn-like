## Foto di una zona dal gioco vero, per confrontare luce, neve e terreno (docs/world.md → «Atmosfere», «Neve»). Non tocca il salvataggio.
##   timeout 90 tools/godot/godot_bg.sh --path . --resolution 1608x720 --script tools/godot/style_shot.gd -- --place=pine_forest --out=C:/cartella --n=2 --seed=7
## In più: --atmosphere=overcast|sunset|night|rain|storm|snowfall|blizzard, --snow=0–1 (senza: quella della stagione), --quality=0|1|2, --hearth=1–7,
## --at=BrokenColossus (davanti a un luogo della zona), --off=shadow|tcast|sun50|shader|plants (una cosa spenta). Le foto si chiamano <luogo>_<atmosfera>_<n>.png. Serve la finestra (non --headless).
extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := {place = "pine_forest", out = "", wear = "hunter", weapon = "weapon_sword_steel"}
	for arg in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=")
		a[p[0]] = p[1] if p.size() > 1 else "si"
	var save = root.get_node("SaveGame")
	save.path = "user://style_shot/character.json"
	save.enabled = false
	seed(int(a.get("seed", "7")))
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world   # le pietre del canto cercano la scena corrente
	var player = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.set_script(load("res://game/player/player_camera.gd"))
	camera.set(&"target", player)
	world.add_child(camera)
	await process_frame
	player.inventory.grow_to(30)
	for part in ["helmet", "coat", "bracers", "trousers", "boots"]:
		var f := "res://data/items/wear/wear_%s_%s.tres" % [part, a.wear]
		if ResourceLoader.exists(f):
			var item = load(f)
			player.inventory.add_item(item, 1)
			player.wear_item(item)
	var w = load("res://data/items/weapons/%s.tres" % a.weapon)
	player.inventory.add_item(w, 1)
	player.hold_item(w)
	var place = load("res://data/places/place_%s.tres" % a.place)
	var map = place.map_scene.instantiate()
	load("res://game/world/zones/zone_rules.gd").prepare(map, place)
	world.add_child(map)
	load("res://game/world/ambience/snow_skin.gd").apply(map)
	map.lay_snow()
	root.get_node("Seasons").show_snow(float(a.snow) if a.has("snow") else root.get_node("Seasons").snow_at(place))
	if map.terrain:
		map.get_node("Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % a.get("atmosphere", "overcast")))
	if a.has("hearth"):
		root.get_node("Hearth").level = int(a.hearth)
		root.get_node("Hearth").changed.emit()
	map.enter(player)
	player.health.invulnerable = true
	camera.make_current()
	if a.has("quality"): root.get_node("Settings").set_quality(int(a.quality))
	if a.has("off"):
		var amb := get_first_node_in_group(&"ambience")
		var sun: DirectionalLight3D = amb.get_node("Sun")
		match a.off:
			"shadow": sun.shadow_enabled = false
			"tcast": map.terrain.cast_shadows = 0
			"sun50": sun.rotation_degrees.x = -50
			"shader": map.terrain.material.shader_override = map.TERRAIN_SHADER
			"plants": map.get_node("Props").visible = false
	for i in 40: await process_frame
	var spots := []
	for e in get_nodes_in_group(&"enemies") + get_nodes_in_group(&"enemy"):
		e.set_physics_process(false)
		spots.append(e.global_position + Vector3(1.5, 0, 2.5))
	var hearth := get_first_node_in_group(&"hearth")
	if hearth: spots = [hearth.global_position + Vector3(1.5, 0, 2.5)]
	if a.has("at"):
		var mark = map.find_child(a.at, true, false)
		print("LUOGO ", mark)
		var near: Vector3 = (camera.global_position - player.global_position) * Vector3(1, 0, 1)   # dal lato della camera: il luogo si vede intero
		spots = [mark.global_position + near.normalized() * (mark.get_meta(&"radius", 3.0) * 0.9)] if mark else []
	if spots.is_empty(): spots = [Vector3(0, 0, 0)]
	print("SPOTS ", spots.size())
	for k in mini(int(a.get("n", "2")), spots.size()):
		var s: Vector3 = spots[k * maxi(1, spots.size() / 3) % spots.size()]
		player.global_position = Vector3(s.x, load("res://game/world/terrain/ground.gd").height(map.terrain.data, s) + 0.1, s.z) if ResourceLoader.exists("res://game/world/terrain/ground.gd") else s + Vector3.UP * 0.3
		camera.call(&"snap")
		for i in 40: await process_frame
		root.get_texture().get_image().save_png("%s/%s_%s_%d.png" % [a.out, a.place, a.get("atmosphere", "overcast") + a.get("off", ""), k])
		print("FOTO ", a.place, k)
	quit()
