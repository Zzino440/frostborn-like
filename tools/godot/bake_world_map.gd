extends SceneTree
## La parte in Godot della cottura del plastico (docs/world.md → «Mappa del mondo» → *Plastico*); il resto lo fa
## tools/world_map_ground.py, e tools/world_map_bake.sh li mette in fila. Vuole la finestra (godot_bg.sh): in headless non si disegna.
##   -- <cartella di lavoro> places  i modellini dei luoghi in triangoli, per le loro ombre (models.f32)
##   -- <cartella di lavoro> shoot   gli stessi, e pini, alberi secchi e massi veri ripresi dall'angolo fisso della camera, con tre
##                                   livelli di neve (cells/)
##   -- <cartella di lavoro> build   suolo, quote, boschi, nebbia e neve delle cime → assets/ui/world_map/*.res

const OUT := "res://assets/ui/world_map/ui_world_map_%s_v01.res"
const PITCH := 52.0                       ## come WorldMapCamera
const SUN := Vector3(-0.66, 0.62, 0.42)   ## verso il sole, come tools/world_map_ground.py
const CELL := Vector2i(128, 256)          ## una cella dell'atlante
const SHARP := 4                          ## si riprende tanto più grande
const FOOT := 0.16                        ## il piede sta a questa parte dell'altezza della cella, dal basso
const TREE_SPAN := 7.7                    ## m d'altezza in una cella (sul piano dell'immagine), a grandezza vera
const ROCK_SPAN := 3.4
const SNOWS := [0.0, 0.74, 1.0]
const PINE := "res://assets/environment/trees/pine/tree_pine_base_model_v02.glb"
const DEAD := "res://assets/environment/trees/pine/tree_pine_dead_model_v01.glb"
const BROKEN := "res://assets/environment/trees/pine/tree_pine_broken_model_v01.glb"
const ROCKS := ["res://assets/environment/rocks/limestone/rock_limestone_base_model_v02.glb", "res://assets/environment/rocks/limestone/rock_limestone_base_model_v03.glb"]

var _work: String
var _heights: PackedFloat32Array
var _size: Vector2i
var _corner: Vector2
var _step: float


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_work = args[0]
	var info := FileAccess.get_file_as_string(_work + "/height.txt").split(" ")
	_size = Vector2i(int(info[0]), int(info[1]))
	_corner = Vector2(float(info[2]), float(info[3]))
	_step = float(info[4])
	_heights = _floats("height.f32")
	if args[1] in ["places", "shoot"]:
		_shoot_places()
		if args[1] == "shoot":
			await _shoot_trees()
	else:
		_build_land()
		_build_heights()
		var trails := JSON.new()
		trails.parse(FileAccess.get_file_as_string(_work + "/trails.json"))
		_save(trails, "trails")
		_build_trees()
		_build_sea()
		_build_drift()
	quit()


func _floats(name: String) -> PackedFloat32Array:
	return FileAccess.get_file_as_bytes(_work + "/" + name).to_float32_array()


func _points(name: String) -> PackedVector3Array:
	var f := _floats(name)
	var out := PackedVector3Array()
	out.resize(f.size() / 3)
	for i in out.size():
		out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return out


func _save(resource: Resource, name: String) -> void:
	var error := ResourceSaver.save(resource, OUT % name, ResourceSaver.FLAG_COMPRESS)
	print("SALVATO ", OUT % name, " ", error_string(error))


