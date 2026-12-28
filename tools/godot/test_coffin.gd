extends SceneTree
## Prova headless di chi si alza dal sarcofago (docs/dungeon.md → «Come si alza dal sarcofago»): i quattro re e ogni corpo delle cripte.
## Mani sul bordo e piedi per terra davvero, niente scatti, chiuso ci sta dentro, alla fine è nel suo fermo; nella sala vera non si
## può colpire né ferma nessuno finché non è sceso.
## Uso: timeout 60 godot --headless --path . --fixed-fps 60 --script tools/godot/test_coffin.gd      (riga finale `COFFIN ok`)

const HAND := 0.1                      ## metri di cui una mano può mancare il bordo mentre spinge
const FOOT := 0.02
const SNAP := 32.0                     ## gradi in un trentesimo di secondo (un avambraccio svelto fa 900° al secondo): di più è uno scatto
const SLIP := 0.03                     ## metri di cui può scivolare un piede appoggiato

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	for tomb: String in ["hunter", "smith", "frost", "nameless"]:
		await _body(world, "king_" + tomb, load("res://data/barrows/barrow_%s.tres" % tomb).king_coffin, 0.0)
	for dead: String in ["draugr", "draugr_frost", "draugr_axe", "undead_guard", "gatekeeper", "gaunt", "swathed", "bound"]:
		await _body(world, dead, Vector3.ONE, load("res://game/world/crypt/crypt_dead.gd").SIZE)
	await _hall(world)
	print("COFFIN ok" if _bad == 0 else "COFFIN NO: %d" % _bad)
	quit(1 if _bad else 0)


func _body(world: Node3D, called: String, size: Vector3, scale: float) -> void:
	var rise_script = load("res://game/world/barrow/coffin_rise.gd")
	var who = load("res://game/world/enemies/%s.tscn" % called).instantiate()
	world.add_child(who)
	who.set_physics_process(false)
	if scale > 0.0:
		who.get_node(^"Model").scale = Vector3.ONE * scale * (who.size if "size" in who else 1.0)      # come CryptDead
	await process_frame
	var began := Time.get_ticks_usec()
	var rise = rise_script.of(who, who.idle_clip(), size)
	var cost := (Time.get_ticks_usec() - began) / 1000.0
	var reach := ""
	var good := true
	for tip: String in rise.worst:
		good = good and rise.worst[tip][0] < (HAND if "Hand" in tip else FOOT)
		reach += " %s %.0f mm" % [tip, rise.worst[tip][0] * 1000.0]
	_check(good, "%s: mani e piedi arrivano (%s), calcolata in %.0f ms" % [called, reach, cost])
	who.position = Vector3(0.0, 0.0, rise.out)
	for node in who.find_children("*", "SkeletonModifier3D", true, false):
		node.influence = 0.0
	who.act(rise.clip)
	var anim: AnimationPlayer = who._anim
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var skeleton: Skeleton3D = who.find_child("GeneralSkeleton", true, false)
	var before := {}
	var fastest := [0.0, "", 0.0]
	var worst_of := {}
	var low := [INF, "", 0.0]
	var slip := 0.0
	var planted := {}
	var stands := {LeftFoot = [Vector2(4.0, 5.1), Vector2(rise.LANDS + 0.03, rise.LENGTH)], RightFoot = [Vector2(3.9, 4.75), Vector2(rise.RIM_STEP, 5.55), Vector2(rise.FOLLOWS + 0.03, rise.LENGTH)]}
	var inside := [-INF, ""]
	var ends := [-INF, ""]
	var long: float = rise.clip.length
	for frame in roundi(long * 30.0) + 1:
		var t := minf(frame / 30.0, long - 0.001)
		anim.seek(t, true)
		for i in skeleton.get_bone_count():
			var turn := skeleton.get_bone_pose_rotation(i)
			if before.has(i):
				var angle := rad_to_deg(turn.angle_to(before[i]))
				if angle > (worst_of.get(i, [0.0]) as Array)[0]:
					worst_of[i] = [angle, t]
				if angle > fastest[0]:
					fastest = [angle, skeleton.get_bone_name(i), t]
			before[i] = turn
			var at: Vector3 = skeleton.global_transform * _global(skeleton, i).origin
			if skeleton.get_bone_parent(i) < 0 and skeleton.get_bone_name(i) != "Hips":
				continue                   # la radice sta dove scende, per terra
			if ["Cloth", "Gown", "Train", "Rod", "Rope", "Links", "Hair"].any(func(what: String) -> bool: return skeleton.get_bone_name(i).begins_with(what)):
				continue                   # quello che pende: seduto sta sotto di lui, dentro la vasca. La verga del Veglio: è per terra lì accanto
			var over: float = at.y - (rise.INSIDE.y * size.y if at.z < rise.INSIDE.z * size.z else 0.0)
			if over < low[0]:
				low = [over, skeleton.get_bone_name(i), t]
			if frame == 0:
				if at.y > inside[0]:
					inside = [at.y, skeleton.get_bone_name(i)]
				if absf(at.z) > ends[0]:
					ends = [absf(at.z), skeleton.get_bone_name(i)]
		for foot: String in stands:
			for span: Vector2 in stands[foot]:
				if t >= rise.when(span.x) and t <= rise.when(span.y):
					var at: Vector3 = skeleton.global_transform * _global(skeleton, skeleton.find_bone(foot)).origin
					if not planted.has([foot, span]):
						planted[[foot, span]] = at
					slip = maxf(slip, at.distance_to(planted[[foot, span]]))
	_check(fastest[0] < SNAP, "  niente scatti (al più %.0f° in 1/30 s: %s a %.2f s)" % fastest)
	if fastest[0] >= SNAP:
		for i: int in worst_of:
			if worst_of[i][0] >= SNAP:
				print("       %s %.0f° a %.2f s" % [skeleton.get_bone_name(i), worst_of[i][0], worst_of[i][1]])
	_check(slip < SLIP, "  i piedi appoggiati non scivolano (%.0f mm)" % (slip * 1000.0))
	_check(low[0] > -0.03, "  niente sotto il pavimento (%.3f m: %s a %.2f s)" % low)
	_check(inside[0] < rise.OUTSIDE.y * size.y + 0.02 and ends[0] < rise.OUTSIDE.z * size.z, "  chiuso ci sta dentro (alto %.2f m: %s; lungo %.2f: %s)" % (inside + ends))
	var off := 0.0
	var idle: Animation = who.idle_clip()
	for track in idle.get_track_count():
		var bone := skeleton.find_bone(idle.track_get_path(track).get_concatenated_subnames())
		if bone >= 0 and idle.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			off = maxf(off, rad_to_deg(skeleton.get_bone_pose_rotation(bone).angle_to(idle.rotation_track_interpolate(track, 0.0))))
	_check(off < 1.0, "  finisce nel suo fermo (%.1f°)" % off)
	who.queue_free()
	await process_frame


