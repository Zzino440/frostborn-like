extends SceneTree
## Cuoce il morso del lupo: il modello Meshy non ha un attacco né l'osso della mascella, quindi è un affondo
## (carica indietro col collo alzato, scatto in avanti con la testa che si abbassa e le orecchie indietro, ritorno).
## Parte dal primo fotogramma di `wolf_idle` per tutte le ossa e aggiunge le rotazioni nello spazio dello scheletro
## attorno all'asse laterale X (+ = muso verso il basso): base * (G⁻¹ · R · G), G = rotazione globale dell'osso a riposo.
## Stampa l'istante dell'impatto (per EnemyData.windup).
##
## Godot --headless --path . --script tools/godot/bake_wolf_bite.gd -- <modello.glb> <out.tres>

const BASE_CLIP := "wolf_idle"
const LENGTH := 0.8
const IMPACT := 0.38
## istante → {osso: gradi attorno a X}; ogni osso toccato torna alla base a 0 e a LENGTH
const POSES := {
	0.25: {"neck_01": -6.0, "neck1": -5.0, "head": -4.0, "chest": -3.0, "ear.L": -25.0, "ear.R": -25.0},
	IMPACT: {"neck_01": 6.0, "neck1": 4.0, "head": 12.0, "chest": 4.0, "ear.L": -45.0, "ear.R": -45.0},
	0.55: {"neck_01": 4.0, "neck1": 3.0, "head": 8.0, "chest": 2.0, "ear.L": -30.0, "ear.R": -30.0},
}
## istante → spostamento di `root` (m, spazio dello scheletro: +Z = avanti; misure per il lupo in scala di gioco ×1,5)
const ROOT_MOVE := {
	0.25: Vector3(0.0, -0.06, -0.12),
	IMPACT: Vector3(0.0, -0.015, 0.21),
	0.55: Vector3(0.0, 0.0, 0.09),
}


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	var model := (load(args[0]) as PackedScene).instantiate()
	root.add_child(model)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var base := player.get_animation(BASE_CLIP)
	var prefix := str(model.get_path_to(sk)) + ":"

	# Posa di partenza sullo scheletro, per le rotazioni globali delle ossa
	var base_rot := {}
	var base_pos := {}
	for t in base.get_track_count():
		var bone := str(base.track_get_path(t)).trim_prefix(prefix)
		var b := sk.find_bone(bone)
		if b < 0:
			continue
		if base.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			base_rot[bone] = base.rotation_track_interpolate(t, 0.0)
			sk.set_bone_pose_rotation(b, base_rot[bone])
		elif base.track_get_type(t) == Animation.TYPE_POSITION_3D:
			base_pos[bone] = base.position_track_interpolate(t, 0.0)
			sk.set_bone_pose_position(b, base_pos[bone])
	sk.force_update_all_bone_transforms()

	var clip := Animation.new()
	clip.length = LENGTH
	for bone: String in base_rot:
		var tr := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(tr, prefix + bone)
		var g := sk.get_bone_global_pose(sk.find_bone(bone)).basis.get_rotation_quaternion()
		clip.rotation_track_insert_key(tr, 0.0, base_rot[bone])
		for time: float in POSES:
			if POSES[time].has(bone):
				var r := Quaternion(Vector3.RIGHT, deg_to_rad(POSES[time][bone]))
				clip.rotation_track_insert_key(tr, time, base_rot[bone] * (g.inverse() * r * g))
		clip.rotation_track_insert_key(tr, LENGTH, base_rot[bone])
	for bone: String in base_pos:
		var tr := clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(tr, prefix + bone)
		clip.position_track_insert_key(tr, 0.0, base_pos[bone])
		if bone == "root":
			for time: float in ROOT_MOVE:
				clip.position_track_insert_key(tr, time, base_pos[bone] + ROOT_MOVE[time])
		clip.position_track_insert_key(tr, LENGTH, base_pos[bone])
	var err := ResourceSaver.save(clip, args[1])
	print("BITE saved=%s err=%d length=%.2f impact_time=%.2f tracks=%d" % [args[1], err, LENGTH, IMPACT, clip.get_track_count()])
	quit()
