extends SceneTree
## Fotografa i pezzi del kit dei tumuli con la pietra, le torce e la camera del gioco, senza importare il modello (docs/dungeon.md →
## «Il kit»). Uso: godot --path . --resolution 1280x720 --script tools/godot/barrow_kit_shot.gd -- --layout=<file.json> --out=<file.png>
## [--glb=<file.glb>] [--place=hunter] [--at=x,z] [--distance=12.5] [--player=z] (dov'è il PG: ciò che gli sta davanti si abbassa). Il json è un elenco di [pezzo, x, z, gradi, scala, y] e di
## ["*torch", x, z, forza, 0, y].


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var asked := {layout = "", out = "user://kit.png", glb = "assets/environment/barrow/barrow_kit_model_v02.glb", place = "hunter", at = "0,0", distance = "12.5", player = ""}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		asked[pair[0]] = pair[1]
	var world := Node3D.new()
	root.add_child(world)
	var ambience = load("res://game/world/ambience/ambience.tscn").instantiate()
	ambience.preset = 5
	world.add_child(ambience)
	var kit = load("res://game/world/barrow/barrow_kit.gd")
	kit.dress(load("res://data/barrows/barrow_%s.tres" % asked.place))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(asked.glb if asked.glb.begins_with("/") else ProjectSettings.globalize_path("res://" + asked.glb), state)
	var meshes := {}
	for node: MeshInstance3D in doc.generate_scene(state).find_children("*", "MeshInstance3D", true, false):
		meshes[String(node.name)] = node.mesh
	var torches := PackedVector4Array()
	var tris := 0
	for item: Array in JSON.parse_string(FileAccess.get_file_as_string(asked.layout)):
		var where := Vector3(item[1], item[5] if item.size() > 5 else 0.0, item[2])
		if item[0] == "*torch":
			torches.append(Vector4(where.x, where.y, where.z, item[3]))
			continue
		if not meshes.has(item[0]):
			print("MANCA ", item[0])
			continue
		var node := MeshInstance3D.new()
		node.mesh = meshes[item[0]]
		var skin: Material = kit.STONE
		if node.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV:
			skin = kit.PROP
		elif item[0] in kit.IRON_PIECES:
			skin = kit.IRON
		elif item[0] in kit.CLAY_PIECES:
			skin = kit.CLAY
		node.material_override = skin
		node.position = where
		node.rotation_degrees.y = item[3]
		node.scale = Vector3.ONE * (item[4] if item.size() > 4 else 1.0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(node)
		tris += node.mesh.get_faces().size() / 3
	var at: PackedStringArray = asked.at.split(",")
	var focus := Vector3(float(at[0]), 1.0, float(at[1]))
	RenderingServer.global_shader_parameter_set(&"player_pos", Vector3(focus.x, 0.0, float(asked.player) if asked.player else focus.z))
	kit.light_stone(torches)
	var camera := Camera3D.new()
	camera.fov = 40.0
	world.add_child(camera)
	camera.look_at_from_position(focus + Vector3(0.0, sin(deg_to_rad(50.0)), cos(deg_to_rad(50.0))) * float(asked.distance), focus)
	camera.make_current()
	for n in 6:
		await process_frame
	root.get_texture().get_image().save_png(asked.out)
	print("FOTO %s: %d tris nei pezzi" % [asked.out, tris])
	quit()
