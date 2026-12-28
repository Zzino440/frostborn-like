extends SceneTree
## Fin dove arriva davvero la punta di ogni colpo in mischia (muso, pugno, lama) attorno all'impatto: il vertice più avanti del
## modello, in metri dal centro del nemico, da 4 fotogrammi prima a 4 dopo. Da qui si ricavano `AttackData.reach` (punta + 0,15)
## e TIPS in test_blows.gd; se il massimo non cade su +0 è l'istante dell'impatto a essere sbagliato. Un colpo che si fa in più modi
## (catena, due mani) dà una riga per modo. docs/combat.md → «I colpi dei nemici».
## Serve la grafica (in headless le mesh sono vuote), non lo schermo: su Linux `xvfb-run -a` e il driver opengl3.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --script tools/godot/measure_reach.gd -- wolf bear

const FOLDER := "res://game/world/enemies/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://measure_reach/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	var player: Node = current_scene.get_node("Player")
	while player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	RenderingServer.render_loop_enabled = false   # niente da guardare: servono solo le mesh
	var enemies: Node = current_scene.map.get_node("Enemies")
	for id in OS.get_cmdline_user_args():
		var e: Node3D = load(FOLDER + id + ".tscn").instantiate()
		enemies.add_child(e)
		e.global_position = Vector3(8, 0, 8)
		e.rotation = Vector3.ZERO
		e.set_physics_process(false)
		await process_frame
		e._model.basis = e._rest_basis
		var ways: Array[Array] = []        # [nome, clip, secondo dell'impatto, portata nei dati]
		for move in e.data.moves:
			if move.shape == 0:            # MELEE
				for way: Array in e._gestures[move]:
					ways.append([move.id, way[0], way[1], move.reach])
		if ways.is_empty():
			ways.append(["morso", &"enemy/attack", e.data.windup, e.data.attack.reach])
		for way in ways:
			e._anim.play(way[1], 0.0)
			e._anim.speed_scale = 0.0
			var line := ""
			for k in range(-4, 5):
				e._anim.seek(way[2] + k / 60.0, true)
				await process_frame
				await process_frame
				var tip := _farthest(e)
				line += "  %+d: %.2f (alto %.1f, di lato %.1f)" % [k, tip.z, tip.y, tip.x]
			print("%-13s %-8s impatto a %.2f s, portata %.2f %s" % [id, way[0], way[2], way[3], line])
		e.free()
	quit()


## Il vertice più avanti (+Z del corpo), pelle compresa: ogni vertice segue il suo osso più pesante.
func _farthest(e: Node3D) -> Vector3:
	var inverse := e.global_transform.affine_inverse()
	var best := Vector3(0.0, 0.0, -INF)
	for part: MeshInstance3D in e._model.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() or not part.mesh:
			continue
		if not part.skin:
			for corner in 8:
				var at: Vector3 = inverse * (part.global_transform * part.get_aabb().get_endpoint(corner))
				best = at if at.z > best.z else best
			continue
		var skeleton := part.get_node(part.skeleton) as Skeleton3D
		var binds: Array[Transform3D] = []
		for b in part.skin.get_bind_count():
			var bone := part.skin.get_bind_bone(b)
			if bone < 0:
				bone = skeleton.find_bone(part.skin.get_bind_name(b))
			binds.append(inverse * skeleton.global_transform * skeleton.get_bone_global_pose(bone) * part.skin.get_bind_pose(b))
		for surface in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var each := bones.size() / points.size()
			for v in range(0, points.size(), 2):
				var top := v * each
				for w in range(top, v * each + each):
					top = w if weights[w] > weights[top] else top
				var at := binds[bones[top]] * points[v]
				best = at if at.z > best.z else best
	return best