# ------------------------------------------------------------------ riprese
func _shoot_places() -> void:
	var out := PackedFloat32Array()
	var map: Node = load("res://game/world/world_map/world_map.tscn").instantiate()
	for place: Node3D in map.get_node("Places").get_children():
		var at := Vector2i(((Vector2(place.position.x, place.position.z) - _corner) / _step).round())
		var base := Transform3D(place.basis, Vector3(place.position.x, _heights[at.y * _size.x + at.x], place.position.z))
		if place.has_node(^"Hut"):
			place.get_node(^"Hut")._ready()   # la casa si cuce da sola
		for node: MeshInstance3D in place.find_children("*", "MeshInstance3D", true, false):
			if node.name == &"Air":
				continue                         # nebbia, faville e luci dei tumuli dei re: niente ombra
			var turn := Transform3D.IDENTITY
			var shown := true
			var up: Node = node
			while up != place:
				turn = (up as Node3D).transform * turn
				shown = shown and (up as Node3D).visible
				up = up.get_parent()
			for i in node.mesh.get_surface_count() if shown else 0:
				var arrays := node.mesh.surface_get_arrays(i)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
				for k in order:
					var p := base * (turn * points[k])
					out.append_array([p.x, p.y, p.z])
	map.free()
	var file := FileAccess.open(_work + "/models.f32", FileAccess.WRITE)
	file.store_buffer(out.to_byte_array())
	file.close()
	print("MODELLINI ", out.size() / 9, " triangoli")


func _shoot_trees() -> void:
	var list := []                            # modello, giro in gradi, scala, m d'altezza della cella
	for i in 9:
		list.append([PINE, i * 40.0 + 11.0, [Vector3(0.80, 1.34, 0.80), Vector3(0.74, 1.42, 0.74), Vector3(0.92, 1.16, 0.92)][i % 3], TREE_SPAN])
	for i in 5:
		list.append([PINE, i * 72.0 + 30.0, [Vector3(0.66, 1.05, 0.66), Vector3(0.62, 1.2, 0.62)][i % 2], TREE_SPAN])
	for i in 2:
		list.append([BROKEN, i * 150.0 + 20.0, Vector3.ONE, TREE_SPAN])
	for i in 7:
		list.append([DEAD, i * 51.0 + 5.0, Vector3(1.0, 1.12, 1.0), TREE_SPAN])
	for i in 3:
		list.append([BROKEN, i * 110.0 + 70.0, Vector3.ONE, TREE_SPAN])
	for i in 6:
		list.append([ROCKS[i % 2], i * 67.0, Vector3(1.0, [1.0, 1.25, 0.85][i % 3], 1.0), ROCK_SPAN])

	var view := SubViewport.new()
	view.size = CELL * SHARP
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	RenderingServer.directional_shadow_atlas_set_size(8192, false)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.66, 0.84)
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var pitch := deg_to_rad(PITCH)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.1
	cam.far = 60.0
	cam.environment = env
	cam.rotation.x = -pitch
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	sun.shadow_blur = 0.8
	view.add_child(sun)
	sun.look_at_from_position(SUN * 10.0, Vector3.ZERO)

	DirAccess.make_dir_recursive_absolute(_work + "/cells")
	var dresser: Node = load("res://game/world/world_map/world_map.gd").new()
	for snow in SNOWS.size():
		for i in list.size():
			var node: Node3D = load(list[i][0]).instantiate()
			view.add_child(node)
			node.rotation_degrees.y = list[i][1]
			node.scale = list[i][2]
			cam.size = list[i][3]
			cam.position = Vector3(0, sin(pitch), cos(pitch)) * 25.0 + Vector3(0, cos(pitch), -sin(pitch)) * (0.5 - FOOT) * cam.size
			dresser._pastelize(node, SNOWS[snow])
			for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				part.set_instance_shader_parameter(&"wind_weight", 0.0)
				part.lod_bias = 16.0
			for f in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var shot := view.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			shot.save_png("%s/cells/c_%d_%02d.png" % [_work, snow, i])
			node.queue_free()
			await process_frame
	dresser.free()
	print("CELLE ", list.size() * SNOWS.size())


