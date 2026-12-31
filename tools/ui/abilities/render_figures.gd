extends SceneTree
## Figure per le icone delle abilità (tools/ui/abilities/compose.py): il PG vero nella posa vera, in creta chiara con le sue pieghe,
## più la profondità e la maschera dell'arma. Soggetti in figures.json: vestito, arma, clip e istante, giro della camera, luce.
##     tools/godot/godot_bg.sh --path . --resolution 400x300 --script tools/ui/abilities/render_figures.gd [-- --only=leap,spin]
## → art/ui/abilities/figures/<nome>_figure.png, _depth.png, _weapon.png (768×768, trasparenti)
const HERE := "res://tools/ui/abilities/figures.json"
const OUT := "res://art/ui/abilities/figures/"
const SIZE := 768
const CLAY := Color(0.80, 0.86, 0.92)
var vp: SubViewport
var cam: Camera3D
var key: DirectionalLight3D
var rim: DirectionalLight3D
var fill: DirectionalLight3D

func _initialize() -> void:
	_go.call_deferred()

func _light(energy: float) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_energy = energy
	vp.add_child(l)
	return l

func _go() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else ""
	var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string(HERE))
	var only := String(args.get("only", "")).split(",", false)
	vp = SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.55, 0.72)
	env.ambient_light_energy = 0.30
	we.environment = env
	vp.add_child(we)
	key = _light(0.85)
	key.shadow_enabled = true
	rim = _light(3.0)
	fill = _light(0.10)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	for job: Dictionary in jobs:
		if only and not job.name in only:
			continue
		await _render(job, ProjectSettings.globalize_path(OUT))
	quit()

func _clay(root_node: Node, color: Color, rough := 0.62) -> void:
	for mesh: MeshInstance3D in root_node.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh:
			continue
		mesh.material_overlay = null
		for i in mesh.mesh.get_surface_count():
			var old := mesh.get_active_material(i)
			var m := StandardMaterial3D.new()
			m.albedo_color = color
			m.roughness = rough
			if old is BaseMaterial3D:
				if old.normal_enabled:
					m.normal_enabled = true
					m.normal_texture = old.normal_texture
					m.normal_scale = old.normal_scale * 0.7
				m.cull_mode = old.cull_mode
				m.transparency = old.transparency
				if old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					m.albedo_texture = old.albedo_texture
					m.alpha_scissor_threshold = 0.4
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mesh.set_surface_override_material(i, m)

func _flat(root_node: Node, color: Color) -> void:
	for mesh: MeshInstance3D in root_node.find_children("*", "MeshInstance3D", true, false):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.material_override = m

