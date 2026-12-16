extends SceneTree
## Screenshot di un pannello UI dal gioco vero: -- <nome nodo> <file.png>. Finestra consigliata: --resolution 1608x720.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	change_scene_to_file("res://game/main/main.tscn")
	await create_timer(4.0).timeout
	var panel := root.find_child(args[0], true, false) as CanvasItem
	panel.show()
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(args[1])
	quit()
