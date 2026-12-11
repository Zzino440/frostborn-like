# Controllo di un vestito nel sandbox (skill asset-outfit): carica playground/sandbox, preme O (vestito intero),
# salva <SHOT_OUT>_a.png e stampa VISIBLE [...] con le mesh visibili sullo scheletro.
#   $env:SHOT_OUT = "<percorso senza estensione>"; Godot_..._console.exe --path . --script tools/godot/shot_wear.gd --resolution 2560x1440
extends SceneTree
# Sandbox vestito: preme O, aspetta, salva due screenshot (fermo e dopo un po').
func _initialize() -> void:
	var scene: Node = load("res://playground/sandbox/sandbox.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var ev := InputEventKey.new()
	ev.keycode = KEY_O
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_OUT") + "_a.png")
	var model = scene.get_node("Player/Visual/CharacterModel")
	var sk = model.skeleton
	var names := []
	for c in sk.get_children():
		if c is MeshInstance3D and c.visible:
			names.append(c.name)
	print("VISIBLE ", names)
	quit()
