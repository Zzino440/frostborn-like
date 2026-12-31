## Lo scoppio del dardo del bastone (Firebolt._pop), sempre uguale: stesso punto, stesso seme, un draugr fermo preso in pieno, dalla camera
## di gioco e da vicino, per confrontare due versioni agli stessi istanti (docs/combat.md → «Il Veggente»). Non tocca il salvataggio.
## Serve la finestra (non --headless), e --fixed-fps 60 o gli istanti non sono quelli:
##   timeout 300 tools/godot/godot_bg.sh --path . --resolution 1280x720 --fixed-fps 60 --script tools/godot/blast_shot.gd -- --out=C:/cartella
## Come in gioco il nemico è colpito davvero (lampo addosso, scintilla, numero); blade e blade_strong sono un colpo di lama e basta, per vedere
## se lo scoppio sta bene accanto agli altri colpi.
## In più: --blows=normal,strong,blade,blade_strong  --views=game,near  --atmosphere=overcast|sunset|night|…  --place=pine_forest
##   --film=80  (tutti i fotogrammi, tanti, invece dei sette istanti: per un filmato)
##   --warn  (sotto c'è l'avviso a terra di un nemico: si deve leggere)  --bare  (niente nemico: lo scoppio e basta)
##   --seed=7  --wait=40 (fotogrammi prima del primo scoppio)
## I file: <atmosfera>_<camera>_<colpo>_<fotogramma>.png. Stampa quante draw call aggiunge ogni scoppio, al massimo e in media.
extends SceneTree

const MOMENTS := [0, 2, 5, 9, 18, 36, 60]              ## fotogrammi a 60 al secondo: 0, 0,03, 0,08, 0,15, 0,3, 0,6 e 1 s
const FOE := Vector3(0.0, 0.0, -2.6)                   ## dal PG
const HIT := Vector3(0.0, 1.15, -2.2)                  ## dove il dardo lo prende: il petto, dalla parte di chi tira
const WEAR := ["helmet", "coat", "bracers", "trousers", "boots"]
const BLAST := 2.3                                     ## StaffData.blast

