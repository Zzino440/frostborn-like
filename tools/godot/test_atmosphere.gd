extends SceneTree
## Prova headless delle atmosfere (docs/world.md → «Atmosfere»): la dissolvenza passa per valori intermedi e arriva, le impostazioni
## toccate a metà non la fanno saltare, l'assalto raffredda e torna, il tumulo resta com'era, la scelta del giorno non cambia tornando.
## Uso: timeout 60 godot --headless --path . --script tools/godot/test_atmosphere.gd

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


## La neve si ammucchia contro le rocce e manca sotto le chiome, e un albero già tolto non lascia segni.
func _snow() -> void:
	var map = load("res://game/world/base/base.tscn").instantiate()
	root.add_child(map)
	await process_frame
	var data: Terrain3DData = map.terrain.data
	var firs: Array[Node] = map.find_children("*", "StaticBody3D", true, false).filter(func(b: Node) -> bool: return b.scene_file_path.ends_with("tree_fir.tscn"))
	var rocks: Array[Node] = map.find_children("Rock*", "StaticBody3D", true, false)
	var gone: Node3D = firs.pop_back()
	var stood := gone.global_position
	gone.queue_free()
	map.lay_snow()
	var under := 0.0
	var against := 0.0
	for fir: Node3D in firs:
		var bare := 1.0                    # il punto più spoglio attorno: dall'altro lato può esserci il cumulo di una roccia
		for i in 8:
			bare = minf(bare, data.get_roughness(fir.global_position + Vector3(1.4, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 8.0)))
		under += bare / firs.size()
		against += data.get_roughness(fir.global_position) / firs.size()
	var beside := 0.0
	for rock: Node3D in rocks:
		beside += data.get_roughness(rock.global_position + Vector3(1.2, 0.0, 0.4)) / rocks.size()
	_check(under < 0.4 and against > under + 0.1, "sotto gli abeti poca neve (%.2f), ammucchiata contro il tronco (%.2f)" % [under, against])
	_check(beside > 0.6, "contro le rocce un cumulo (%.2f)" % beside)
	_check(data.get_roughness(stood) > 0.4, "un albero già tagliato non lascia il cerchio spoglio (%.2f)" % data.get_roughness(stood))
	var cut := 0.0
	for along in range(-34, 35):   # confini fra le regioni del terreno: due valori diversi fanno un taglio dritto
		cut = maxf(cut, absf(data.get_color(Vector3(-1, 0, along)).g - data.get_color(Vector3(0, 0, along)).g))
		cut = maxf(cut, absf(data.get_color(Vector3(along, 0, -1)).g - data.get_color(Vector3(along, 0, 0)).g))
	_check(cut < 0.02, "nessun taglio fra le regioni del terreno (%.3f)" % cut)
	map.free()


## La pioggia: gocce e suono solo dove piove, lampi solo col temporale, e i funghi sono di più.
func _rain(ambience: Node3D, day: Resource) -> void:
	var sounds = load("res://game/systems/audio/ambience_player.gd").new()
	root.add_child(sounds)
	var wind: Node = ambience.get_node("Wind")
	ambience.set_atmosphere(day)
	_check(wind.rainfall == 0.0 and not wind.find_child("Rain", true, false) and sounds._rain == null, "col sereno niente pioggia, nemmeno pronta")
	ambience.set_atmosphere(load("res://data/world/light/rain.tres"))
	var drops: Node3D = wind.find_child("Rain", true, false)
	_check(drops and drops.visible and sounds._rain.playing and ambience._lightning == null, "piove: gocce, suono, niente lampi")
	ambience.set_atmosphere(load("res://data/world/light/storm.tres"))
	var env: Environment = ambience.get_node("WorldEnvironment").environment
	var dark := env.ambient_light_energy
	ambience._lightning.strike(0.0)
	var peak := dark
	for i in 60:
		await process_frame
		peak = maxf(peak, env.ambient_light_energy)
	_check(peak > dark + 0.8 and is_equal_approx(env.ambient_light_energy, dark), "un lampo schiarisce e finisce (%.2f → %.2f)" % [dark, peak])
	ambience.set_atmosphere(day)
	_check(not drops.visible and wind.rainfall == 0.0, "smette")
	var seasons = root.get_node("Seasons")
	var pine = load("res://data/places/place_pine_forest.tres")
	var wet := -1
	var dry := -1
	for d in range(12, 400):
		seasons.days = d
		if not seasons.is_winter():
			if seasons.atmosphere_at(pine).rainfall > 0.0: wet = d
			else: dry = d
	var many := []
	for d in [dry, wet]:
		seasons.days = d
		var zone = load("res://game/world/zones/pine_forest/pine_forest.tscn").instantiate()
		var props = zone.find_children("*", "ZoneProps", true, false)[0]
		seasons._dress_zone(props, pine)
		for i in props.extra_pickups.size():
			if props.extra_pickups[i].resource_path.contains("mushroom"):
				many.append(props.extra_pickup_counts[i])
		zone.free()
	_check(many.size() == 2 and many[1].x > many[0].x and many[1].y > many[0].y, "quando piove più funghi (%s)" % [many])
	sounds.free()


