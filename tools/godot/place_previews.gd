extends SceneTree
## Anteprime delle terre per la scheda del viaggio (PlaceData.preview): apre ogni terra, inquadra una sua cosa e salva
## 440×300 in assets/ui/world_map/previews/. Da rilanciare quando una terra cambia aspetto; poi guardarle e fare l'import.
## Il contenuto cambia a ogni lancio: se una foto non convince si rifà solo quella, col nome della terra in fondo.
## Con la finestra (niente --headless):
##   Godot_Game_Engine_4.7.2_console.exe --path . --resolution 880x600 --script tools/godot/place_previews.gd [-- dark_wood]

const OUT := "res://assets/ui/world_map/previews/ui_preview_%s_v01.png"
const SHOTS := {                 ## terra → scena da inquadrare
	"pine_forest": "ruin_hut",
	"stone_field": "boulder",
	"dark_wood": "tree_oak",
	"rock_gorge": "raider_lookout",
	"dead_forest": "stone_circle",
	"iron_peaks": "ice_hollow",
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
		camera.make_current()
		map.get_node(^"Terrain3D").set_camera(camera)
		for node: Node3D in map.find_children("*", "Node3D", true, false):
			if node.scene_file_path.get_file().get_basename() == SHOTS[id]:
				camera.position = node.global_position + Vector3.UP + camera.basis.z * 12.0
				break
		for enemy in map.get_node(^"Props/Enemies").get_children():
			enemy.process_mode = Node.PROCESS_MODE_DISABLED
		for i in 4:
			await process_frame
		var image := root.get_texture().get_image()
		image.resize(440, 300, Image.INTERPOLATE_LANCZOS)
		image.save_png(ProjectSettings.globalize_path(OUT % id))
		print("Anteprima: ", OUT % id)
		map.free()
	quit()
