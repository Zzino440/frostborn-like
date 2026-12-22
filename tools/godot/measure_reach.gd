extends SceneTree
## Fin dove arriva davvero la punta di un colpo (muso, pugno, lama) attorno all'impatto: il vertice più avanti del modello, in
## metri dal centro del nemico, da 4 fotogrammi prima a 4 dopo `windup`. Da qui si ricavano `AttackData.reach` (punta + 0,15)
## e TIPS in test_blows.gd; se il massimo non cade su +0 è `windup` a essere sbagliato. docs/combat.md → «I colpi dei nemici».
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
		var move: Resource = e.data.moves[0] if not e.data.moves.is_empty() else null
		var windup: float = move.windup if move else e.data.windup
		e._anim.play("moves/" + move.id if move and move.clip else (move.clip_name if move else &"enemy/attack"))
		e._anim.speed_scale = 0.0
		var line := ""
		for k in range(-4, 5):
			e._anim.seek(windup + k / 60.0, true)
			await process_frame
			await process_frame
			var tip := _farthest(e)
			line += "  %+d: %.2f (alto %.1f, di lato %.1f)" % [k, tip.z, tip.y, tip.x]
		print("%-13s impatto a %.2f s %s" % [id, windup, line])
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
