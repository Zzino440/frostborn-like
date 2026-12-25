extends SceneTree
## Teste da vicino con la luce del gioco, per scegliere capelli, barbe e visi (skill asset-hair): una riga per testa, una colonna per
## vista. Una testa è la scena di una persona o di un nemico, oppure un taglio provato addosso al PG (`--who`):
##   tools/godot/godot_bg.sh --path . --script tools/godot/head_sheet.gd -- --out=<png> [res://game/world/folk/people/folk_odd.tscn …]
##       [--who=<capelli>:<barba>[:r,g,b dei capelli[:outfit[:r,g,b della pelle[:profilo del corpo]]]] …]
##       [--views=head,side,back] [--size=420x520] [--air=night] [--bare]
## <capelli> e <barba>: nome del modello senza char_hair_ e char_beard_ (short_model_v04, boxed_model_v04), vuoto = niente;
## --bare: l'outfit senza copricapo.

const DIR := "res://assets/characters/human/"
const WEAR := "res://data/items/wear/"
const VIEWS := {                             # giro attorno alla testa, inclinazione, distanza, altezza dal viso
	"head": [-0.45, 0.10, 0.92, 0.0], "front": [0.0, 0.04, 0.92, 0.0], "side": [-PI / 2, 0.05, 0.92, 0.0], "back": [PI + 0.35, 0.18, 0.95, 0.0],
	"top": [-0.6, 0.87, 1.1, 0.0], "topback": [PI + 0.6, 0.87, 1.1, 0.0], "bust": [-0.45, 0.10, 1.75, -0.16],
	"bustback": [PI + 0.5, 0.15, 1.75, -0.16], "body": [-0.45, 0.12, 4.2, -0.78], "game": [-0.5, 0.87, 6.5, -0.6]}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	var heads: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("res://") or a.begins_with("--who="):
			heads.append(a.trim_prefix("--who="))
		else:
			args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var wide: PackedStringArray = args.get("size", "420x520").split("x")
	var size := Vector2i(int(wide[0]), int(wide[1]))
	root.size = size
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var camera := _stage(args.get("air", ""))
	var views: PackedStringArray = args.get("views", "head,side,back").split(",")
	var sheet := Image.create(size.x * views.size(), size.y * heads.size(), false, Image.FORMAT_RGB8)
	for row in heads.size():
		var who := _person(heads[row]) if heads[row].begins_with("res://") else _candidate(heads[row].split(":"), args.has("bare"))
		for i in 40:
			await process_frame
		var bones: Skeleton3D
		for s: Skeleton3D in who.find_children("*", "Skeleton3D", true, false):
			if s.find_bone("Head") >= 0:
				bones = s
		var face := bones.global_transform.basis.z        # lo scheletro guarda verso il suo +Z
		for col in views.size():
			var v: Array = VIEWS[views[col]]
			var at: Vector3 = (bones.global_transform * bones.get_bone_global_pose(bones.find_bone("Head"))).origin + Vector3(0, 0.045 + v[3], 0)
			camera.global_position = at + Vector3(0, 0, v[2]).rotated(Vector3.RIGHT, -v[1]).rotated(Vector3.UP, atan2(face.x, face.z) + v[0])
			camera.look_at(at)
			for i in 8:
				await process_frame
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, size), Vector2i(col, row) * size)
		who.queue_free()
		await process_frame
	print("salvato ", error_string(sheet.save_png(args.out)))
	quit()


func _stage(air: String) -> Camera3D:
	var sky: Node = load("res://game/world/ambience/ambience.tscn").instantiate()
	root.add_child(sky)
	if air:
		sky.set_atmosphere(load("res://data/world/light/%s.tres" % air), 0.0)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.30, 0.31, 0.22)
	plane.material = paint
	ground.mesh = plane
	root.add_child(ground)
	var camera := Camera3D.new()
	camera.fov = 28.0
	camera.near = 0.02
	root.add_child(camera)
	camera.make_current()
	return camera


func _person(scene: String) -> Node:
	var who: Node = load(scene).instantiate()
	root.add_child(who)
	who.set_physics_process(false)
	who.set_process(false)
	return who


func _candidate(parts: PackedStringArray, bare: bool) -> Node:
	parts.resize(6)
	var look: Resource = load("res://game/player/character_appearance.gd").new()
	look.body = load(DIR + "body/%s.tres" % (parts[5] if parts[5] else "char_body_base_male_profile"))
	if parts[0]:
		look.hair = load(DIR + "hair/char_hair_%s.glb" % parts[0])
	if parts[1]:
		look.beard = load(DIR + "beard/char_beard_%s.glb" % parts[1])
	for paint: Array in [["hair_color", parts[2]], ["skin_color", parts[4]]]:
		if paint[1]:
			var c: PackedFloat64Array = paint[1].split_floats(",")
			look.set(paint[0], Color(c[0], c[1], c[2]))
	var model: Node = load("res://game/player/character_model.gd").new()
	model.appearance = look
	root.add_child(model)
	for file in ResourceLoader.list_directory(WEAR):
		if parts[3] and file.get_basename().ends_with("_" + parts[3]):
			var item: Resource = load(WEAR + file)
			if not (bare and item.slot == 0):
				model.set_wear(item.slot, item)
	return model
