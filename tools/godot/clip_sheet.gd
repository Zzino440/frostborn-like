extends SceneTree
## Le clip di un modello, in posa, su un foglio: una riga per clip, un istante per colonna. Per rivedere le animazioni scritte da
## script (tools/sculpt) senza aprire il gioco. Uso (finestra in secondo piano: tools/godot/godot_bg.sh al posto di godot):
##   godot --path . --script tools/godot/clip_sheet.gd -- --model=res://…glb --clips=idle,walk --out=foglio.png [--cols=8] [--from=dx,dy,dz] [--hide=Ice,Roots] [--size=300]

var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var pair := a.trim_prefix("--").split("=")
		_args[pair[0]] = pair[1] if pair.size() > 1 else ""
	_run.call_deferred()


func _run() -> void:
	var side := int(_args.get("size", "300"))
	var cols := int(_args.get("cols", "8"))
	var clips: PackedStringArray = _args.clips.split(",")
	var view := SubViewport.new()
	view.size = Vector2i(side, side)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	_light(view)
	var model: Node3D = load(_args.model).instantiate()
	view.add_child(model)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		for part in _args.get("hide", "").split(",", false):
			if String(mesh.name).begins_with(part):
				mesh.visible = false
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = float(_args.get("wide", "3.4"))
	view.add_child(camera)
	var from := Vector3(-3.0, 3.4, 5.0)
	if _args.has("from"):
		var f: PackedStringArray = _args.from.split(",")
		from = Vector3(float(f[0]), float(f[1]), float(f[2]))
	var aim := Vector3(0.0, 0.95, 0.25)
	camera.look_at_from_position(aim + from * 3.0, aim)
	var sheet := Image.create(side * cols, side * clips.size(), false, Image.FORMAT_RGB8)
	for row in clips.size():
		var clip := player.get_animation(clips[row])
		for col in cols:
			player.play(clips[row])
			player.seek(clip.length * col / (cols - 1), true)
			player.pause()
			for i in 3:
				await process_frame
			var shot := view.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(0, 0, side, side), Vector2i(col * side, row * side))
	sheet.save_png(_args.out)
	print("SHEET ", _args.out)
	quit()


func _light(view: Node) -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.22, 0.26)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.7, 0.82)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -40.0, 0.0)
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	view.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12.0, 12.0)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.24, 0.25, 0.27)
	plane.material = stone
	floor_mesh.mesh = plane
	view.add_child(floor_mesh)
