extends SceneTree
## Scene delle varianti dipinte da tools/gear_variants.py: per ogni voce di `variants.json` una scena che eredita il .glb
## (mesh e scheletro restano condivisi) coi materiali rifatti: colore e ruvidità/metallo nuovi, normali dell'originale,
## luce per le rune. Le texture 3D passano alla compressione per la scheda video, che in headless Godot non attiva da solo.
##   Godot --headless --path . --import
##   Godot --headless --path . --script tools/godot/make_gear_variants.gd -- <cartella di lavoro>/variants.json
##   Godot --headless --path . --import

const GLOW := 2.4


func _initialize() -> void:
	var variants: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	for name: String in variants:
		_scene(variants[name])
	print("GEAR VARIANTS ok: %d scene" % variants.size())
	quit()


func _scene(variant: Dictionary) -> void:
	var ext := {variant.glb: "PackedScene"}
	var subs := ""
	var nodes := ""
	var root := (load(variant.glb) as PackedScene).instantiate()
	for i in variant.materials.size():
		subs += _material(variant.materials[i], i, ext)
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		nodes += "\n[node name=\"%s\" parent=\"%s\" index=\"%d\"]\n" % [mesh.name, root.get_path_to(mesh.get_parent()), mesh.get_index()]
		for s in mesh.mesh.get_surface_count():
			nodes += "surface_material_override/%d = SubResource(\"m%d\")\n" % [s, mini(s, variant.materials.size() - 1)]
	root.free()
	var text := "[gd_scene format=3]\n\n"
	for path: String in ext:
		text += "[ext_resource type=\"%s\" path=\"%s\" id=\"%s\"]\n" % [ext[path], path, _id(path)]
	text += subs + "\n[node name=\"%s\" instance=ExtResource(\"%s\")]\n" % [variant.root, _id(variant.glb)] + nodes
	FileAccess.open(variant.out, FileAccess.WRITE).store_string(text)


func _material(data: Dictionary, index: int, ext: Dictionary) -> String:
	var normal := _normal_of(data.normal_from[0], int(data.normal_from[1]))
	for path: String in [data.albedo, data.orm, normal, data.get("glow", "")]:
		if path != "":
			ext[path] = "Texture2D"
			_compress(path, path == normal)
	var text := "\n[sub_resource type=\"StandardMaterial3D\" id=\"m%d\"]\n" % index
	text += "resource_name = \"%s\"\ncull_mode = 2\n" % data.albedo.get_file().trim_suffix("_color_v01.jpg")
	text += "albedo_texture = ExtResource(\"%s\")\n" % _id(data.albedo)
	text += "metallic = 1.0\nmetallic_texture = ExtResource(\"%s\")\nmetallic_texture_channel = 2\n" % _id(data.orm)
	text += "roughness_texture = ExtResource(\"%s\")\nroughness_texture_channel = 1\n" % _id(data.orm)
	if normal != "":
		text += "normal_enabled = true\nnormal_texture = ExtResource(\"%s\")\n" % _id(normal)
	if data.has("grow"):
		text += "grow = true\ngrow_amount = %.3f\n" % data.grow
	if data.has("glow"):
		text += "emission_enabled = true\nemission = Color(0, 0, 0, 1)\nemission_energy_multiplier = %.1f\nemission_texture = ExtResource(\"%s\")\n" % [GLOW, _id(data.glow)]
	return text


func _id(path: String) -> String:
	return path.get_file().replace(".", "_")


## Normali del modello di partenza: quella del suo materiale numero `index`.
func _normal_of(glb: String, index: int) -> String:
	var root := (load(glb) as PackedScene).instantiate()
	var found: Array[String] = []
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(s) as BaseMaterial3D
			if material and s == index and material.normal_texture:
				found.append(material.normal_texture.resource_path)
	root.free()
	return found[0] if not found.is_empty() else ""


func _compress(path: String, normal: bool) -> void:
	var config := ConfigFile.new()
	if config.load(path + ".import") != OK or config.get_value("params", "compress/mode") == 2:
		return
	config.set_value("params", "compress/mode", 2)
	config.set_value("params", "mipmaps/generate", true)
	config.set_value("params", "detect_3d/compress_to", 0)
	if normal:
		config.set_value("params", "compress/normal_map", 1)
	config.save(path + ".import")
