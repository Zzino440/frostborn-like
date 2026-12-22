## Prova di stile «il focolare contro il freddo» (art/style-guide.md → «Direzione: il focolare contro il freddo»): scatta foto
## di una zona col gioco di oggi o con lo stile di prova, messo solo a runtime. Non cambia il gioco né il salvataggio.
##   timeout 90 <Godot console> --path . --resolution 1608x720 --script tools/godot/style_shot.gd -- --place=pine_forest --out=C:/cartella --n=2 --seed=7 --style=1
## Senza --style = gioco di oggi; 1 = stile scelto; 2 = più cupo (scartato per ora). Serve la finestra (non --headless).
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
	root.get_node("Seasons").show_snow(root.get_node("Seasons").snow_at(place))
	map.enter(player)
	player.health.invulnerable = true
	camera.make_current()
	if a.has("style"): await _style(map, player, a.style == "2")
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
	if spots.is_empty(): spots = [Vector3(0, 0, 0)]
	print("SPOTS ", spots.size())
	for k in mini(int(a.get("n", "2")), spots.size()):
		var s: Vector3 = spots[k * maxi(1, spots.size() / 3) % spots.size()]
		player.global_position = Vector3(s.x, load("res://game/world/terrain/ground.gd").height(map.terrain.data, s) + 0.1, s.z) if ResourceLoader.exists("res://game/world/terrain/ground.gd") else s + Vector3.UP * 0.3
		camera.call(&"snap")
		for i in 40: await process_frame
		root.get_texture().get_image().save_png("%s/%s_%s_%d.png" % [a.out, a.place, "s" + a.style + a.get("off", "") if a.has("style") else "old", k])
		print("FOTO ", a.place, k)
	quit()

func _style(map, player, dark: bool) -> void:
	var sh := Shader.new()
	var c: String = map.TERRAIN_SHADER.code
	c = c.replace("void fragment() {", """
global uniform vec3 player_pos;
uniform sampler2D macro_map : filter_linear_mipmap, repeat_enable;
void fragment() {""")
	c = c.replace("vec4 alb = textureGrad(_texture_array_albedo, tuv, dd.xy, dd.zw);", """vec4 alb = textureGrad(_texture_array_albedo, tuv, dd.xy, dd.zw);
		vec3 soft = textureLod(_texture_array_albedo, tuv, 6.0).rgb;
		alb.rgb = mix(soft, alb.rgb, 0.42);""")
	c = c.replace("float s = _texture_uv_scale_array[id] * 0.5;", "float s = _texture_uv_scale_array[id] * 0.5 * 1.7;")
	c = c.replace("float sharpness = fma(56., blend_sharpness, 8.);", "float sharpness = 7.0;")
	c = c.replace("	if (snow_amount > 0.0) {", """	{
		float m = texture(macro_map, v_vertex.xz / 53.0).r;
		float l = dot(ALBEDO, vec3(0.3, 0.59, 0.11));
		ALBEDO = mix(vec3(l) * vec3(0.92, 0.98, 1.06), ALBEDO, 0.5) * mix(0.55, 1.15, smoothstep(0.25, 0.75, m));
		float near = 1.0 - smoothstep(1.0, 8.0, length(v_vertex.xz - player_pos.xz));
		ALBEDO *= mix(vec3(1.0), vec3(1.55, 1.38, 1.15), near);
	}
	if (snow_amount > 0.0) {""")
	sh.code = c
	map.terrain.material.shader_override = sh
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = FastNoiseLite.new()
	nt.noise.frequency = 0.035
	nt.generate_mipmaps = true
	await nt.changed
	map.terrain.material.set_shader_param(&"macro_map", nt)
	for n in map.find_children("*", "GeometryInstance3D", true, false):
		var mats := [n.material_override]
		if n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count(): mats.append(n.get_active_material(i))
		for m in mats:
			if m is ShaderMaterial and m.shader and m.shader.resource_path.contains("wind_sway") and not m.has_meta("done"):
				m.set_meta("done", true)
				var al = m.get_shader_parameter("albedo")
				var b: Color = al if al != null else Color.WHITE
				m.set_shader_parameter("albedo", Color(b.r * 0.62, b.g * 0.60, b.b * 0.62, b.a))
	var amb := get_first_node_in_group(&"ambience")
	var sun: DirectionalLight3D = amb.get_node("Sun")
	sun.rotation_degrees = Vector3(-34, -140, 0)
	sun.light_color = Color(0.86, 0.91, 1.0) if dark else Color(1.0, 0.93, 0.84)
	sun.light_energy = 1.35 if dark else 1.55
	sun.shadow_blur = 2.0
	var env: Environment = amb.get_node("WorldEnvironment").environment
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_color = Color(0.42, 0.52, 0.66)
	env.ambient_light_energy = 0.7 if dark else 1.05
	env.tonemap_exposure *= 1.05
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.95
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vs := Shader.new()
	vs.code = "shader_type canvas_item; void fragment(){ vec2 d=(UV-vec2(0.5,0.48))*vec2(1.05,1.0); COLOR=vec4(0.015,0.025,0.04, smoothstep(0.22,0.72,length(d))*%s); }" % ("0.75" if dark else "0.5")
	var vm := ShaderMaterial.new()
	vm.shader = vs
	r.material = vm
	layer.add_child(r)
