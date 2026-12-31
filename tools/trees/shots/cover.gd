extends SceneTree
## Quanto suolo nasconde ogni albero dalla camera di gioco (50°): la sagoma su fondo magenta, in metri quadri di terreno.
## Si lancia con `shots.sh cover`; media di tre giri (−35°, 0°, 35°).

const WIDE := 9.0          # metri inquadrati

func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(1, 0, 1)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color.WHITE
	world.add_child(sky)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = WIDE
	cam.rotation_degrees.x = -50.0
	cam.position = Vector3(0, 2.4, 0) + cam.basis.z * 30.0
	for path in OS.get_cmdline_user_args()[0].split(","):
		var tree: Node3D = load(path).instantiate()
		tree.set_script(null)
		world.add_child(tree)
		var sum := 0.0
		for yaw: float in [-35.0, 0.0, 35.0]:
			tree.rotation_degrees.y = yaw
			for i in 6:
				await process_frame
			var shot := root.get_texture().get_image()
			for y in shot.get_height():
				for x in shot.get_width():
					var p := shot.get_pixel(x, y)
					if not (p.r > 0.85 and p.g < 0.25 and p.b > 0.85):
						sum += pow(WIDE / shot.get_height(), 2) / sin(deg_to_rad(50.0))
		print("COPRE %s %.1f m2" % [path.get_file(), sum / 3.0])
		tree.queue_free()
		await process_frame
	quit()
