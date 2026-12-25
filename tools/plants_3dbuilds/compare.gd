extends SceneTree
func _initialize() -> void: _run.call_deferred()
## Foto di confronto in gioco, vecchio a sinistra e candidato a destra, ognuno con accanto il cespuglio di bacche del gioco:
##   timeout 150 tools/godot/godot_bg.sh --path . --resolution 1608x720 --script tools/plants_3dbuilds/compare.gd -- --out=<foto> --new=<cand.glb> \
##     [--old=res://game/world/plants/plant_bush.tscn] [--tint=0.6,0.64,0.56] [--atmosphere=snowfall --snow=1] [--wind=1]
## Con --lineup=1 una foto sola delle proporzioni: candidato, bacche, fibre, fungo, pino, giacimento e PG, con le misure (MISURA) stampate.
## Il candidato prende gli shader del gioco e la tinta che import_vegetation.gd (TINTS) darà al suo nome.
func mats(n: Node, tint: Color) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh; var box := mesh.get_aabb()
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s) as StandardMaterial3D
			var im := src.albedo_texture.get_image(); if im.is_compressed(): im.decompress()
			im.generate_mipmaps()
			var m := ShaderMaterial.new(); m.shader = load("res://game/world/ambience/wind_sway%s.gdshader" % ("_cutout" if src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else ""))
			for k in {albedo_tex = ImageTexture.create_from_image(im), albedo = tint, roughness_value = src.roughness, base_y = box.position.y, height = maxf(box.size.y, .1), flutter = .015, bend = .25, push = .25}.keys():
				m.set_shader_parameter(k, {albedo_tex = ImageTexture.create_from_image(im), albedo = tint, roughness_value = src.roughness, base_y = box.position.y, height = maxf(box.size.y, .1), flutter = .015, bend = .25, push = .25}[k])
			mi.set_surface_override_material(s, m)
func _run() -> void:
	var a := {place = "pine_forest", atmosphere = "overcast", out = "", new = "", old = "res://game/world/plants/plant_bush.tscn", tint = "0.6,0.64,0.56"}
	for arg in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("="); a[p[0]] = p[1]
	var save = root.get_node("SaveGame"); save.path = "user://style_shot/character.json"; save.enabled = false
	seed(7)
	var world := Node3D.new(); root.add_child(world); current_scene = world
	var player = load("res://game/player/player.tscn").instantiate(); world.add_child(player)
	var camera := Camera3D.new(); camera.fov = 40.0; camera.set_script(load("res://game/player/player_camera.gd")); camera.set(&"target", player); world.add_child(camera)
	await process_frame
	player.inventory.grow_to(30)
	for part in ["helmet", "coat", "bracers", "trousers", "boots"]:
		var f := "res://data/items/wear/wear_%s_hunter.tres" % part
		if ResourceLoader.exists(f): var it = load(f); player.inventory.add_item(it, 1); player.wear_item(it)
	var place = load("res://data/places/place_%s.tres" % a.place); var map = place.map_scene.instantiate()
	load("res://game/world/zones/zone_rules.gd").prepare(map, place); world.add_child(map)
	load("res://game/world/ambience/snow_skin.gd").apply(map); map.lay_snow()
	root.get_node("Seasons").show_snow(float(a.get("snow", "0")))
	map.get_node("Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % a.atmosphere))
	map.enter(player); player.health.invulnerable = true; camera.make_current()
	for i in 40: await process_frame
	for e in get_nodes_in_group(&"enemies") + get_nodes_in_group(&"enemy"): e.queue_free()
	var G = load("res://game/world/terrain/ground.gd"); var s := Vector3(float(a.get("x", "4")), 0, float(a.get("z", "4")))
	for n in map.get_node("Props").get_children():
		if n is Node3D and (n.global_position - s).length() < 7.0: n.visible = false
	player.global_position = Vector3(s.x, G.height(map.terrain.data, s) + .1, s.z); camera.call(&"snap")
	for i in 10: await process_frame
	var right: Vector3 = camera.global_basis.x; var fwd := Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	var put := func(path: String, off: Vector2, sc: Vector3, tint: Color):
		var n: Node3D
		if path.begins_with("res://"): n = load(path).instantiate()
		else:
			var d := GLTFDocument.new(); var st := GLTFState.new(); d.append_from_file(path, st); n = d.generate_scene(st); mats(n, tint); n.scale = sc
		world.add_child(n); var p: Vector3 = s + right * off.x + fwd * off.y; p.y = G.height(map.terrain.data, p); n.global_position = p; return n
	var tint := Color(float(a.tint.get_slice(",", 0)), float(a.tint.get_slice(",", 1)), float(a.tint.get_slice(",", 2)))
	if a.has("lineup"):
		var all := {"res://game/world/tree_pine/tree_pine.tscn": Vector2(-5.2, 2.2), "res://game/world/rock/rock_iron.tscn": Vector2(4.9, 1.6), "res://game/world/pickup/pickup_berry_bush.tscn": Vector2(-1.6, .2), "res://game/world/pickup/pickup_fiber.tscn": Vector2(-2.9, .2), "res://game/world/pickup/pickup_mushroom.tscn": Vector2(.8, -.3), a.new: Vector2(1.9, .2)}
		for k: String in all:
			var n: Node3D = put.call(k, all[k], Vector3.ONE, tint); var b := AABB()
			for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				if mi.is_visible_in_tree():
					var box: AABB = n.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb(); b = b.merge(box) if b.has_volume() else box
			print("MISURA ", k.get_file(), " ", b.size.snapped(Vector3.ONE * .01), " cima ", snappedf(b.end.y, .01))
		for i in 60: await process_frame
		root.get_texture().get_image().save_png(a.out + ".png"); print("FOTO"); quit(); return
	put.call(a.old, Vector2(-2.1, .3), Vector3.ONE, tint); put.call(a.new, Vector2(2.1, .3), Vector3.ONE, tint)
	for side in [-1, 1]: put.call("res://game/world/pickup/pickup_berry_bush.tscn", Vector2(3.6 * side, .7), Vector3.ONE, tint)
	for i in 60: await process_frame
	root.get_texture().get_image().save_png(a.out + ".png")
	var c2 := Camera3D.new(); c2.fov = 30; world.add_child(c2)
	for side in [-1, 1]:
		var t: Vector3 = s + right * 2.5 * side + fwd * .4; t.y = G.height(map.terrain.data, t) + .3
		c2.look_at_from_position(t - fwd * 3.3 + Vector3.UP * 2.4, t); c2.make_current()
		for i in 12: await process_frame
		root.get_texture().get_image().save_png("%s_%s.png" % [a.out, "old" if side < 0 else "new"])
	if a.has("wind"):
		var w = map.find_child("Wind", true, false); print("VENTO ", w); w.set_process(false); w.set_physics_process(false)
		camera.make_current(); Engine.max_fps = 24
		for i in 72:
			var g := smoothstep(0.0, 1.0, sin(PI * i / 71.0)); RenderingServer.global_shader_parameter_set(&"wind_gust", g); RenderingServer.global_shader_parameter_set(&"wind_strength", .25)
			await process_frame; await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s_w%03d.jpg" % [a.out, i], .92)
	print("FOTO"); quit()
