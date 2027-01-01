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
	var what := FileAccess.get_file_as_string("user://perf_probe").strip_edges()
	if what.begins_with("barrow") or what.begins_with("moments"):
		SaveGame.enabled = false   # un PG nuovo, sempre lo stesso: la partita che c'è sul telefono non si legge e non si tocca
	else:
		SaveGame._use_copy()       # la partita vera, ma su una copia: le prove non la cambiano
	# Si misura solo a gioco iniziato: prima la schermata di caricamento riscalda gli shader e la GPU va lenta apposta.
	await _loaded()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # col vsync i tempi si agganciano a 16,7/33,3/50 ms
	Engine.max_fps = 0   # senza limite FPS: si misura il costo vero
	if what.begins_with("barrow"):
		await _barrows(vp, what.split(" ", false))
		return
	if what.begins_with("moments"):
		await _moments(what.get_slice(" ", 1))
		return
	if what.begins_with("giro"):
		await _tour(vp, what.split(" ", false).slice(1))
		return
	if what.begins_with("prove"):      # prove scritte sul momento e mandate con adb: `func run(probe: Node, vp: RID, words)`, senza rifare l'APK
		var tests := GDScript.new()
		tests.source_code = FileAccess.get_file_as_string("user://perf_probe_tests.gd")
		tests.reload()
		await tests.new().run(self, vp, what.split(" ", false).slice(1))
		print("PERF fine")
		return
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
	var after := func(on: bool) -> void:   # il banco disegnato dopo il terreno: quanto risparmia venire prima
		for bank: MeshInstance3D in edge.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D):
			bank.material_override.render_priority = 1 if on else -1
	var p := Vector3(26.0, 0.0, 2.0)
	p.y = Ground.height(terrain.data, p) + 0.2
	player.global_position = p
	main.get_node("Camera").snap()
	Settings.set_quality(1)
	return [
		["bordo, nebbia di oggi", func(on): pass, "nb_oggi"],
		["bordo, banco dopo il terreno", after],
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
	flat.code = light.code.replace("void fragment() {\n", "void fragment() {\n\tif (UV.x > -1e9) { ALBEDO = vec3(0.35, 0.4, 0.25); ROUGHNESS = 0.9; EMISSION = ALBEDO * ambient_now; } else {\n").strip_edges() + "\n}\n"
	var sun: DirectionalLight3D = map.find_children("*", "DirectionalLight3D", true, false)[0]
	var env: Environment = map.find_children("*", "WorldEnvironment", true, false)[0].environment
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
	return _land_steps(main) + [
		["alta", func(on): quality.call(2, on), "q_alta"],
		["media", func(on): pass, "q_media"],
		["bassa", func(on): quality.call(0, on), "q_bassa"],
		["media: MSAA spento", func(on): vpn.msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_2X],
		["media: ombre sole spente", func(on): sun.shadow_enabled = shadow0 and not on],
		["media: nebbia spenta", func(on): env.fog_enabled = not on],
		["media: terreno colore fisso", func(on): mat.shader_override = flat if on else light],
		["media: alberi e rocce spenti", func(on): hide.call(props, on)],
		["media: felci spente", func(on): hide.call([map.get_node(^"TerrainPlants")], on)],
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


## In più, solo in una terra (non nella base): pioggia, temporale, nemici, un viandante accanto. Il branco aspetta e i colpi non fanno male.
func _land_steps(main: Node) -> Array:
	var map: Node3D = main.map
	if map.persistent:
		return []
	var player: Node3D = main.get_node("Player")
	player.health.invulnerable = true
	if map.has_node("Hunt"):                 # alle prime visite non c'è
		map.get_node("Hunt").hold_off(3600.0)
	var sky: Node = get_tree().get_first_node_in_group(&"ambience")
	var fair: Resource = sky._to
	var weather := func(called: String, on: bool) -> void:
		sky.set_atmosphere(load("res://data/world/light/%s.tres" % called) if on else fair)
	var guest: Array[Node] = []
	var wanderer := func(on: bool) -> void:
		if on:
			guest.append(_wanderer(main))
		else:
			guest.pop_back().queue_free()
	var warned: Array[Node] = []
	var warnings := func(on: bool) -> void:  # lo schermo peggiore: due cerchi da capo, una carica e un ventaglio insieme (docs/optimization.md → «Avvisi a terra»)
		while not on and not warned.is_empty():
			warned.pop_back().queue_free()
		if on:
			var telegraph: GDScript = load("res://game/systems/combat/telegraph.gd")
			var at := player.global_position
			warned.append(telegraph.circle(map, at, 3.5, 3600.0))
			warned.append(telegraph.circle(map, at + Vector3(4.0, 0.0, 1.0), 3.0, 3600.0))
			warned.append(telegraph.line(map, at + Vector3(-4.0, 0.0, -3.0), Vector3.BACK, 7.0, 1.6, 3600.0))
			warned.append(telegraph.cone(map, at + Vector3(0.0, 0.0, -5.0), Vector3.BACK, 5.0, 90.0, 3600.0))
	return [
		["media: pioggia", func(on): weather.call("rain", on), "pioggia"],
		["media: temporale", func(on): weather.call("storm", on), "temporale"],
		["media: nemici spenti", func(on): map.get_node("Props/Enemies").visible = not on],
		["media: un viandante accanto", wanderer, "viandante"],
		["media: quattro avvisi a terra", warnings, "avvisi"],
	]


func _wanderer(main: Node) -> Node:
	return Seasons.wanderers.add(main.map.get_node("Props"), main.place, false, main.get_node("Player").global_position + Vector3(2.5, 0.0, 0.0))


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
	var places := wm.get_node("Places")
	var vpn := get_viewport()
	var scale0 := vpn.scaling_3d_scale
	print("PERF risoluzione %s  scala 3D %s  nel plastico %d nodi" % [DisplayServer.window_get_size(), scale0, dio.get_child_count()])
	return [
		["mappa media", func(on): at.call(30.0, Vector3.ZERO, on), "wm_mid"],
		["mappa vicina", func(on): at.call(cam.min_distance, Vector3(4, 0, -3), on), "wm_near"],
		["mappa lontana", far, "wm_far"],
		["lontana: mare di nebbia spento", func(on): far.call(on); dio.get_node("Sea").visible = not on],
		["lontana: boschi spenti", func(on): far.call(on); dio.get_node("Trees").visible = not on],
		["lontana: modellini spenti", func(on): far.call(on); places.visible = not on],
		["lontana: terreno semplice", func(on): far.call(on); dio.material_override = plain if on else null],
		["lontana: UI spenta", func(on): far.call(on); wm.get_node("UI").visible = not on],
		["lontana: scala 3D 0.5", func(on): far.call(on); vpn.scaling_3d_scale = 0.5 if on else scale0],
		["mappa lontana (ripetuto)", far],
	]


func _run(vp: RID, steps: Array) -> void:
	print("PERF inizio  schermo %s  renderer %s  driver %s" % [get_viewport().get_visible_rect().size,
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), RenderingServer.get_current_rendering_driver_name()])
	for step in steps:
		await _step(vp, step)
	print("PERF fine")


## Una prova: nome, cosa cambia (true = applica, false = rimette), e se vuole il nome del suo screenshot.
func _step(vp: RID, step: Array, warmup := WARMUP, seconds := MEASURE) -> void:
	step[1].call(true)
	Engine.max_fps = 0   # Settings.set_quality rimette il limite FPS
	await _wait(warmup)
	var r := await _measure(vp, seconds)
	print("PERF %-34s fps %5.1f  frame %6.1f ms  gpu %6.1f ms  cpu %5.1f ms  logica %5.1f ms  draw %d  prim %dk" % [step[0], 1000.0 / r.x, r.x, r.y, r.z, r.w,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	if step.size() > 2:
		print("PERF screenshot ", step[2])   # niente limite più basso mentre aspetta: il telefono rallenterebbe la GPU anche dopo
		await _wait(4.0)
	step[1].call(false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


# --- il giro delle zone ------------------------------------------------------------------------------------------------------------

const TOUR := ["base", "pine_forest", "stone_field", "dark_wood", "rock_gorge", "dead_forest", "iron_peaks"]
const TOUR_SEED := 7                   ## lo stesso di `-- --seed=7` (ZoneProps): ogni giro trova le terre uguali


## Il giro (file user://perf_probe con scritto `giro`, o `giro base dark_wood:rain`): ogni zona sempre uguale, da fermi in tre punti, alla
## qualità salvata. Di ogni punto: costo vero senza limiti, quanto costa ogni passaggio della GPU (serve `--gpu-profile`) e come si vede
## al limite di 60 FPS. Un cielo dopo i due punti (data/world/light/); senza, coperto.
func _tour(vp: RID, words: PackedStringArray) -> void:
	print("PERF inizio  schermo %s  scala 3D %.2f  qualità %d  driver %s" % [DisplayServer.window_get_size(), Settings.get_render_scale(),
		Settings.get_quality(), RenderingServer.get_current_rendering_driver_name()])
	_start_gauge()
	for word: String in words if not words.is_empty() else PackedStringArray(TOUR):
		var land := word.get_slice(":", 0)
		var sky := word.get_slice(":", 1) if ":" in word else "overcast"
		var main := get_tree().current_scene
		if main.place.id != "place_" + land:
			main._show_world_map(false)
			await _wait(1.5)
			var where: PlaceData = load("res://data/places/place_%s.tres" % land)
			Saga.tallies["place:place_%s" % land] = 9   # terra già visitata: nemici come nella partita avviata
			seed(TOUR_SEED)
			main._on_place_entered(where)
			await _loaded()
		var map: Node3D = main.map
		main.get_node("Player").shield(0.0)
		main.get_node("Player").health.invulnerable = true
		if map.has_node(^"Hunt"):
			map.get_node(^"Hunt").hold_off(3600.0)
		for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):   # fermi dove sono nati: ogni giro inquadra le stesse cose
			enemy.set_physics_process(false)
		get_tree().get_first_node_in_group(&"ambience").set_atmosphere(load("res://data/world/light/%s.tres" % sky))
		var spots := _spots(map)
		for spot: String in spots:
			var at: Vector3 = spots[spot]
			at.y = Ground.height(map.terrain.data, at)
			_put(at)
			await _cost(vp, "%s %s" % [word, spot], "%s_%s" % [word.replace(":", "_"), spot])
	print("PERF fine")


## Dove ci si ferma: all'arrivo (accanto alla nebbia ai bordi), al centro, davanti al luogo unico; nella base recinto e bordo.
func _spots(map: Node3D) -> Dictionary[String, Vector3]:
	if map.persistent:
		return {"recinto": map.spawn_point.global_position, "bordo": Vector3(26.0, 0.0, 2.0)}
	var out: Dictionary[String, Vector3] = {"arrivo": map.spawn_point.global_position, "centro": Vector3.ZERO}
	var marks := map.get_node_or_null(^"Props/Landmarks")
	if marks and marks.get_child_count() > 0:
		var mark: Node3D = marks.get_child(0)
		out["luogo"] = mark.global_position + (map.spawn_point.global_position - mark.global_position).normalized() * (float(mark.get_meta(&"radius", 1.5)) + 2.0)
	return out


func _cost(vp: RID, label: String, shot := "") -> void:
	_cap60()   # prima come si gioca: è lì che il telefono sceglie quanto far correre la GPU (il «peso» lo dice)
	await _wait(3.0)
	_passes.clear()
	var held := await _measure(vp, 5.0)
	var weight := _weight()
	print("PERF %-24s a 60: fps %5.1f  gpu %5.1f ms  peso %.2f  cpu %4.1f ms  logica %4.1f ms  draw %d  prim %dk" % [label, 1000.0 / held.x, held.y, weight, held.z, held.w,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	if not _passes.is_empty():
		var names := _passes.keys().filter(func(pass_name: String) -> bool: return _passes[pass_name] / _passed >= 0.03)
		print("PERF passi %-22s " % label + " | ".join(names.map(func(pass_name: String) -> String: return "%s %.2f" % [pass_name, _passes[pass_name] / _passed])))
	await _watch("%s, a 60" % label, 5.0)
	if shot:   # si resta a 60: con un limite più basso il telefono rallenta la GPU, e ce la tiene anche nelle misure dopo
		print("PERF screenshot ", shot)
		await _wait(3.0)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(1.5)
	var free := await _measure(vp, 4.0)
	print("PERF %-24s senza limite: fps %5.1f  gpu %5.1f ms  peso %.2f" % [label, 1000.0 / free.x, free.y, _weight()])


# Un disegno sempre uguale a ogni fotogramma, fuori dallo schermo: quanto ci mette (il «peso») dice a che velocità va la GPU in quel
# momento. Il telefono la alza e la abbassa da solo, e senza saperlo due misure non si confrontano. Sul telefono di prova: 0,65 ms = piena.
const GAUGE := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
void fragment() {
	vec3 v = vec3(UV, 0.5);
	for (int i = 0; i < 24; i++) { v = fract(v * 1.37 + v.yzx * 0.71); }
	COLOR = vec4(v, 1.0);
}
"""
var _gauge: RID
var _weights: Array[float] = []


func _start_gauge() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(512, 512)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = Vector2(512, 512)
	rect.material = ShaderMaterial.new()
	rect.material.shader = Shader.new()
	rect.material.shader.code = GAUGE
	view.add_child(rect)
	add_child(view)
	_gauge = view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_gauge, true)


## Mediana del peso nell'ultima misura.
func _weight() -> float:
	_weights.sort()
	return _weights[_weights.size() / 2] if _weights else 0.0


var _passes := {}                      ## passaggio della GPU → ms in tutto
var _passed := 0                       ## fotogrammi contati
var _last_frame := 0


## I tempi della GPU passaggio per passaggio, dell'ultimo fotogramma finito. Li raccoglie Godot, avviato con `--gpu-profile`.
func _note_passes() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or rd.get_captured_timestamps_count() < 3 or rd.get_captured_timestamps_frame() == _last_frame:
		return
	_last_frame = rd.get_captured_timestamps_frame()
	if _passes.is_empty():
		_passed = 0
	_passed += 1
	for i in rd.get_captured_timestamps_count() - 1:
		var called := rd.get_captured_timestamp_name(i).trim_prefix("> ")
		_passes[called] = _passes.get(called, 0.0) + (rd.get_captured_timestamp_gpu_time(i + 1) - rd.get_captured_timestamp_gpu_time(i)) / 1e6


# --- tumuli e cripte ---------------------------------------------------------------------------------------------------------------

const DESCENT := 8                     ## la discesa: sempre le stesse stanze, quelle delle foto (barrow_shot.gd --seed=8)


## Tumuli e cripte (docs/optimization.md → «Tumuli sul telefono»), con un PG nuovo che non si salva. Nel file user://perf_probe:
## `barrow smith dark_wood` = di ogni luogo (una terra = la sua cripta) il caricamento come lo vede il giocatore, poi il costo vero di
## ogni stanza; `barrow_off smith foundry hall` = in quelle stanze, una cosa spenta alla volta; `barrow_play smith` = al limite di FPS
## del gioco, i momenti che possono scattare. Le classi dei tumuli qui non si nominano: questo script si carica all'avvio del gioco.
func _barrows(vp: RID, words: PackedStringArray) -> void:
	print("PERF inizio  schermo %s  scala 3D %.2f  driver %s" % [DisplayServer.window_get_size(), Settings.get_render_scale(),
		RenderingServer.get_current_rendering_driver_name()])
	var player: Node = get_tree().current_scene.get_node("Player")
	player.inventory.grow_to(30)
	for path: String in ["weapons/weapon_sword_steel", "wear/wear_helmet_hunter", "wear/wear_coat_hunter", "wear/wear_bracers_hunter",
			"wear/wear_trousers_hunter", "wear/wear_boots_hunter"]:
		var item: ItemData = load("res://data/items/%s.tres" % path)
		player.inventory.add_item(item)
		if path.begins_with("wear"):
			player.wear_item(item)
		else:
			player.hold_item(item)
	for place in words.slice(1, 2 if words[0] == "barrow_off" else words.size()):
		var map := await _descend(place)
		if words[0] == "barrow_play":
			await _play(map)
			continue
		for i in map.rooms.size():
			var called := _called(map.rooms[i])
			if words[0] == "barrow":
				await _stand(map, i)
				await _step(vp, ["%s: %s" % [place, called], func(_on: bool) -> void: pass, "%s_%s" % [place, called]], 1.0, 3.0)
			elif called in words:
				await _stand(map, i)
				for step in _room_steps(map, map.rooms[i]):
					await _step(vp, step, 1.5, 4.0)
	print("PERF fine")


## Ci si va dalla mappa del mondo, come il giocatore; in una terra si scende nella sua cripta.
func _descend(place: String) -> Node3D:
	var main := get_tree().current_scene
	var player: Node = main.get_node("Player")
	var barrow := "res://data/places/place_barrow_%s.tres" % place
	var is_barrow := ResourceLoader.exists(barrow)
	load("res://game/world/barrow/barrow.gd").next_seed = DESCENT
	load("res://game/world/crypt/crypt_log.gd").always = true
	main._show_world_map(false)
	await _wait(1.5)
	main._world_map.place_entered.emit(load(barrow if is_barrow else "res://data/places/place_%s.tres" % place))
	await _covered("%s, caricamento" % place)
	var map: Node3D = main.map
	if not is_barrow:
		var stairs: Node = map.find_children("*", "CryptEntrance", true, false)[0]
		stairs.go_down(player)
		await _covered("%s, giù nella cripta" % place)
		map = stairs.crypt
	map._omen.set_process(false)           # i segni del re arrivano quando vogliono: solo quelli chiesti (`_play`)
	player.shield(0.0)
	player.health.invulnerable = true
	return map


## Da quando si chiede a quando la schermata di caricamento si toglie: quanto dura, e per quanto al più la barra resta ferma.
func _covered(label: String) -> void:
	var screen: CanvasLayer = get_tree().current_scene.get_node("LoadingScreen")
	var begun := Time.get_ticks_usec()
	var last := begun
	var stuck := 0
	var up := false
	while not up or screen.visible:
		await get_tree().process_frame
		up = up or screen.visible
		stuck = maxi(stuck, Time.get_ticks_usec() - last)
		last = Time.get_ticks_usec()
	print("PERF %-40s %4.1f s  barra ferma al più %4d ms" % [label, (last - begun) / 1e6, stuck / 1000])
	await _wait(1.0)


func _called(room: Node3D) -> String:
	if room.scene_file_path:
		return room.scene_file_path.get_file().get_basename().trim_prefix("room_")
	return "hub" if room.is_hub() else "hall"


## Il PG in mezzo alla stanza `i` com'è quando ci si combatte: porte aperte fin lì, fuochi presi, canale pieno, re in piedi. Nessuno attacca.
func _stand(map: Node3D, i: int) -> void:
	var room: Node3D = map.rooms[i]
	for k in i:
		if map.doors[k]:
			map.doors[k].open(true)
	map.here = i
	map._show_rooms()
	for enemy: Node in room.enemies:
		enemy.set_physics_process(false)
	if room == map.hall:
		_put(room.to_global(room.CENTER + Vector3(0.0, 0.0, 3.5)))
		await _wait(9.0)
		room.king.set_physics_process(false)
	else:
		room.set_physics_process(false)      # il morto della cripta resta nella bara
		_put(room.to_global(_open_spot(room)))
	while map.rooms.any(func(other: Node3D) -> bool: return other.visible and other.awake < other.FULL):
		await get_tree().process_frame
	var forge: Node = room.get_node_or_null(^"Forge")
	while forge and forge._calm == 0.0:
		await get_tree().process_frame


func _put(where: Vector3) -> void:
	var main := get_tree().current_scene
	main.get_node("Player").global_position = where + Vector3.UP * 0.1
	main.get_node("Camera").snap()


## La casella libera più vicina a un punto un po' a sud del centro: davanti si vede la stanza.
func _open_spot(room: Node3D) -> Vector3:
	var free: Array = room.cells.keys().filter(func(cell: Vector2i) -> bool: return room.cells[cell] == ".")
	var rows: Array = room.cells.keys().map(func(cell: Vector2i) -> int: return cell.y)
	var want := Vector2(0.0, (rows.min() * 2.0 + rows.max() * 3.0) / 5.0)
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a).distance_to(want) < Vector2(b).distance_to(want))
	return room.at(free[0])


## In una stanza: qualità, poi una cosa spenta alla volta.
func _room_steps(map: Node3D, room: Node3D) -> Array:
	var main := get_tree().current_scene
	var vpn := get_viewport()
	var name := _called(room)
	var kit: GDScript = load("res://game/world/barrow/barrow_kit.gd")
	var stone: Array = kit.lit().filter(func(m: ShaderMaterial) -> bool: return "barrow_lit.gdshaderinc" in m.shader.code)
	var real := stone.map(func(m: ShaderMaterial) -> Shader: return m.shader)
	var variant := func(word: String) -> Array:         # gli stessi shader con una parola in più (barrow_lit → «per la sonda»)
		return real.map(func(shader: Shader) -> Shader:
			var other := Shader.new()
			other.code = shader.code.replace("#include \"", "#define %s\n#include \"%s/" % [word, shader.resource_path.get_base_dir()])
			return other)
	var plain: Array = variant.call("PLAIN")            # stessi vertici, un colore solo: quanto pesano i pixel della pietra
	var whole: Array = variant.call("WHOLE")            # senza `discard`: quanto costa non sapere prima quali pixel restano
	var dressed := func(shaders: Array, on: bool) -> void:
		for i in stone.size():
			stone[i].shader = shaders[i] if on else real[i]
	var again := func() -> void: map._light._draw_fires([room] as Array[BarrowRoom])
	var redraw := func(on: bool) -> void:
		if on:
			get_tree().process_frame.connect(again)
		elif get_tree().process_frame.is_connected(again):
			get_tree().process_frame.disconnect(again)
	var hide := func(nodes: Array, on: bool) -> void:
		for node in nodes:
			node.visible = not on
	var env: Environment = map.get_node("Ambience/WorldEnvironment").environment
	var tuned := env.adjustment_enabled
	var air := room.find_children("*", "MultiMeshInstance3D", true, false)
	var melts := room.find_children("Melt", "MeshInstance3D", true, false)
	var moving := room.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n.visible and n.name != &"Melt" and not n.material_override in [kit.STONE, kit.GROUND])
	var bodies: Array = [main.get_node("Player")] + room.enemies + ([room.king] if room == map.hall else [])
	var lamps := map.find_children("*", "OmniLight3D", true, false).filter(func(l: Node) -> bool: return l.visible)
	var layers := get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(l: Node) -> bool: return l.visible)
	return [
		[name + ": alta", func(_on: bool) -> void: pass, name + "_alta"],
		[name + ": bassa", func(on: bool) -> void: Settings.set_quality(0 if on else 2), name + "_bassa"],
		[name + ": MSAA spento", func(on: bool) -> void: vpn.msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_2X],
		[name + ": FXAA acceso", func(on: bool) -> void: vpn.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if on else Viewport.SCREEN_SPACE_AA_DISABLED],
		[name + ": scala 3D 0.5", func(on: bool) -> void: vpn.scaling_3d_scale = 0.5 if on else Settings.get_render_scale()],
		[name + ": pietra a colore fisso", func(on: bool) -> void: dressed.call(plain, on)],
		[name + ": pietra senza discard", func(on: bool) -> void: dressed.call(whole, on)],
		[name + ": luce ridisegnata sempre", redraw],
		[name + ": aria spenta", func(on: bool) -> void: hide.call(air, on)],
		[name + ": metallo o pozze spenti", func(on: bool) -> void: hide.call(melts, on)],
		[name + ": solo pietra e aria", func(on: bool) -> void: hide.call(moving, on)],
		[name + ": PG e nemici spenti", func(on: bool) -> void: hide.call(bodies, on)],
		[name + ": luci vere spente", func(on: bool) -> void: hide.call(lamps, on)],
		[name + ": regolazioni colore spente", func(on: bool) -> void: env.adjustment_enabled = tuned and not on],
		[name + ": UI spenta", func(on: bool) -> void: hide.call(layers, on)],
		[name + ": alta (ripetuto)", func(_on: bool) -> void: pass],
	]


## Una discesa al limite di FPS del gioco: camminare, ogni porta che si apre, il segno del re, gli scontri, il re che si alza.
func _play(map: Node3D) -> void:
	var player: Node = get_tree().current_scene.get_node("Player")
	_cap60()
	await _watch("fermo all'ingresso", 2.0)
	await _walk()
	for i in map.rooms.size() - 1:
		var next: Node3D = map.rooms[i + 1]
		var called := _called(next)
		var door: Node3D = map.doors[i] if map.doors[i] else map.ring_door
		_put(door.global_position + door.global_basis.z * 1.9)
		await _watch("davanti alla porta di %s" % called, 1.5)
		if map.doors[i]:
			door.unbar()
			await _wait(1.3)
			door.open()
			await _watch("si apre la porta di %s" % called, 3.0)
		else:
			door._solve()
			await _watch("si apre la porta di %s" % called, 6.0)
		if next == map.hall:
			_put(next.to_global(next.CENTER + Vector3(0.0, 0.0, 3.5)))
			await _watch("il re si alza", 9.0)
			await _fight(player, [next.king], "il re")
			return
		_put(next.to_global(_open_spot(next)))
		await _watch("dentro %s" % called, 2.0)
		if i == 0:
			map._omen._still = 1.0
			map._omen.give(player)
			await _watch("segno del re", 4.0)
		if not next.enemies.is_empty():
			await _fight(player, next.enemies, called)


func _fight(player: Node, foes: Array, called: String) -> void:
	player.attacking = true
	await _watch("scontro: %s (%d)" % [called, foes.size()], 7.0)
	player.attacking = false
	for enemy: Variant in foes:
		if is_instance_valid(enemy) and enemy.health.is_alive():
			enemy.health.damage(1e6, player.global_position, player)
	await _watch("cadono: %s" % called, 3.0)


# ------------------------------------------------------------------------------------------------------------------------------------

## Fuori dai tumuli, i momenti che possono scattare: al limite di FPS del gioco, con un PG nuovo che non si salva (file user://perf_probe
## con scritto `moments dark_wood`). Pannelli pesanti, i tumuli toccati sulla mappa del mondo, pioggia, lampi, un viandante, il branco.
func _moments(land: String) -> void:
	var main := get_tree().current_scene
	var hud: Node = main.get_node("Hud")
	_cap60()
	await _watch("controllo: fermo", 2.5)
	for panel: StringName in [&"HearthPanel", &"SagaPanel", &"HeroPanel"]:
		for i in 2:
			hud.open_panel(panel)
			await _watch("apro %s %d" % [panel, i + 1], 1.5)
			hud.close_panels()
			await _watch("chiudo %s %d" % [panel, i + 1], 1.0)
	main._show_world_map(false)
	await _watch("si apre la mappa del mondo", 4.0)
	for tomb: Node in main._world_map.find_children("*", "WorldPlace", true, false):
		if tomb.place and tomb.place.kind == PlaceData.Kind.BARROW:
			main._world_map._select(tomb)
			await _watch("tocco %s" % tomb.place.title, 1.5)
	Saga.tallies["place:place_%s" % land] = 9   # terra già visitata: alle prime visite il branco non c'è
	main._world_map.place_entered.emit(load("res://data/places/place_%s.tres" % land))
	await _covered("%s, caricamento" % land)
	_cap60()                               # entrando torna il limite delle impostazioni
	main.get_node("Player").health.invulnerable = true
	await _watch("fermo", 2.5)
	await _walk()
	var sky: Node = get_tree().get_first_node_in_group(&"ambience")
	for weather: String in ["rain", "storm"]:
		sky.set_atmosphere(load("res://data/world/light/%s.tres" % weather), 4.0)
		await _watch("arriva: %s" % weather, 12.0)
	_wanderer(main)
	await _watch("compare un viandante", 4.0)
	main.map.get_node("Hunt").hurry(5.0)
	await _watch("arriva il branco", 20.0)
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
	for f in ["wear_coat_jarl", "wear_trousers_jarl", "wear_boots_jarl", "wear_bracers_jarl", "wear_helmet_jarl"]:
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
	await _gpu("fermo, con outfit jarl")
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


## Per `seconds` secondi: fotogramma più lento, quanti oltre 20 ms, pipeline preparate al volo. Quelle di sottofondo non fermano il gioco:
## sono la versione più veloce di un materiale che si disegna già.
func _watch(label: String, seconds: float) -> void:
	var pipes := func(kinds: Array) -> int:
		return kinds.reduce(func(sum: int, kind: int) -> int: return sum + RenderingServer.get_rendering_info(kind), 0)
	var stops := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS]
	var behind := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]
	var p0: int = pipes.call(stops)
	var b0: int = pipes.call(behind)
	var worst := 0.0
	var slow := 0
	var all := 0
	var last := Time.get_ticks_usec()
	var t0 := last
	while Time.get_ticks_usec() - t0 < seconds * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		worst = maxf(worst, ms)
		all += 1
		if ms > 20.0:
			slow += 1
	print("PERF %-40s fps %5.1f  peggiore %6.1f ms  oltre 20 ms: %2d su %d  pipeline +%d (di sottofondo +%d)" % [
		label, all * 1e6 / (last - t0), worst, slow, all, pipes.call(stops) - p0, pipes.call(behind) - b0])


## Valore originale di una proprietà (salvato alla prima lettura, prima di cambiarla).
func _orig(obj: Object, prop: String) -> Variant:
	return _saved[[obj, prop]]


## Medie in ms: x fotogramma, y GPU, z CPU per mandare il disegno, w script e fisica (dall'inizio del giro a quando si disegna).
func _measure(vp: RID, seconds := MEASURE) -> Vector4:
	_weights.clear()
	var n := 0
	var gpu := 0.0
	var cpu := 0.0
	var logic := [0, 0]                      # µs in tutto, inizio di questo giro
	var begin := func() -> void:
		if logic[1] == 0:
			logic[1] = Time.get_ticks_usec()
	var draw := func() -> void:
		if logic[1] > 0:
			logic[0] += Time.get_ticks_usec() - logic[1]
			logic[1] = 0
	get_tree().physics_frame.connect(begin)
	get_tree().process_frame.connect(begin)
	RenderingServer.frame_pre_draw.connect(draw)
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < seconds * 1e6:
		await get_tree().process_frame
		n += 1
		_note_passes()
		if _gauge:
			_weights.append(RenderingServer.viewport_get_measured_render_time_gpu(_gauge))
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	var frame := (Time.get_ticks_usec() - t0) / 1000.0 / n
	get_tree().physics_frame.disconnect(begin)
	get_tree().process_frame.disconnect(begin)
	RenderingServer.frame_pre_draw.disconnect(draw)
	return Vector4(frame, gpu / n, cpu / n, logic[0] / 1000.0 / n)
