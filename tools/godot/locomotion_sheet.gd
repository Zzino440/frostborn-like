extends SceneTree
## Provini del personaggio in movimento, dal vero AnimationTree di CharacterModel: una riga per vista, una colonna per istante.
## Serve una finestra (non --headless). Predefinito: un ciclo intero alla velocità data.
##
##   Godot_console.exe --path . --script tools/godot/locomotion_sheet.gd -- --out=C:/percorso/corsa.png [--speed=3.2] [--phases=12]
##     [--views=side,front,quarter,game] [--outfit=warden] [--hold=res://data/items/….tres] [--cell=200x260] [--ortho=2.3]
##   --path="0:0;0.3:3.2;1.2:3.2,90;1.8:0"   al posto del ciclo: secondo:velocità[,verso in gradi] come li chiede il giocatore; il corpo
##                                           accelera e si volta con i valori di player.gd. --every=0.0667 = secondi fra due colonne
##   --strike=0.5                            nel percorso: a quel secondo parte il gesto dell'oggetto in mano (o quello di --action=res://….tres)
##   --fidget=0.5,1                          nel percorso: a quel secondo parte la variazione del fermo numero 1
##   --clips=C:/cartella                     fermo, camminata e corsa (locomotion_*.tres) da un'altra cartella: per il confronto prima/dopo
##   --frames=C:/cartella/nome               salva invece i singoli fotogrammi nome_<vista>_0000.png… a --every secondi
const DT := 1.0 / 60.0
const VIEWS := {   # verso da cui si guarda (gradi attorno al corpo; 0 = di fronte), inclinazione
	"side": [90.0, 4.0], "front": [0.0, 4.0], "back": [180.0, 4.0], "quarter": [40.0, 12.0], "game": [140.0, 50.0], "gamefront": [-40.0, 50.0]}

var _args := {}
var _model: CharacterModel
var _visual := Node3D.new()
var _camera := Camera3D.new()
var _view := SubViewport.new()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		_args[arg.trim_prefix("--").get_slice("=", 0)] = arg.substr(arg.find("=") + 1)
	var cell := Vector2i(int(_opt("cell", "200x260").get_slice("x", 0)), int(_opt("cell", "200x260").get_slice("x", 1)))
	_build_stage(cell)
	await process_frame
	var views := _opt("views", "side,front,quarter,game").split(",")
	var every := float(_opt("every", "0.0667"))
	var speed := float(_opt("speed", "3.2"))
	var path := _read_path()
	var shots := int(_opt("phases", "12"))
	if path.is_empty():
		var body := _model.body
		var run := clampf((speed - body.walk_speed) / (body.jog_speed - body.walk_speed), 0.0, 1.0)
		var cycle := lerpf(body.walk.length, body.run.length, run) if speed > 0.05 else body.idle.length
		every = float(_args.every) if _args.has("every") else cycle / shots
		_step(0.0, speed, true)
		for i in 60:
			_step(DT, speed, true)
	else:
		shots = int(path[-1][0] / every) + 1
		_step(1.0, path[0][1], true)
	var sheet := Image.create(cell.x * shots, cell.y * views.size(), false, Image.FORMAT_RGB8)
	var time := 0.0
	var velocity: Vector3 = Vector3.FORWARD * path[0][1] if path else Vector3.ZERO
	var strike_at := float(_opt("strike", "-1"))
	var fidget_at := float(_opt("fidget", "-1").get_slice(",", 0))
	for i in shots:
		while time < i * every - 0.0001:
			var dt := minf(DT, i * every - time)
			if path.is_empty():
				_step(dt, speed, true)
			else:
				var wish := [0.0, 0.0]
				for key: Array in path:
					if key[0] <= time + 0.0001:
						wish = [key[1], key[2]]
				var dir := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(wish[1]))
				velocity = velocity.move_toward(dir * wish[0], 30.0 * dt)
				if wish[0] > 0.0:
					_visual.rotation.y = lerp_angle(_visual.rotation.y, deg_to_rad(wish[1]), 1.0 - exp(-14.0 * dt))
				_visual.position += velocity * dt
				if strike_at >= 0.0 and time >= strike_at:
					strike_at = -1.0
					_model.strike()
				if fidget_at >= 0.0 and time >= fidget_at:
					fidget_at = -1.0
					_model._tree["parameters/fidget_pick/transition_request"] = _opt("fidget", "").get_slice(",", 1)
					_model._tree["parameters/fidget/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
				_step(dt, velocity.length(), false)
			time += dt
		for v in views.size():
			var image := await _shoot(views[v])
			if _args.has("frames"):
				image.save_png("%s_%s_%04d.png" % [_args.frames, views[v], i])
			else:
				sheet.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * i, cell.y * v))
	if not _args.has("frames"):
		sheet.save_png(_args.out)
		print("PROVINO %s  %d istanti ogni %.3f s, viste %s" % [_args.out, shots, every, ",".join(views)])
	quit()