## Composta osso per osso: qui, senza fotogrammi, get_bone_global_pose resta indietro.
func _global(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var parent := skeleton.get_bone_parent(bone)
	return (_global(skeleton, parent) if parent >= 0 else Transform3D.IDENTITY) * skeleton.get_bone_pose(bone)


## La sala del Gelo: il PG sta proprio dove il re scende.
func _hall(world: Node3D) -> void:
	var save: Node = root.get_node("SaveGame")
	save.path = "user://test_coffin/character.json"
	save.enabled = false
	var player = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	await process_frame
	load("res://game/world/barrow/barrow.gd").next_seed = 5
	var map = load("res://game/world/barrow/barrow_frost.tscn").instantiate()
	world.add_child(map)
	map.enter(player)
	player.health.invulnerable = true
	for i in map.rooms.size() - 1:
		if map.doors[i]:
			map.doors[i].open(true)
	map.here = map.rooms.size() - 1
	map._show_rooms()
	var hall = map.hall
	var king = hall.king
	var layer: int = king.collision_layer
	var rose := []
	hall.king_rose.connect(func(who: Node3D) -> void: rose.append(who))
	player.global_position = hall.coffin.to_global(Vector3(0.0, 0.1, hall.coffin._rise.out))
	_check(not king.visible and not king.is_in_group(&"targets"), "sala: finché è chiuso il re non c'è")
	var frames := 0
	while king.process_mode == Node.PROCESS_MODE_DISABLED and frames < 1200:
		await physics_frame
		frames += 1
	for n in 12:
		await physics_frame
	_check(king.visible and king.collision_layer == 0 and not king.is_in_group(&"targets"), "  si alza: non ferma nessuno e non si può colpire")
	frames = 0
	while rose.is_empty() and frames < 1000:
		await physics_frame
		frames += 1
	_check(rose == [king] and king.collision_layer == layer and king.is_physics_processing() and king.is_in_group(&"targets"), "  sceso, combatte (%.1f s)" % (frames / 60.0))
	for n in 30:
		await physics_frame
	var apart := Vector2(player.global_position.x - king.global_position.x, player.global_position.z - king.global_position.z).length()
	_check(apart > 0.6 and player.global_position.y < 0.6, "  chi stava lì sotto non gli resta dentro (%.2f m)" % apart)
