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
	# Si misura solo a gioco iniziato: prima la schermata di caricamento riscalda gli shader e la GPU va lenta apposta.
	await _loaded()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # col vsync i tempi si agganciano a 16,7/33,3/50 ms
	Engine.max_fps = 0   # senza limite FPS: si misura il costo vero
	var what := FileAccess.get_file_as_string("user://perf_probe").strip_edges()
	if what == "world_map":
		await _run(vp, await _world_map_steps())
		return
	if what == "foto":   # foto dietro i pannelli (hud.gd → _snapshot) uguale al fotogramma di prima?
		var hud: Node = get_tree().current_scene.get_node("Hud")
		get_viewport().get_texture().get_image().save_png("user://foto_prima.png")
		hud._toggle(hud._inventory, true)
		await get_tree().create_timer(1.0, true, false, true).timeout
		hud._frozen.texture.get_image().save_png("user://foto_pannello.png")
		hud._toggle(hud._inventory, false)
		print("PERF fine")
		return
	if what == "scatti":
		await _hitches()
		return
	var exp := what.begins_with("exp")
	what = what.trim_prefix("exp_")
	if what.begins_with("place_"):   # una zona: ci si va dalla mappa del mondo, come il giocatore
		await _world_map_steps()
		get_tree().current_scene._on_place_entered(load("res://data/places/%s.tres" % what))
		await _loaded()
	await _run(vp, _exp_steps() if exp else _map_steps())


## Prove di varianti che a vista non dovrebbero cambiare nulla (file user://perf_probe con scritto `exp`), a qualità Media.
func _exp_steps() -> Array:
	var main := get_tree().current_scene
	var player: Node3D = main.get_node("Player")
	var terrain: Node = main.map.get_node("Terrain3D")
	var edge: MapEdge = main.map.find_children("*", "MapEdge", true, false)[0]
	var mats: Array = []
	for m: MeshInstance3D in edge.get_children().filter(func(n): return n is MeshInstance3D):
		if not mats.has(m.material_override):
			mats.append(m.material_override)
	var shader0: Shader = mats[0].shader
	var noise0: Texture2D = mats[0].get_shader_parameter("noise")
	var mip := Shader.new()
	mip.code = shader0.code.replace("repeat_enable, filter_linear;", "repeat_enable, filter_linear_mipmap;")
	assert(mip.code != shader0.code)
	var small := NoiseTexture2D.new()   # stesso disegno in 128 px: frequenza ×4
	small.width = 128
	small.height = 128
	small.seamless = true
	small.noise = FastNoiseLite.new()
	small.noise.frequency = 0.08
	var use := func(on: bool, sh: Shader, tex: Texture2D) -> void:
		for mt: ShaderMaterial in mats:
			mt.shader = sh if on else shader0
			mt.set_shader_parameter("noise", tex if on else noise0)
	var p := Vector3(26.0, 0.0, 2.0)
	p.y = Ground.height(terrain.data, p) + 0.2
	player.global_position = p
	main.get_node("Camera").snap()
	Settings.set_quality(1)
	return [
		["bordo, nebbia di oggi", func(on): pass, "nb_oggi"],
		["bordo, rumore con mipmap", func(on): use.call(on, mip, noise0), "nb_mip"],
		["bordo, rumore 128 px", func(on): use.call(on, shader0, small), "nb_128"],
		["bordo, mipmap e 128 px", func(on): use.call(on, mip, small), "nb_tutto"],
		["bordo, nebbia spenta", func(on): edge.visible = not on],
		["bordo, nebbia di oggi (ripetuto)", func(on): pass],
	]


## Sagoma del PG senza leggere la profondità della scena: test di profondità invertito (disegna solo dove qualcosa
## copre) e vertici avvicinati alla camera di min_gap lungo il raggio di vista (sullo schermo la forma non cambia).
const XRAY_INVERTED := """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, cull_back, shadows_disabled;
stencil_mode read, compare_not_equal, 1;
uniform vec4 color : source_color = vec4(0.35, 0.85, 1.0, 0.35);
uniform float rim_power = 2.0;
uniform float min_gap = 0.3;
void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(v);
	POSITION = PROJECTION_MATRIX * vec4(v * max(d - min_gap, 0.05) / d, 1.0);
}
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = color.rgb;
	ALPHA = mix(color.a, 1.0, rim);
}
"""


