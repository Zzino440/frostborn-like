extends SceneTree
## Recoloured outfit from an existing one, same meshes: for each piece writes an inherited scene of its .glb with the
## albedo replaced (mesh, normal and ORM stay shared) and the item .tres (icon, rarity, modifiers to fill in).
##   godot --headless --path . --script make_wear_variant.gd -- <from_outfit> <new_outfit> <texture dir> <out dir models> <out dir items>
## <texture dir>/<piece>.png = recoloured albedo of that piece (recolor_wear.py), <piece>_icon.png = recoloured icon.
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for piece in ["helmet", "coat", "bracers", "trousers", "boots"]:
		var src := "res://data/items/wear/wear_%s_%s.tres" % [piece, a[0]]
		var ext := a[5] if a.size() > 5 else "png"       # "res" only for tests without an import
		var tex := "%s/%s.%s" % [a[2], piece, ext]
		if not ResourceLoader.exists(src) or not FileAccess.file_exists(tex):
			continue
		var item: ItemData = load(src)
		var out := "%s/wear_%s_%s_male_v01.tscn" % [a[3], piece, a[1]]
		_scene(item.wear_male, tex, out, "wear_%s_%s" % [piece, a[1]])
		var text := FileAccess.get_file_as_string(src)
		text = text.replace(item.wear_male.resource_path, out).replace(item.icon.resource_path, "%s/%s_icon.%s" % [a[2], piece, ext])
		text = text.replace("wear_%s_%s" % [piece, a[0]], "wear_%s_%s" % [piece, a[1]])
		var uid := RegEx.create_from_string(" uid=\"uid://[a-z0-9]+\"")
		FileAccess.open("%s/wear_%s_%s.tres" % [a[4], piece, a[1]], FileAccess.WRITE).store_string(uid.sub(text, "", true))
		print(piece, " -> ", out)
	quit()

func _scene(glb: PackedScene, albedo: String, out: String, root_name: String) -> void:
	var ext := {glb.resource_path: ["PackedScene", "glb"], albedo: ["Texture2D", "albedo"]}
	var subs := ""
	var nodes := ""
	var root := glb.instantiate()
	var main := ""   # only the first material's texture is replaced: runekeeper pieces have a second one (plates, runes)
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		nodes += "\n[node name=\"%s\" parent=\"%s\" index=\"%d\"]\n" % [mesh.name, root.get_path_to(mesh.get_parent()), mesh.get_index()]
		for s in mesh.mesh.get_surface_count():
			var m := mesh.get_active_material(s) as BaseMaterial3D
			var id := "%s_%d" % [mesh.name, s]
			subs += "\n[sub_resource type=\"StandardMaterial3D\" id=\"%s\"]\n" % id
			var fresh := StandardMaterial3D.new()
			for p in m.get_property_list():
				if not p.usage & PROPERTY_USAGE_STORAGE or p.name in ["script", "resource_path", "resource_local_to_scene"]:
					continue
				var v: Variant = m.get(p.name)
				if v == fresh.get(p.name):
					continue
				if v is Texture2D:
					var path: String = v.resource_path
					if p.name == "albedo_texture":
						main = path if main == "" else main
						path = albedo if path == main else path
					if not path in ext:
						ext[path] = ["Texture2D", "t%d" % ext.size()]
					subs += "%s = ExtResource(\"%s\")\n" % [p.name, ext[path][1]]
				elif not v is Object:
					subs += "%s = %s\n" % [p.name, var_to_str(v)]
			nodes += "surface_material_override/%d = SubResource(\"%s\")\n" % [s, id]
	root.free()
	var text := "[gd_scene format=3]\n\n"
	for path: String in ext:
		text += "[ext_resource type=\"%s\" path=\"%s\" id=\"%s\"]\n" % [ext[path][0], path, ext[path][1]]
	text += subs + "\n[node name=\"%s\" instance=ExtResource(\"glb\")]\n" % root_name + nodes
	FileAccess.open(out, FileAccess.WRITE).store_string(text)
