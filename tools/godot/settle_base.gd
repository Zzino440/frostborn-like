extends SceneTree
## Rimette a terra gli oggetti della base (base.tscn) con le regole di Ground, senza spostarli in pianta né rigirarli:
## pini, rocce e manichini dritti e affondati di quanto sporge il bordo della base, raccoglibili inclinati come il terreno;
## felci salvate nei dati del terreno alla quota vera. Si rilancia quando il terreno della base cambia (a mano in
## Terrain3D o con bake_base_draft.gd), con l'editor chiuso o ricaricando il progetto dopo. Scrive solo le righe
## `transform` di base.tscn, il resto del file (ritocchi a mano) resta com'è.
## Lancia: timeout 120 Godot_..._console.exe --headless --path . --script tools/godot/settle_base.gd

const SCENE := "res://game/world/base/base.tscn"
const GROUPS := {"Props/Trees": false, "Props/Rocks": false, "Props/Pickups": true, "Dummies": false}   # gruppo → basso (inclinato)


func _init() -> void:
	var base: Node3D = load(SCENE).instantiate()
	root.add_child(base)
	await process_frame
	var terrain: Terrain3D = base.get_node("Terrain3D")
	var moved := {}   # "genitore/nome" → riga transform nuova
	for group in GROUPS:
		for c: Node3D in base.get_node(group).get_children():
			var size := c.basis.get_scale().y
			var yaw := atan2(c.basis.z.x, c.basis.z.z)
			Ground.settle(c, terrain.data, c.position, yaw, size, GROUPS[group], true)
			var b := c.basis
			var o := c.position
			var nums := [b.x.x, b.y.x, b.z.x, b.x.y, b.y.y, b.z.y, b.x.z, b.y.z, b.z.z, o.x, o.y, o.z].map(func(v: float) -> String: return String.num(v, 6))
			moved[group + "/" + c.name] = "transform = Transform3D(%s)" % ", ".join(nums)
	Ground.settle_instances(terrain)
	terrain.data.save_directory(terrain.data_directory)
	var lines := FileAccess.get_file_as_string(SCENE).split("\n")
	var header := RegEx.create_from_string("^\\[node name=\"([^\"]+)\"[^\\]]* parent=\"([^\"]+)\"")
	var key := ""
	var done := 0
	for i in lines.size():
		var m := header.search(lines[i])
		if m:
			key = m.get_string(2) + "/" + m.get_string(1)
		elif lines[i].begins_with("["):
			key = ""
		elif key in moved and lines[i].begins_with("transform = "):
			lines[i] = moved[key]
			done += 1
			key = ""
	var f := FileAccess.open(SCENE, FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	print("SETTLE_BASE ok: %d oggetti su %d rimessi a terra, felci salvate" % [done, moved.size()])
	quit()