## Aspetta che la schermata di caricamento sia chiusa, poi un po' di assestamento.
func _loaded() -> void:
	await get_tree().create_timer(2.0, true, false, true).timeout
	while get_tree().root.find_children("LoadingScreen", "", true, false).any(func(l): return l.visible):
		await get_tree().create_timer(0.5, true, false, true).timeout
	await get_tree().create_timer(3.0, true, false, true).timeout


## Mappa di gioco (base o zona): le tre qualità, poi a qualità Media una cosa spenta alla volta.
func _map_steps() -> Array:
	var main := get_tree().current_scene
	var map: Node3D = main.map
	var terrain: Node = map.get_node("Terrain3D")
	var mat: Resource = terrain.material
	var light: Shader = mat.shader_override
	var flat := Shader.new()   # stesso vertex, fragment a colore fisso: dice quanto pesano i pixel del terreno
	flat.code = light.code.replace("void fragment() {\n", "void fragment() {\n\tif (UV.x > -1e9) { ALBEDO = vec3(0.35, 0.4, 0.25); ROUGHNESS = 0.9; } else {\n").strip_edges() + "\n}\n"
	var sun: DirectionalLight3D = map.find_children("*", "DirectionalLight3D", true, false)[0]
	var env: Environment = map.find_children("*", "WorldEnvironment", true, false)[0].environment
	var inst0: int = terrain.get(&"instancer_mode")
	var q0 := Settings.get_quality()
	var vpn := get_viewport()
	var quality := func(q: int, on: bool) -> void:
		Settings.set_quality(q if on else 1)
	var hide := func(nodes: Array, on: bool) -> void:
		for n in nodes:
			n.visible = not on
	var layers := get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible)
	var parts := map.find_children("*", "GPUParticles3D", true, false)
	var edge := [map.get_node("MapEdge")]
	var props := [map.get_node_or_null("Props")].filter(func(n): return n != null)
	if props.is_empty():   # zona: alberi e rocce messi a caso a ogni ingresso, sotto un altro nodo
		props = map.get_children().filter(func(n): return n is Node3D and n.get_child_count() > 20)
	var shadow0 := sun.shadow_enabled
	var hud: Node = main.get_node("Hud")
	var preview: SubViewport = hud._inventory.get_node("%Viewport")
	var preview_msaa := preview.msaa_3d
	print("PERF mappa %s  qualità %d  props %s  particelle %d" % [map.name, q0, props.map(func(n): return n.name), parts.size()])
	Settings.set_quality(1)
	return [
		["alta", func(on): quality.call(2, on), "q_alta"],
		["media", func(on): pass, "q_media"],
		["bassa", func(on): quality.call(0, on), "q_bassa"],
		["media: MSAA spento", func(on): vpn.msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_2X],
		["media: ombre sole spente", func(on): sun.shadow_enabled = shadow0 and not on],
		["media: nebbia spenta", func(on): env.fog_enabled = not on],
		["media: terreno colore fisso", func(on): mat.shader_override = flat if on else light],
		["media: alberi e rocce spenti", func(on): hide.call(props, on)],
		["media: felci spente", func(on): terrain.set(&"instancer_mode", 0 if on else inst0)],
		["media: PG spento", func(on): hide.call([main.get_node("Player")], on)],
		["media: bordo nebbia spento", func(on): hide.call(edge, on)],
		["media: particelle spente", func(on): hide.call(parts, on)],
		["media: UI spenta", func(on): hide.call(layers, on)],
		["media: Zaino aperto", func(on): hud._toggle(hud._inventory, on), "zaino"],
		["media: Zaino, anteprima senza MSAA", func(on): hud._toggle(hud._inventory, on); preview.msaa_3d = Viewport.MSAA_DISABLED if on else preview_msaa],
		["media: Crafting aperto", func(on): hud._toggle(hud._crafting, on), "crafting"],
		["media: Impostazioni aperte", func(on): hud._toggle(hud._settings, on)],
		["media: scala 3D 0.5", func(on): vpn.scaling_3d_scale = 0.5 if on else Settings.get_render_scale()],
		["media (ripetuto)", func(on): pass],
	]


