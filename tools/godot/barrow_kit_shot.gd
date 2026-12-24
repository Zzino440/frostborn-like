extends SceneTree
## Fotografa i pezzi del kit dei tumuli con la pietra, la luce cotta e la camera del gioco, senza importare il modello (docs/dungeon.md →
## «Il kit»). Uso: godot --path . --resolution 1280x720 --script tools/godot/barrow_kit_shot.gd -- --layout=<file.json> --out=<file.png>
## [--glb=<file.glb>] [--place=hunter] [--at=x,z] [--distance=12.5] [--player=z] (dov'è il PG: ciò che gli sta davanti si abbassa).
## Il json è un elenco di [pezzo, x, z, gradi, scala, y] e di ["*torch", x, z, forza, 0, y].

const HALF := 8                        ## mezza larghezza della stanza vuota in cui si cuoce la luce (caselle)
const IRON := ["floor_bars", "grate", "torch_iron", "chain", "axe_shaft", "axe_blade", "bridge_grate", "forge_straps", "pillar_hoops"]
const CLAY := ["urn_0", "urn_1", "urn_2", "shard"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var asked := {layout = "", out = "user://kit.png", glb = "assets/environment/barrow/barrow_kit_model_v04.glb", place = "hunter", at = "0,0", distance = "12.5", player = ""}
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
	doc.append_from_file(asked.glb if asked.glb.is_absolute_path() else ProjectSettings.globalize_path("res://" + asked.glb), state)
	var meshes := {}
	var model := doc.generate_scene(state)
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		meshes[String(node.name)] = node.mesh
	model.free()
	var room = _empty_room(world)
	var tris := 0
	for item: Array in JSON.parse_string(FileAccess.get_file_as_string(asked.layout)):
		var where := Vector3(item[1], item[5] if item.size() > 5 else 0.0, item[2])
		if item[0] == "*torch":
			room.add_torch(room.to_local(where), item[3], Vector2(0.42, 0.72))
			continue
		if not meshes.has(item[0]) and not kit.has_piece(item[0]):
			print("MANCA ", item[0])
			continue
		var node := MeshInstance3D.new()
		node.mesh = meshes[item[0]] if meshes.has(item[0]) else kit.mesh(item[0])      # quello che il modello non ha viene dal kit in uso
		var skin: Material = kit.STONE
		if node.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV:
			skin = kit.PROP
		elif item[0] in IRON:
			skin = kit.IRON
		elif item[0] in CLAY:
			skin = kit.CLAY
		node.material_override = skin
		node.position = where
		node.rotation_degrees.y = item[3]
		node.scale = Vector3.ONE * (item[4] if item.size() > 4 else 1.0)
		node.layers = 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(node)
		tris += node.mesh.get_faces().size() / 3
	var light = load("res://game/world/barrow/barrow_light.gd").new()
	world.add_child(light)
	var rooms: Array[BarrowRoom] = [room]
	light.bake(rooms)
	var at: PackedStringArray = asked.at.split(",")
	var focus := Vector3(float(at[0]), 1.0, float(at[1]))
	RenderingServer.global_shader_parameter_set(&"player_pos", Vector3(focus.x, 0.0, float(asked.player) if asked.player else focus.z))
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


## Solo pavimento, senza pezzi: dà a BarrowLight dove cuocere le torce.
func _empty_room(world: Node3D) -> Node3D:
	var room = load("res://game/world/barrow/barrow_room.gd").new()
	for x in range(-HALF, HALF + 1):
		for z in range(-2 * HALF, 1):
			room.cells[Vector2i(x, z)] = "."
	room.exit_cell = Vector2i(0, -2 * HALF)
	world.add_child(room)
	room.add_child(room.air)
	room.add_child(room.body)
	room.position.z = HALF * room.CELL
	return room
