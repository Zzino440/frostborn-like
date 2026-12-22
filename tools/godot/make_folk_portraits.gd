extends SceneTree
## Ritratti delle persone del focolare (docs/folk.md): la scena di ognuna, inquadrata da vicino su fondo trasparente, in
## assets/ui/portraits/<id>_portrait_v01.png. Serve la grafica (non headless):
##   Godot --path . --script tools/godot/make_folk_portraits.gd [-- folk_bersi]   (senza nome: tutti)

const SIZE := Vector2i(420, 480)
const OUT := "res://assets/ui/portraits/%s_portrait_v01.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.size = SIZE
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0, 0, 0, 0)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.62, 0.7, 0.8)
	air.environment.ambient_light_energy = 0.55
	view.add_child(air)
	for light: Array in [[Vector3(-0.55, 0.7, 0.0), Color(1.0, 0.86, 0.7), 1.5], [Vector3(-0.3, -2.4, 0.0), Color(1.0, 0.6, 0.32), 1.1]]:
		var sun := DirectionalLight3D.new()
		sun.rotation = light[0]
		sun.light_color = light[1]
		sun.light_energy = light[2]
		view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 26.0
	view.add_child(camera)
	var only := OS.get_cmdline_user_args()
	for file in ResourceLoader.list_directory("res://data/folk/"):
		if only and not file.get_basename() in only:
			continue
		var person: Resource = load("res://data/folk/" + file)
		var body: Node3D = person.scene.instantiate()
		var model: Node3D = body.get_node("Model")
		body.remove_child(model)               # solo la figura: le sue cose non servono, e il corpo della base vuole la base
		body.free()
		view.add_child(model)
		model.rotation.y = PI - 0.35
		if model.weapon:                       # chi lavora a due mani si ritrae in piedi, con l'attrezzo
			model.wait_for_blow()
		else:
			model.settle()
		model.clips.seek(0.6, true)
		model.look.yaw = 0.3
		for i in 6:
			await process_frame
		var head: Vector3 = model.skeleton.global_transform * model.skeleton.get_bone_global_pose(model.skeleton.find_bone("Head")).origin
		camera.global_position = head + Vector3(0.0, 0.04, 1.95)
		camera.look_at(head + Vector3(0.0, -0.1, 0.0))
		for i in 6:
			await process_frame
		var picture := view.get_texture().get_image()
		print("%s %s" % [person.id, error_string(picture.save_png(OUT % person.id))])
		model.queue_free()
	quit()
