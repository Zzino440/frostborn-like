extends SceneTree
# Compila uno shader spatial disegnandolo per qualche fotogramma: gli errori escono nel log come "SHADER ERROR".
# Uso: Godot_Game_Engine_4.7.2_console.exe --path . --script tools/godot/shader_check.gd -- res://percorso.gdshader
# (non --headless: in headless gli shader non si compilano). Prima di un export, per non scoprirli sul telefono.
func _initialize() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = PlaneMesh.new()
	var m := ShaderMaterial.new()
	m.shader = load(OS.get_cmdline_user_args()[0])
	mi.material_override = m
	root.add_child(mi)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 3, 3)
	root.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3.ZERO)
	for i in 5:
		await process_frame
	print("SHADER_CHECK fine")
	quit()
