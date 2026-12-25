## Tutti i fuochi del gioco in fila sul prato vero, dalla camera di gioco e da vicino, per confrontarli (docs/world.md → «Il fuoco»).
## Non tocca il salvataggio. Serve la finestra (non --headless):
##   timeout 150 tools/godot/godot_bg.sh --path . --resolution 1608x720 --script tools/godot/fire_shot.gd -- --out=C:/cartella
## In più: --atmosphere=overcast|sunset|night|rain|storm|snowfall|blizzard, --level=1–7 (focolare), --only=hearth,forge,cauldron,campfire,torch (o ashes, il bivacco spento),
## --near=3.2 (metri della camera da vicino), --frames=4 --every=5 (più fotogrammi di seguito). I file: <atmosfera>_fila.png, <atmosfera>_<fuoco>_<n>.png.
extends SceneTree

const FIRES := {
	hearth = "res://game/systems/hearth/base_hearth.tscn",
	forge = "res://game/systems/building/pieces/build_forge.tscn",
	cauldron = "res://game/systems/building/pieces/build_cauldron.tscn",
	campfire = "res://game/world/ruins/ruin_campfire_lit.tscn",
	torch = "res://game/systems/raid/raid_torch.tscn",
	ashes = "res://game/world/ruins/ruin_campfire.tscn",
}
const STEP := 2.7                      ## metri fra un fuoco e l'altro


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := {out = "", place = "pine_forest", atmosphere = "overcast", level = "3", near = "3.2", frames = "1", every = "5", only = "hearth,forge,cauldron,campfire,torch"}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		a[pair[0]] = pair[1] if pair.size() > 1 else "si"
	var save := root.get_node("SaveGame")
	save.path = "user://fire_shot/character.json"
	save.enabled = false
	seed(7)
	root.get_node("Hearth").level = int(a.level)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var place: Resource = load("res://data/places/place_%s.tres" % a.place)
	var map: Node3D = place.map_scene.instantiate()
	load("res://game/world/zones/zone_rules.gd").prepare(map, place)
	world.add_child(map)
	var player: Node3D = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	map.enter(player)
	player.global_position = Vector3(0.0, 0.0, 0.0)         # in mezzo alla mappa: al bordo c'è la nebbia
	player.health.invulnerable = true
	map.get_node("Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % a.atmosphere))
	root.get_node("Seasons").show_snow(0.0)
	var camera := Camera3D.new()
	camera.fov = 40.0
	world.add_child(camera)
	camera.make_current()
	for foe in get_nodes_in_group(&"enemies") + get_nodes_in_group(&"enemy"):
		foe.queue_free()
	for prop in map.get_node("Props").get_children():      # solo prato: gli alberi coprono
		if prop is Node3D:
			prop.visible = false
	var ground: Script = load("res://game/world/terrain/ground.gd")
	var names: PackedStringArray = a.only.split(",")
	var at := {}
	var lit := []
	for i in names.size():
		var spot := player.global_position + Vector3((i - (names.size() - 1) * 0.5) * STEP, 0.0, 0.0)
		spot.y = ground.height(map.terrain.data, spot)
		var fire: Node3D = load(FIRES[names[i]]).instantiate()
		world.add_child(fire)
		fire.global_position = spot + Vector3.UP * (1.1 if names[i] == "torch" else 0.0)
		at[names[i]] = spot + Vector3.UP * (1.5 if names[i] == "torch" else 1.3 if names[i] == "forge" else 0.6)
		var works := fire.get_node_or_null(^"Fire")
		if works and "heat" in works:          # fucina e paiolo si accendono dopo il loro primo _sync, senza metterci dentro niente
			lit.append(works)
	player.global_position += Vector3(0.0, 0.0, 2.2)
	_look(camera, player.global_position + Vector3(0.0, 0.8, -1.6), 50.0, 12.5)
	for i in 5:
		await process_frame
	for works in lit:
		works.heat = 1.0
		works._target = 1.0
		works.set_process(true)
	for i in 145:
		await process_frame
	_save("%s/%s_fila.png" % [a.out, a.atmosphere])
	player.visible = false
	for name: String in at:
		_look(camera, at[name], 38.0, float(a.near))
		for i in 12:
			await process_frame
		for n in int(a.frames):
			_save("%s/%s_%s_%d.png" % [a.out, a.atmosphere, name, n])
			for i in int(a.every):
				await process_frame
	quit()


func _look(camera: Camera3D, target: Vector3, pitch: float, far: float) -> void:
	camera.global_position = target + Vector3(0.0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch))) * far
	camera.look_at(target)


func _save(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("FOTO ", path.get_file())