func _opt(key: String, default: String) -> String:
	return _args.get(key, default)


func _read_path() -> Array:
	var keys := []
	for part in _opt("path", "").split(";", false):
		var wish := part.get_slice(":", 1).split(",")
		keys.append([float(part.get_slice(":", 0)), float(wish[0]), float(wish[1]) if wish.size() > 1 else (keys[-1][2] if keys else 0.0)])
	return keys


## Un passo di gioco a mano: velocità, modello (variazioni, inclinazioni) e AnimationTree.
func _step(dt: float, speed: float, travel: bool) -> void:
	if travel:
		_visual.position += -_visual.basis.z * speed * dt
	_model.set_move_speed(speed)
	if _args.has("path"):
		_model._idle_wait = 100.0   # niente variazioni a caso
	_model._process(dt)
	_model._tree.advance(dt)


func _build_stage(cell: Vector2i) -> void:
	_view.size = cell
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.environment.ambient_light_energy = 0.7
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 150, 0)
	sun.shadow_enabled = true
	_view.add_child(sun)
	# Pavimento a riquadri da mezzo metro: si vede se il piede scivola
	var floor := MeshInstance3D.new()
	floor.mesh = PlaneMesh.new()
	floor.mesh.size = Vector2(400, 400)
	var shader := Shader.new()
	shader.code = "shader_type spatial; varying vec3 w; void vertex(){w=VERTEX;} void fragment(){vec2 c=floor(w.xz*2.0); ALBEDO=vec3(mod(c.x+c.y,2.0)<0.5?0.30:0.36); ROUGHNESS=1.0;}"
	var material := ShaderMaterial.new()
	material.shader = shader
	floor.material_override = material
	_view.add_child(floor)
	_view.add_child(_visual)
	_view.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = float(_opt("ortho", "2.3"))

	var appearance := CharacterAppearance.new()
	appearance.body = load(_opt("profile", "res://assets/characters/human/body/char_body_base_male_profile.tres"))
	if _args.has("clips"):
		appearance.body = appearance.body.duplicate()
		for clip: String in ["idle", "walk", "run"]:
			appearance.body.set(clip, ResourceLoader.load("%s/locomotion_%s01.tres" % [_args.clips, clip], "", ResourceLoader.CACHE_MODE_IGNORE))
	_model = CharacterModel.new()
	_model.appearance = appearance
	_visual.add_child(_model)
	_model.set_process(false)
	_model._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if _args.has("outfit"):
		for file in ResourceLoader.list_directory("res://data/items/wear/"):
			if file.get_basename().ends_with("_" + _args.outfit):
				var item := load("res://data/items/wear/" + file) as ItemData
				_model.set_wear(item.slot, item)
	if _args.has("hold"):
		_model.equip(load(_args.hold))
	if _args.has("action"):
		_model.set_action(load(_args.action))


func _shoot(view: String) -> Image:
	var v: Array = VIEWS[view]
	var yaw := deg_to_rad(v[0]) + PI   # il corpo guarda -Z: 0 = di fronte
	var pitch := deg_to_rad(v[1])
	var center := _visual.position + Vector3(0, 0.95, 0)
	_camera.position = center + Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)) * 12.0
	_camera.look_at(center)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var image := _view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image
