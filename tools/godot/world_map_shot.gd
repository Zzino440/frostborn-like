extends SceneTree
## Screenshot della mappa del mondo dal gioco vero: -- <prefisso> → <prefisso>_near.png, _mid.png, _far.png.
## Finestra consigliata: --resolution 1608x720 (non headless: serve il rendering).
## Con un secondo argomento `clean`: niente UI (nemmeno i segnalini dei luoghi), e stampa dove cade ogni luogo sullo schermo
## (riga `PLACE <id> <x> <y>`), per disegnarci sopra proposte di UI nel canvas.
func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://game/main/main.tscn")
	await create_timer(4.0).timeout
	var main := current_scene
	var edge: float = main.map.get_node("MapEdge").exit_at
	main.get_node("Player").global_position = Vector3(edge + 1.0, 0, 0)
	main._open_world_map()
	await create_timer(1.5).timeout
	var cam: WorldMapCamera = main._world_map.get_node("Camera")
	var clean := OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "clean"
	if clean:
		for layer in root.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
	for shot in [["near", 18.0, Vector3(4, 0, -3)], ["mid", 38.0, Vector3.ZERO], ["far", 60.0, Vector3(-30, 0, -24)]]:
		cam.distance = shot[1]
		cam.focus = shot[2]
		cam._place(1.0)
		await create_timer(1.0).timeout
		root.get_texture().get_image().save_png("%s_%s.png" % [out, shot[0]])
		if clean:
			for place: WorldPlace in main._world_map.get_node("Places").get_children():
				var at := cam.unproject_position(place.global_position)
				print("PLACE %s %s %d %d" % [shot[0], place.place.id, at.x, at.y])
	quit()
