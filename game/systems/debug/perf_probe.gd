extends Node
## Sonda prestazioni per il telefono (solo build di debug). Parte se esiste user://perf_probe
## (sul telefono: `adb shell run-as <pacchetto> touch files/perf_probe`): aspetta che la mappa sia carica,
## poi misura tutto acceso e una cosa spenta alla volta, e scrive nel log righe `PERF <prova> ...`
## (leggerle con `adb logcat -s godot`). Il PG deve stare fermo durante le misure.

const WARMUP := 2.0
const MEASURE := 6.0


func _ready() -> void:
	if not OS.is_debug_build() or not FileAccess.file_exists("user://perf_probe"):
		queue_free()
		return
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await get_tree().create_timer(8.0, true, false, true).timeout   # mappa, props e shader pronti
	var root := get_tree().root
	var sun := root.find_children("*", "DirectionalLight3D", true, false)
	var envs := root.find_children("*", "WorldEnvironment", true, false)
	var env: Environment = envs[0].environment if envs else null
	var terrain: Node = root.find_children("*", "Terrain3D", true, false).front()
	var mat: Resource = terrain.material if terrain else null
	if terrain:
		var props := {}
		for k in ["tessellation_level", "displacement_scale", "displacement_sharpness", "mesh_size", "mesh_lods", "vertex_spacing", "cast_shadows", "instancer_mode"]:
			props[k] = terrain.get(k)
		for k in ["auto_shader_enabled", "dual_scaling_enabled", "macro_variation_enabled", "projection_enabled", "texture_filtering", "world_background"]:
			props[k] = mat.get(k)
		print("PERF terreno ", props)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # col vsync i tempi si agganciano a 16,7/33,3/50 ms
	var scale := func(f): get_viewport().scaling_3d_scale = f
	var mobile: Shader = mat.shader_override
	var variant := func(from: String, to: String) -> Shader:
		var sh := Shader.new()
		sh.code = mobile.code.replace(from, to)
		return sh
	var flat := Shader.new()   # stesso vertex, fragment a colore fisso: dice quanto pesano i pixel
	flat.code = mobile.code.replace("void fragment() {\n", "void fragment() {\n\tif (UV.x > -1e9) { ALBEDO = vec3(0.35, 0.4, 0.25); ROUGHNESS = 0.9; } else {\n").strip_edges() + "\n}\n"
	var lambert: Shader = variant.call("diffuse_burley,specular_schlick_ggx", "diffuse_lambert,specular_disabled")
	var no_recv: Shader = variant.call("diffuse_burley,specular_schlick_ggx", "diffuse_burley,specular_schlick_ggx,shadows_disabled")
	var minimal: Shader = variant.call("diffuse_burley,specular_schlick_ggx", "diffuse_lambert,specular_disabled,shadows_disabled")
	var use := func(sh, on): mat.shader_override = sh if on else mobile
	var no_nrm := func(on): mat.set_shader_param("normal_maps", not on)
	var decals := root.find_children("*", "Decal", true, false)
	var vpn := get_viewport()
	var mode0 := vpn.scaling_3d_mode
	var scale0 := vpn.scaling_3d_scale
	print("PERF risoluzione %s  scala 3D %s  modo %d" % [DisplayServer.window_get_size(), vpn.scaling_3d_scale, mode0])
	var res := func(f: float, fsr: bool, on: bool):
		vpn.scaling_3d_scale = f if on else scale0
		vpn.scaling_3d_mode = (Viewport.SCALING_3D_MODE_FSR if fsr else Viewport.SCALING_3D_MODE_BILINEAR) if on else mode0
	var sun0: DirectionalLight3D = sun[0]
	var smode: int = sun0.directional_shadow_mode
	var layers := root.find_children("*", "CanvasLayer", true, false)
	var tm: int = env.tonemap_mode
	var tone := func(mode: int, on: bool): env.tonemap_mode = mode if on else tm
	var adj: bool = env.adjustment_enabled
	print("PERF tonemap %d  regolazioni %s" % [tm, adj])
	var steps := [
		["gioco", func(on): pass, "gioco"],
		["tonemap Filmic", func(on): tone.call(Environment.TONE_MAPPER_FILMIC, on), "filmic"],
		["tonemap ACES", func(on): tone.call(Environment.TONE_MAPPER_ACES, on)],
		["tonemap lineare", func(on): tone.call(Environment.TONE_MAPPER_LINEAR, on)],
		["regolazioni colore spente", func(on): env.adjustment_enabled = adj and not on],
		["lineare + regolazioni spente", func(on): tone.call(Environment.TONE_MAPPER_LINEAR, on); env.adjustment_enabled = adj and not on],
		["ombre sole spente + scala 0.5", func(on): sun0.shadow_enabled = not on; vpn.scaling_3d_scale = 0.5 if on else scale0],
		["gioco (ripetuto)", func(on): pass],
	]
	print("PERF inizio  schermo %s  renderer %s  driver %s" % [get_viewport().get_visible_rect().size,
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), RenderingServer.get_current_rendering_driver_name()])
	for step in steps:
		step[1].call(true)
		await get_tree().create_timer(WARMUP, true, false, true).timeout
		var r := await _measure(vp)
		print("PERF %-28s fps %5.1f  frame %6.1f ms  gpu %6.1f ms  cpu %5.1f ms  draw %d  prim %dk" % [step[0], 1000.0 / r.x, r.x, r.y, r.z,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		if step.size() > 2:
			print("PERF screenshot ", step[2])
			await get_tree().create_timer(4.0, true, false, true).timeout
		step[1].call(false)
	print("PERF fine")


var _saved := {}


## Valore originale di una proprietà (salvato alla prima lettura, prima di cambiarla).
func _orig(obj: Object, prop: String) -> Variant:
	return _saved[[obj, prop]]


func _measure(vp: RID) -> Vector3:
	var n := 0
	var frame := 0.0
	var gpu := 0.0
	var cpu := 0.0
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < MEASURE * 1e6:
		await get_tree().process_frame
		n += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	frame = (Time.get_ticks_usec() - t0) / 1000.0 / n
	return Vector3(frame, gpu / n, cpu / n)