var _a := {out = "user://", place = "pine_forest", atmosphere = "overcast", blows = "normal,strong", views = "game,near", film = "0", seed = "7", wait = "40"}
var _world := Node3D.new()
var _camera := Camera3D.new()
var _player: Node3D
var _foe: Node3D
var _ground_fire := not ResourceLoader.exists("res://game/systems/combat/fire_blast.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		_a[pair[0]] = pair[1] if pair.size() > 1 else "si"
	var save := root.get_node("SaveGame")
	save.path = "user://blast_shot/character.json"
	save.enabled = false
	seed(int(_a.seed))
	root.add_child(_world)
	current_scene = _world
	var place: Resource = load("res://data/places/place_%s.tres" % _a.place)
	var map: Node3D = place.map_scene.instantiate()
	load("res://game/world/zones/zone_rules.gd").prepare(map, place)
	_world.add_child(map)
	_player = load("res://game/player/player.tscn").instantiate()
	var player := _player
	_world.add_child(player)
	map.enter(player)
	player.global_position = Vector3.ZERO                 # in mezzo alla mappa: al bordo c'è la nebbia
	player.health.invulnerable = true
	map.get_node("Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % _a.atmosphere))
	root.get_node("Seasons").show_snow(0.0)
	_camera.fov = 40.0
	_world.add_child(_camera)
	_camera.make_current()
	for foe in get_nodes_in_group(&"enemies") + get_nodes_in_group(&"enemy"):
		foe.queue_free()
	for prop in map.get_node("Props").get_children():     # solo prato: gli alberi coprono
		if prop is Node3D:
			prop.visible = false
	var ground: Script = load("res://game/world/terrain/ground.gd")
	player.global_position.y = ground.height(map.terrain.data, player.global_position)
	map.terrain.set(&"instancer_mode", 0)                 # le felci non stanno sempre allo stesso posto
	if not _a.has("bare"):
		var foe: Node3D = load("res://game/world/enemies/draugr.tscn").instantiate()
		foe.position = player.global_position + FOE
		foe.position.y = ground.height(map.terrain.data, foe.position)
		_world.add_child(foe)
		foe.look_at(player.global_position, Vector3.UP, true)
		await process_frame
		foe.process_mode = Node.PROCESS_MODE_DISABLED
		foe.health.max_health = 1000.0
		_foe = foe
	player.inventory.grow_to(30)
	for path: String in ["weapons/weapon_staff_base"] + WEAR.map(func(part: String) -> String: return "wear/wear_%s_seer" % part):
		var item: Resource = load("res://data/items/%s.tres" % path)
		player.inventory.add_item(item, 1)
		if path.begins_with("wear"):
			player.wear_item(item)
		else:
			player.hold_item(item)
	player.visual.global_rotation.y = 0.0
	await _wait(int(_a.wait))
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var at := player.global_position + HIT
	for view: String in _a.views.split(","):
		if view == "game":
			_look(player.global_position + Vector3.UP, 50.0, 12.5)
		else:
			_look(at, 34.0, 5.6)
		for blow: String in _a.blows.split(","):
			await _wait(3, true)
			await _pop(map, at, blow, "%s/%s_%s_%s" % [_a.out, _a.atmosphere, view, blow])
			await _wait(130)                                    # che non resti niente per il prossimo
	quit()


## Quello che si vede quando il dardo prende: Firebolt._pop e, dove lo scoppio non è FireBlast, il fuoco a terra che al colpo forte
## ci metteva il Player.
func _pop(map: Node3D, at: Vector3, blow: String, path: String) -> void:
	var strong := blow.ends_with("strong")
	var blade := blow.begins_with("blade")
	var before := _draws()
	seed(int(_a.seed))
	if _a.has("warn"):
		load("res://game/systems/combat/telegraph.gd").circle(_world, at + Vector3(1.0, -HIT.y, 0.6), 1.6, 1.2)
	if not blade:
		_shoot(at, strong)
	if _foe:
		var number: Script = load("res://game/systems/combat/damage_number.gd")
		number.strong = strong
		_foe.health.heal(1000.0)
		_foe.health.damage(20.0 if strong else 9.0, _player.global_position if blade else at, _player)
		number.strong = false
	var film := int(_a.film)
	var most := 0
	var sum := 0
	var last := film if film else int(MOMENTS[-1]) + 1
	for n in last:
		if _foe and n == 5:                                    # fermo com'è, il lampo che ha addosso non se ne va da sé
			_foe._wear_overlay(null)
		await process_frame                                    # adesso è disegnato lo stato di `n` sessantesimi dopo il primo fotogramma
		await RenderingServer.frame_post_draw
		var more := _draws() - before
		most = maxi(most, more)
		sum += more
		if film or n in MOMENTS:
			root.get_texture().get_image().save_png("%s_%03d.png" % [path, n])
	print("SCOPPIO %s: draw call in più %d al massimo, %.1f in media su %d fotogrammi" % [path.get_file(), most, float(sum) / last, last])


func _shoot(at: Vector3, strong: bool) -> void:
	var bolt: Node3D = load("res://game/systems/combat/firebolt.gd").new()
	bolt.set_physics_process(false)
	bolt.golden = strong
	bolt._shooter = _player
	bolt._velocity = Vector3.FORWARD * 14.0
	_world.add_child(bolt)
	bolt.global_position = at
	bolt._pop(at)
	bolt.queue_free()
	if strong and _ground_fire:
		var fire: Node3D = load("res://game/world/fire/blaze.gd").new()
		_world.add_child(fire)
		fire.global_position = at - Vector3.UP * HIT.y
		fire.spread(Vector3.BACK, BLAST, 360.0, 0.16)


## Aspetta senza disegnare il mondo: senza scheda video è quasi tutto il tempo dello script.
func _wait(frames: int, drawn := false) -> void:
	root.disable_3d = not drawn
	for i in frames:
		await process_frame
	root.disable_3d = false


func _draws() -> int:
	return root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)


func _look(target: Vector3, pitch: float, far: float) -> void:
	_camera.global_position = target + Vector3(0.0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch))) * far
	_camera.look_at(target)