func _run() -> void:
	root.get_node("SaveGame").enabled = false
	var day = load("res://data/world/light/overcast.tres")
	var night = load("res://data/world/light/night.tres")
	var ambience = load("res://game/world/ambience/ambience.tscn").instantiate()
	root.add_child(ambience)
	var sun: DirectionalLight3D = ambience.get_node("Sun")
	var env: Environment = ambience.get_node("WorldEnvironment").environment
	_check(is_equal_approx(sun.light_energy, day.sun_energy), "all'inizio è coperto")
	var yaw := sun.rotation.y
	ambience.set_atmosphere(night, 2.0)
	for i in 60:
		await process_frame
	var mid := sun.light_energy
	_check(mid < day.sun_energy - 0.05 and mid > night.sun_energy + 0.05, "a metà dissolvenza sta nel mezzo (%.2f)" % mid)
	root.get_node("Settings").changed.emit()
	_check(absf(sun.light_energy - mid) < 0.05, "un'impostazione cambiata a metà non la fa saltare")
	for i in 90:
		await process_frame
	_check(is_equal_approx(sun.light_energy, night.sun_energy) and env.ambient_light_color.is_equal_approx(night.ambient_color), "arriva alla notte")
	_check(is_equal_approx(sun.rotation.y, yaw), "le ombre non girano")
	ambience.chill = 1.0
	_check(sun.light_energy < night.sun_energy, "l'assalto abbassa il sole")
	ambience.set_atmosphere(day)
	ambience.chill = 0.0
	_check(is_equal_approx(sun.light_energy, day.sun_energy), "finito l'assalto torna la luce di adesso, anche se è cambiata")
	ambience.apply(5)
	_check(is_equal_approx(sun.light_energy, 0.16) and not env.fog_enabled and not ambience.get_node("PlayerGlow").visible \
			and is_equal_approx(env.ambient_light_energy, 0.9), "tumulo: la sua luce, senza chiarore del PG")
	ambience.apply(4)
	_check(is_equal_approx(sun.light_energy, day.sun_energy), "e si torna all'aperto")
	var seasons = root.get_node("Seasons")
	var pine = load("res://data/places/place_pine_forest.tres")
	seasons.days = 0
	_check(seasons.atmosphere_at(pine) == day, "il primo giorno è coperto")
	var seen := {}
	for d in 40:
		seasons.days = d
		var now = seasons.atmosphere_at(pine)
		_check(now == seasons.atmosphere_at(pine) and (now.snowfall == 0.0 or seasons.is_winter()) and (now.rainfall == 0.0 or not seasons.is_winter()),
				"giorno %d: stessa a ogni ingresso, nevica solo d'inverno e piove solo quando non nevica" % d)
		seen[now] = true
	_check(seen.size() == 6, "in 40 giornate si vedono tutte e sei (%d)" % seen.size())
	for id in ["base", "pine_forest", "dark_wood", "dead_forest", "stone_field", "iron_peaks", "rock_gorge"]:
		var place = load("res://data/places/place_%s.tres" % id)
		var winter := {}
		for d in 400:
			seasons.days = d
			if seasons.is_winter():
				winter[seasons.atmosphere_at(place)] = true
		_check(winter.size() == 4, "%s: d'inverno escono tutti e quattro i cieli (%d)" % [id, winter.size()])
	await _rain(ambience, day)
	await _snow()
	print("ATMOSPHERE ok" if _bad == 0 else "ATMOSPHERE %d errori" % _bad)
	quit(_bad)