## Profondità lungo la camera (rosso) e normale nella vista (verde, blu): da qui si ricavano i tagli fra le parti.
func _depth(root_node: Node, near: float, far: float) -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float near; uniform float far;
void fragment() {
	vec3 c = vec3(clamp((-VERTEX.z - near) / (far - near), 0.0, 1.0), NORMAL.x * 0.5 + 0.5, NORMAL.y * 0.5 + 0.5);
	ALBEDO = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter(&"near", near)
	m.set_shader_parameter(&"far", far)
	for mesh: MeshInstance3D in root_node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = m

func _shoot(path: String) -> void:
	for f in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(path)

func _render(job: Dictionary, out: String) -> void:
	var holder := Node3D.new()
	vp.add_child(holder)
	var weapon: Array[Node] = []
	var skeleton: Skeleton3D
	if job.has("glb"):
		var beast: Node3D = load(job.glb).instantiate()
		holder.add_child(beast)
		beast.scale = Vector3.ONE * float(job.get("scale", 1.0))
		skeleton = beast.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = beast.find_children("*", "AnimationPlayer", true, false)[0]
		if job.has("beast_clip"):
			ap.play(job.beast_clip)
			ap.seek(float(job.t), true)
			ap.pause()
		for b: Array in job.get("bend", []):
			var id := skeleton.find_bone(b[0])
			skeleton.set_bone_pose_rotation(id, skeleton.get_bone_pose_rotation(id) * Quaternion(Vector3(b[1], b[2], b[3]).normalized(), deg_to_rad(float(b[4]))))
		_clay(beast, CLAY)
	else:
		var viewer: Node = load("res://playground/character_viewer/character_viewer.tscn").instantiate()
		var model: CharacterModel = viewer.get_node("CharacterModel")
		viewer.remove_child(model)
		viewer.free()
		holder.add_child(model)
		await process_frame
		for part in ["helmet", "coat", "bracers", "trousers", "boots"]:
			var path := "res://data/items/wear/wear_%s_%s.tres" % [part, job.get("outfit", "raven")]
			if part in job.get("without", []) or not ResourceLoader.exists(path):
				continue
			var item: ItemData = load(path)
			model.set_wear(item.slot, item)
		if job.has("weapon"):
			model.equip(load("res://data/items/weapons/%s.tres" % job.weapon))
			for n in [model.hand_r, model.hand_l, model.bow_hand]:
				if n:
					weapon.append(n)
		await process_frame
		_clay(model, CLAY)
		for n in weapon:
			_clay(n, Color(1, 1, 1), 0.35)
			if job.has("weapon_scale"):
				for c in n.get_children():
					if c is Node3D:
						c.scale *= float(job.weapon_scale)
		var player := AnimationPlayer.new()
		model.add_child(player)
		player.root_node = player.get_path_to(model.model)
		var lib := AnimationLibrary.new()
		lib.add_animation(&"c", model.for_body(load(job.clip)))
		player.add_animation_library(&"l", lib)
		model._tree.active = false
		model.set_process(false)
		model.skeleton.reset_bone_poses()
		player.play(&"l/c")
		player.seek(float(job.t), true)
		player.pause()
		skeleton = model.skeleton
		if job.has("pull"):
			var bow: Bow = model.find_children("*", "Bow", true, false)[0]
			bow.set_process(false)
			bow._show_pull(float(job.pull))
	var pitch := deg_to_rad(float(job.get("pitch", 5)))
	var yaw := deg_to_rad(float(job.yaw))
	var at := Vector3.ZERO
	if skeleton:
		var bone := skeleton.find_bone(job.get("bone", "Hips"))
		at = skeleton.global_transform * skeleton.get_bone_global_pose(maxi(bone, 0)).origin
	if job.has("at"):
		at = Vector3(job.at[0], job.at[1], job.at[2])
	var dir := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	cam.size = float(job.get("size", 2.4))
	cam.position = at + dir * 8.0
	cam.look_at(at)
	cam.rotate_object_local(Vector3.BACK, deg_to_rad(float(job.get("roll", 0))))
	var shift: Array = job.get("shift", [0, 0])
	cam.position += cam.global_basis.x * float(shift[0]) + cam.global_basis.y * float(shift[1])
	var side := float(job.get("side", 1.0))      # da che parte viene il colore: 1 = destra, -1 = sinistra
	var up := cam.global_basis.y
	var right := cam.global_basis.x
	key.global_transform = Transform3D(Basis.looking_at(-(dir * 0.9 + up * 1.0 - right * 0.7 * side).normalized()), Vector3.ZERO)
	fill.global_transform = Transform3D(Basis.looking_at(-(dir + right * 0.8 * side).normalized()), Vector3.ZERO)
	rim.global_transform = Transform3D(Basis.looking_at(-(-dir * 0.8 + up * float(job.get("rim_up", 0.2)) + right * 1.1 * side).normalized()), Vector3.ZERO)
	rim.light_color = Color(job.get("rim", "ffffff"))
	rim.light_energy = float(job.get("rim_energy", 1.4))
	await _shoot(out + job.name + "_figure.png")
	vp.msaa_3d = Viewport.MSAA_DISABLED
	_depth(holder, 8.0 - float(job.get("deep", 1.0)), 8.0 + float(job.get("deep", 1.0)))
	await _shoot(out + job.name + "_depth.png")
	vp.msaa_3d = Viewport.MSAA_8X
	_flat(holder, Color.BLACK)
	for n in weapon:
		_flat(n, Color.WHITE)
	await _shoot(out + job.name + "_weapon.png")
	print("FOTO " + String(job.name))
	holder.queue_free()
	await process_frame
