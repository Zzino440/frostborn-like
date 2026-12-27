extends SceneTree
## Fotografa l'ingresso di una cripta in una terra vera, dalla camera del gioco (docs/dungeon.md → «Cripte»). Non tocca il salvataggio.
##   timeout 90 tools/godot/godot_bg.sh --path . --resolution 1280x720 --script tools/godot/crypt_shot.gd -- --place=pine_forest --out=C:/cartella --seed=7
## `--place` anche più di una, con le virgole: nello stesso giro costa molto meno che una alla volta (la grafica si prepara una volta sola).
## In più: --atmosphere=overcast|sunset|night|rain|snowfall|blizzard, --snow=0–1, --stand=x,z (dove sta il PG, in metri dalla porta: 0,3 = tre
## passi davanti; in più il giro in gradi e la distanza della camera; più punti separati da «/» = più foto), --near=8 (camera più vicina), --calm (la cripta è già stata vinta: fuochi spenti),
## --go (scende davvero: scatti a --at=0.2,0.5,0.9 secondi di gioco dal tocco), --up (scende e risale, stessi scatti al ritorno), --fast (le
## attese non si disegnano: senza scheda video fa molto prima; vuole --fixed-fps 60 prima dei due trattini). Le foto si chiamano
## <luogo>_<atmosfera>[_<punto>][_giu|_su_<secondi>].png. Serve la finestra (non --headless).

const SET := ["helmet", "coat", "bracers", "trousers", "boots"]
const DRAWN := 6                       ## fotogrammi disegnati prima di uno scatto, con --fast

var _fast := false
var _clock := 0.0                      ## secondi di gioco
var _a := {place = "pine_forest", out = "user://", seed = "7", atmosphere = "overcast", stand = "0.7,5"}
var _world := Node3D.new()
var _player: Node3D
var _camera := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _process(delta: float) -> bool:
	_clock += delta
	return false


## Con --fast si disegna solo qui: il TIME degli shader va avanti solo coi fotogrammi disegnati.
func _shoot(file: String) -> void:
	if _fast:
		RenderingServer.render_loop_enabled = true
		for n in DRAWN:
			await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [_a.out, file])
	print("FOTO %s: %d draw call, %d primitive" % [file, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	RenderingServer.render_loop_enabled = not _fast


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		_a[pair[0]] = pair[1] if pair.size() > 1 else "si"
	_fast = _a.has("fast")
	RenderingServer.render_loop_enabled = not _fast
	var save = root.get_node("SaveGame")
	save.path = "user://crypt_shot/character.json"
	save.enabled = false
	load("res://game/world/crypt/crypt_log.gd").always = true
	root.add_child(_world)
	current_scene = _world
	_player = load("res://game/player/player.tscn").instantiate()
	_world.add_child(_player)
	_camera.fov = 40.0
	_camera.set_script(load("res://game/player/player_camera.gd"))
	_camera.set(&"target", _player)
	_world.add_child(_camera)
	await process_frame
	_player.inventory.grow_to(30)
	for path: String in ["weapons/weapon_sword_steel"] + SET.map(func(part: String) -> String: return "wear/wear_%s_hunter" % part):
		var item = load("res://data/items/%s.tres" % path)
		_player.inventory.add_item(item, 1)
		if item.kind == 3:
			_player.wear_item(item)
		else:
			_player.hold_item(item)
	if _a.has("near"):
		_camera.set(&"distance", float(_a.near))
	var missing := 0
	var lands := String(_a.place).split(",")
	for i in lands.size():
		var map := await _visit(lands[i])
		missing += int(map == null)
		if map and i + 1 < lands.size():               # l'ultima no: chiudendo, a disegno spento, toglierla si pianta
			map.free()
			await process_frame
	quit(missing)


func _visit(land: String) -> Node3D:
	seed(int(_a.seed))
	var place = load("res://data/places/place_%s.tres" % land)
	var map = place.map_scene.instantiate()
	load("res://game/world/zones/zone_rules.gd").prepare(map, place)
	_world.add_child(map)
	load("res://game/world/ambience/snow_skin.gd").apply(map)
	map.lay_snow()
	var seasons := root.get_node("Seasons")
	seasons.show_snow(float(_a.snow) if _a.has("snow") else seasons.snow_at(place))
	map.get_node("Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % _a.atmosphere))
	map.enter(_player)
	_player.health.invulnerable = true
	_camera.make_current()
	for enemy in get_nodes_in_group(&"enemies") + get_nodes_in_group(&"enemy"):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	var way: Node3D = map.find_children("*", "CryptEntrance", true, false).pop_back()
	if way == null:
		print("NIENTE CRIPTA in ", land)
		map.free()
		return null
	var step: Node3D = way.find_child("Doorstep")
	var name := "%s_%s" % [land, _a.atmosphere]
	if _a.has("calm"):
		load("res://game/world/crypt/crypt_log.gd").seen = 2
	for spot: String in String(_a.stand).split("/"):
		var off := spot.split(",")
		var at := step.global_position + Vector3(float(off[0]), 0.0, float(off[1]) - step.position.z)
		_player.global_position = Vector3(at.x, load("res://game/world/terrain/ground.gd").height(map.terrain.data, at) + 0.1, at.z)
		_player.visual.global_rotation.y = 0.0 if off.size() < 3 else deg_to_rad(float(off[2]))
		if off.size() > 3:
			_camera.set(&"distance", float(off[3]))
		_camera.call(&"snap")
		if _a.has("go") or _a.has("up"):
			await _travel(way, name)
			break
		for n in int(_a.get("wait", "150" if _fast else "30")):
			await process_frame
		await _shoot(name + ("_" + spot.replace(",", "_") if "/" in _a.stand else ""))
	return map


## Il viaggio vero, coi suoi tempi: --at sono i secondi dal tocco (con --up, dal passo che fa uscire).
func _travel(way: Node3D, name: String) -> void:
	for n in 60:                       # i fuochi accanto alla porta fanno in tempo a prendere
		await process_frame
	if _a.has("up"):
		await way.go_down(_player)
		way.come_up()
	else:
		way.go_down(_player)
	var begun := _clock
	for when: String in String(_a.get("at", "0.3,0.6,1.0")).split(","):
		while _clock - begun < float(when) - (DRAWN / 60.0 if _fast else 0.0):
			await process_frame
		await _shoot("%s_%s_%s" % [name, "su" if _a.has("up") else "giu", when])