## Mappa del mondo (file user://perf_probe con scritto `world_map`): la apre come se il PG uscisse dal bordo, poi
## misura alle tre distanze della camera e, da lontano (il caso più pesante), spegne una cosa alla volta.
func _world_map_steps() -> Array:
	var main := get_tree().current_scene
	main.get_node("Player").global_position = Vector3(main.map.get_node("MapEdge").exit_at + 1.0, 0, 0)
	main._open_world_map()
	await get_tree().create_timer(4.0, true, false, true).timeout
	var wm: Node3D = main._world_map
	var cam: WorldMapCamera = wm.get_node("Camera")
	var at := func(d: float, f: Vector3, on: bool) -> void:
		if on:
			cam.distance = d
			cam.focus = f
			cam._place(1.0)
	var far := func(on: bool) -> void:
		at.call(cam.max_distance, Vector3.ZERO, on)
	var dio: MeshInstance3D = wm.get_node("Diorama")
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.55, 0.65, 0.35)
	var decor := dio.get_children() + wm.get_node("Places").get_children()
	var sun: DirectionalLight3D = wm.get_node("Sun")
	var vpn := get_viewport()
	var scale0 := vpn.scaling_3d_scale
	print("PERF risoluzione %s  scala 3D %s  decor %d" % [DisplayServer.window_get_size(), scale0, dio.get_child_count()])
	var show_decor := func(on: bool) -> void:
		for n: Node3D in decor:
			n.visible = not on
	return [
		["mappa media", func(on): at.call(30.0, Vector3.ZERO, on), "wm_mid"],
		["mappa vicina", func(on): at.call(cam.min_distance, Vector3(4, 0, -3), on), "wm_near"],
		["mappa lontana", far, "wm_far"],
		["lontana: nuvole spente", func(on): far.call(on); wm.get_node("Clouds").visible = not on],
		["lontana: pini e rocce spenti", func(on): far.call(on); show_decor.call(on)],
		["lontana: terreno semplice", func(on): far.call(on); dio.material_override = plain if on else null],
		["lontana: ombre sole spente", func(on): far.call(on); sun.shadow_enabled = not on],
		["lontana: UI spenta", func(on): far.call(on); wm.get_node("UI").visible = not on],
		["lontana: scala 3D 0.5", func(on): far.call(on); vpn.scaling_3d_scale = 0.5 if on else scale0],
		["mappa lontana (ripetuto)", far],
	]


func _run(vp: RID, steps: Array) -> void:
	print("PERF inizio  schermo %s  renderer %s  driver %s" % [get_viewport().get_visible_rect().size,
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), RenderingServer.get_current_rendering_driver_name()])
	for step in steps:
		step[1].call(true)
		Engine.max_fps = 0   # Settings.set_quality rimette il limite FPS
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


