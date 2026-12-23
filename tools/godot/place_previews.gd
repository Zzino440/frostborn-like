extends SceneTree
## Anteprime delle terre per la scheda del viaggio (PlaceData.preview): apre ogni terra, inquadra una sua cosa e salva
## 440×300 in assets/ui/world_map/previews/. Da rilanciare quando una terra cambia aspetto; poi guardarle e fare l'import.
## Il contenuto cambia a ogni lancio: se una foto non convince si rifà solo quella, col nome della terra in fondo.
## La finestra d'arrivo la ritaglia in verticale (al centro, circa 228×300): il soggetto deve stare lì, steso in profondità.
## Con la finestra (niente --headless):
##   tools/godot/godot_bg.sh --path . --resolution 880x600 --script tools/godot/place_previews.gd [-- dark_wood --seed=9]

const OUT := "res://assets/ui/world_map/previews/ui_preview_%s_v01.png"
const SHOTS := {                 ## terra → scena da inquadrare, da quanti metri e con che atmosfera
	"pine_forest": ["fallen_giant", 14.0, "overcast"],
	"stone_field": ["broken_colossus", 14.0, "overcast"],
	"dark_wood": ["raider_camp", 13.0, "overcast"],
	"rock_gorge": ["giant_bones", 14.0, "sunset"],
	"dead_forest": ["stone_circle", 13.0, "overcast"],
	"iron_peaks": ["ice_ship", 14.0, "overcast"],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 38.0
	camera.rotation_degrees.x = -38.0
	var only := OS.get_cmdline_user_args()
	for id: String in SHOTS:
		if not only.is_empty() and not id in only:
			continue
		var place: Resource = load("res://data/places/place_%s.tres" % id)
		var map: Node3D = place.map_scene.instantiate()
		map.get_node(^"Props").place = place
		RenderingServer.global_shader_parameter_set(&"snow_amount", root.get_node(^"Seasons").snow_at(place))
		root.add_child(map)
		load("res://game/world/ambience/snow_skin.gd").apply(map)
		map.lay_snow()
		map.get_node(^"Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % SHOTS[id][2]))
		camera.make_current()
		map.get_node(^"Terrain3D").set_camera(camera)
		for node: Node3D in map.find_children("*", "Node3D", true, false):
			if node.scene_file_path.get_file().get_basename() == SHOTS[id][0]:
				camera.position = node.global_position + Vector3.UP + camera.basis.z * SHOTS[id][1]
				break
		for enemy in map.get_node(^"Props/Enemies").get_children():
			enemy.process_mode = Node.PROCESS_MODE_DISABLED
		map.get_node(^"Ambience/Wind/WindParticles/Motes").hide()   # da così vicino sono palline bianche
		for i in 90:                 # il manto a terra nasce a pezzi
			await process_frame
		var image := root.get_texture().get_image()
		image.resize(440, 300, Image.INTERPOLATE_LANCZOS)
		image.save_png(ProjectSettings.globalize_path(OUT % id))
		print("Anteprima: ", OUT % id)
		map.free()
	quit()