# ------------------------------------------------------------------ pezzi del plastico
func _mesh(points: PackedVector3Array, order: PackedInt32Array, colors := PackedColorArray(), into: ArrayMesh = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	if colors:
		arrays[Mesh.ARRAY_COLOR] = colors
	var out := into if into else ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _build_land() -> void:
	var f := _floats("land_c.f32")
	var colors := PackedColorArray()
	for i in range(0, f.size(), 4):
		colors.append(Color(f[i], f[i + 1], f[i + 2], f[i + 3]))
	_save(_mesh(_points("land_v.f32"), FileAccess.get_file_as_bytes(_work + "/land_i.i32").to_int32_array(), colors), "land")


## Una quota ogni due: bastano per appoggiarci i segni e per lo spessore della nebbia.
func _build_heights() -> void:
	var half := Vector2i((_size.x + 1) / 2, (_size.y + 1) / 2)
	var out := Image.create_empty(half.x, half.y, false, Image.FORMAT_RF)
	for z in half.y:
		for x in half.x:
			out.set_pixel(x, z, Color(_heights[z * 2 * _size.x + x * 2], 0, 0))
	out.convert(Image.FORMAT_RH)
	out.generate_mipmaps()                            # la nebbia si appoggia su quote lisciate
	_save(out, "heights")


## Ogni albero è un rettangolo in piedi, alto quel che serve perché la camera lo veda come nella ripresa. Il colore dell'istanza è la
## luce che gli arriva; nei dati: cella, caso (0..1), quanto si stringe in cima (i pini: meno pixel vuoti da mischiare).
func _build_trees() -> void:
	var tall := 1.0 / cos(deg_to_rad(PITCH))
	var wide := 0.5 * CELL.x / CELL.y
	var card := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-wide, (1.0 - FOOT) * tall, 0), Vector3(wide, (1.0 - FOOT) * tall, 0), Vector3(-wide, -FOOT * tall, 0), Vector3(wide, -FOOT * tall, 0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2])
	card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var f := _floats("items.f32")              # tipo, x, y, z, scala, caso, sole, occlusione, neve, quota della nebbia
	var out := MultiMesh.new()
	out.transform_format = MultiMesh.TRANSFORM_3D
	out.use_colors = true
	out.use_custom_data = true
	out.mesh = card
	out.instance_count = f.size() / 10
	for i in out.instance_count:
		var k := i * 10
		var kind := int(f[k])
		var luck := f[k + 5]
		var cell: int = [int(luck * 14), 16 + int(luck * 10), 26 + int(luck * 6)][kind]
		cell += 64 if f[k + 8] > 0.75 else 32 if f[k + 8] > 0.3 else 0
		out.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * f[k + 4] * [TREE_SPAN, TREE_SPAN, ROCK_SPAN][kind]), Vector3(f[k + 1], f[k + 2], f[k + 3])))
		var light := (0.42 + 0.58 * f[k + 6]) * (0.62 + 0.38 * f[k + 7]) * lerpf(0.86, 1.1, fmod(luck * 7.3, 1.0))
		out.set_instance_color(i, Color(light * lerpf(1.0, 1.08, fmod(luck * 3.7, 1.0)), light, light * lerpf(1.0, 1.06, 1.0 - f[k + 6])))
		out.set_instance_custom_data(i, Color(cell, fmod(luck * 11.7, 1.0), 0.42 if kind == 0 else 1.0, 0))
	_save(out, "trees")


func _build_sea() -> void:
	var out: ArrayMesh
	for name: String in ["part", "full"]:      # prima il bordo sfilacciato, poi il pieno: i materiali stanno in quest'ordine
		out = _mesh(_points("sea_%s_v.f32" % name), FileAccess.get_file_as_bytes(_work + "/sea_%s_i.i32" % name).to_int32_array(), PackedColorArray(), out)
	_save(out, "sea")


## Neve soffiata via dalle cime più alte: un velo per cima.
func _build_drift() -> void:
	var points := _points("peaks.f32")
	var out := MultiMesh.new()
	out.transform_format = MultiMesh.TRANSFORM_3D
	out.use_custom_data = true
	out.mesh = QuadMesh.new()
	out.instance_count = points.size()
	for i in points.size():
		out.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (5.0 + 3.0 * fmod(i * 0.618, 1.0))), points[i]))
		out.set_instance_custom_data(i, Color(fmod(i * 0.618, 1.0), 0, 0, 0))
	_save(out, "drift")