## Scatti (file user://perf_probe con scritto `scatti`): fotogramma più lento dopo aprire/chiudere lo Zaino, dopo il primo
## equipaggiamento di un outfit (zaino aperto e chiuso) e al bordo della base. FPS limitati a 60 come nel gioco.
func _hitches() -> void:
	var main := get_tree().current_scene
	var hud: Node = main.get_node("Hud")
	var player: Node = main.get_node("Player")
	Settings.set_quality(1)
	await _gpu("fermo")
	_cap60()
	await _watch("controllo: fermo", 2.5)
	await _walk()
	await _watch("controllo: fermo", 2.5)
	for i in 3:
		hud._toggle(hud._inventory, true)
		await _watch("apro Zaino %d" % (i + 1), 1.5)
		hud._toggle(hud._inventory, false)
		await _watch("chiudo Zaino %d" % (i + 1), 1.5)
	hud._toggle(hud._crafting, true)
	await _watch("apro Crafting", 1.5)
	hud._toggle(hud._crafting, false)
	await _watch("chiudo Crafting", 1.5)
	for panel: Control in [hud._inventory, hud._crafting, hud._settings, hud._loot]:   # foto dei pannelli spenta
		panel.visibility_changed.disconnect(hud._update_freeze)
	for i in 2:
		hud._toggle(hud._inventory, true)
		await _watch("apro Zaino senza foto %d" % (i + 1), 1.5)
		hud._toggle(hud._inventory, false)
		await _watch("chiudo Zaino senza foto %d" % (i + 1), 1.5)
	for panel: Control in [hud._inventory, hud._crafting, hud._settings, hud._loot]:
		panel.visibility_changed.connect(hud._update_freeze, CONNECT_DEFERRED)
	await _watch("controllo: fermo", 2.5)
	var items: Array = []
	for f in ["wear_coat_runekeeper", "wear_trousers_runekeeper", "wear_boots_runekeeper", "wear_bracers_runekeeper", "wear_helmet_runekeeper"]:
		var it: ItemData = load("res://data/items/wear/%s.tres" % f)
		player.inventory.add_item(it)
		items.append(it)
	hud._toggle(hud._inventory, true)
	await _watch("Zaino aperto", 1.0)
	print("PERF screenshot zaino")
	await _watch("Zaino aperto (foto)", 4.0)
	for it: ItemData in items:
		player.wear_item(it)
		await _watch("indosso %s (Zaino aperto)" % it.id, 1.5)
	hud._toggle(hud._inventory, false)
	await _watch("chiudo Zaino col nuovo outfit", 2.0)
	await _gpu("fermo, con outfit runekeeper")
	_cap60()
	await _walk()
	for it: ItemData in items:
		player.unwear(it.slot)
		player.inventory.remove_item(it)   # la prova non deve restare nel salvataggio
	await _watch("tolgo l'outfit", 1.5)
	var edge: MapEdge = main.map.find_children("*", "MapEdge", true, false)[0]
	var terrain: Node = main.map.get_node("Terrain3D")
	await _gpu("fermo al centro")
	var p := Vector3(26.0, 0.0, 2.0)
	p.y = Ground.height(terrain.data, p) + 0.2
	player.global_position = p
	main.get_node("Camera").snap()
	await _gpu("PG a 26 m (bordo)")
	edge.visible = false
	await _gpu("PG a 26 m, bordo spento")
	edge.visible = true
	print("PERF fine")


func _cap60() -> void:
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)


func _walk() -> void:
	for dir in ["move_right", "move_up", "move_left", "move_down"]:
		Input.action_press(dir)
		await _watch("cammino (%s)" % dir, 2.5)
		Input.action_release(dir)


## Costo GPU medio da fermi, senza limite FPS.
func _gpu(label: String) -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().create_timer(WARMUP, true, false, true).timeout
	var r := await _measure(get_viewport().get_viewport_rid())
	print("PERF %-40s fps %5.1f  gpu %5.1f ms" % [label, 1000.0 / r.x, r.y])


## Per `seconds` secondi: fotogramma più lento, quanti oltre 20 ms, pipeline preparate al volo.
func _watch(label: String, seconds: float) -> void:
	var pipes := func() -> int:
		return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) \
				+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)
	var p0: int = pipes.call()
	var worst := 0.0
	var slow := 0
	var last := Time.get_ticks_usec()
	var t0 := last
	while Time.get_ticks_usec() - t0 < seconds * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		worst = maxf(worst, ms)
		if ms > 20.0:
			slow += 1
	print("PERF %-40s peggiore %6.1f ms  oltre 20 ms: %2d  pipeline +%d" % [label, worst, slow, pipes.call() - p0])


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
