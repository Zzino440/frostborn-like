extends SceneTree
## Prova headless dei passi per materiale (docs/gameplay.md → «Passi»): sulla Pietraia la ghiaia (texture 3) e la roccia
## (texture 4) danno i loro suoni, e sopra un masso si sente la roccia.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_footsteps_surfaces.gd
## Esce con 0 se tutto passa (riga finale `FOOTSTEPS ok`), 1 altrimenti.

const FIELD := "res://game/world/zones/stone_field/stone_field.tscn"
const PLAYER := "res://game/player/player.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map: Node3D = load(FIELD).instantiate()
	root.add_child(map)
	var player: Node3D = load(PLAYER).instantiate()
	map.add_child(player)
	await physics_frame
	await physics_frame
	var steps: Footsteps = player.get_node("Footsteps")
	var terrain: Terrain3D = map.find_children("*", "Terrain3D", true, false)[0]
	var space := player.get_world_3d().direct_space_state
	player.position = Vector3(0, -500, 0)  # fuori dai raggi: si misura il terreno, non il PG
	await physics_frame

	var counts := {}
	for x in range(-22, 23, 2):
		for z in range(-22, 23, 2):
			var p := Vector3(x, 0, z)
			p.y = terrain.data.get_height(p)
			if is_nan(p.y):
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, p + Vector3.DOWN * 0.5))
			if hit and hit.collider.has_meta(&"surface"):
				continue  # sopra un oggetto: lo prova il ciclo dei massi
			var name := steps.ground_sound(p).resource_path.get_file()
			counts[name] = counts.get(name, 0) + 1
	print("terreno: %s" % counts)

	var fails := 0
	for m in ["gravel", "rock"]:
		if counts.get("footstep_%s.tres" % m, 0) == 0:
			fails += 1
			printerr("FALLITO: nessun punto con footstep_%s.tres" % m)

	var boulders := map.get_node("Props/Boulders").get_children()
	for b: Node3D in boulders:
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(b.global_position + Vector3.UP * 30, b.global_position))
		if not top or top.collider != b:
			fails += 1
			printerr("FALLITO: masso %s senza collisione dall'alto" % b.name)
			continue
		var name := steps.ground_sound(top.position).resource_path.get_file()
		if name != "footstep_rock.tres":
			fails += 1
			printerr("FALLITO: sopra il masso %s suona %s" % [b.name, name])
	print("massi provati: %d" % boulders.size())
	print("FOOTSTEPS ok" if fails == 0 else "FOOTSTEPS %d errori" % fails)
	quit(0 if fails == 0 else 1)
