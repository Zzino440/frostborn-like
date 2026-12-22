extends SceneTree
## Misura la locomozione come la vede il gioco: il vero AnimationTree di CharacterModel a una velocità data.
## Stampa la velocità del piede in appoggio (deve essere uguale alla velocità di movimento, altrimenti il piede scivola),
## il rimbalzo del bacino, la torsione del petto e le clip con un fotogramma fermo all'inizio del ciclo.
##
## Godot --headless --path . --script tools/godot/check_locomotion.gd -- <profilo.tres> [velocità m/s, predefinita 3.2]
const STEP := 0.005
const SECONDS := 3.0


func _init() -> void:
	_check.call_deferred()


func _check() -> void:
	var args := OS.get_cmdline_user_args()
	var speed := float(args[1]) if args.size() > 1 else 3.2
	var appearance := CharacterAppearance.new()
	appearance.body = load(args[0]) as BodyProfile
	var model := CharacterModel.new()
	model.appearance = appearance
	root.add_child(model)
	var sk := model.skeleton
	var tree := model._tree
	model.set_move_speed(speed)
	model._process(1.0)   # la posa raggiunge la velocità
	tree.advance(1.0)   # la fusione va a regime

	var samples := []
	for i in int(SECONDS / STEP):
		tree.advance(STEP)
		var sample := {}
		for bone in ["Hips", "LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
			sample[bone] = sk.get_bone_global_pose(sk.find_bone(bone)).origin
		sample["chest"] = sk.get_bone_global_pose(sk.find_bone("Chest")).basis.get_euler().y
		samples.append(sample)

	var ground := INF
	var hips := Vector2(INF, -INF)
	var chest := Vector2(INF, -INF)
	for sample in samples:
		ground = minf(ground, minf(sample["LeftToes"].y, sample["RightToes"].y))
		hips = Vector2(minf(hips.x, sample["Hips"].y), maxf(hips.y, sample["Hips"].y))
		chest = Vector2(minf(chest.x, sample["chest"]), maxf(chest.y, sample["chest"]))
	var speeds := []
	for i in range(1, samples.size()):
		for side in ["Left", "Right"]:
			if samples[i][side + "Toes"].y - ground < 0.015:
				var step: Vector3 = (samples[i][side + "Foot"] - samples[i]["Hips"]) - (samples[i - 1][side + "Foot"] - samples[i - 1]["Hips"])
				speeds.append(Vector2(step.x, step.z).length() / STEP)
	speeds.sort()
	var stance: float = speeds[speeds.size() / 2] if speeds else 0.0
	var body := appearance.body
	print("LOCO a %.2f m/s: piede in appoggio %.2f m/s (scarto %+.2f), peso corsa %.2f, rimbalzo bacino %.1f cm, torsione petto %.1f°" % [
		speed, stance, stance - speed, clampf((speed - body.walk_speed) / (body.jog_speed - body.walk_speed), 0.0, 1.0),
		(hips.y - hips.x) * 100.0, rad_to_deg(chest.y - chest.x)])
	for clip: Animation in [body.walk, body.run]:
		var held := clip.get_track_count() > 0
		for track in clip.get_track_count():   # solo le tracce con una chiave per fotogramma (le dita ne hanno poche)
			if clip.track_get_key_count(track) > 2 and clip.track_get_key_time(track, 1) < 0.05 and not clip.track_get_key_value(track, 0).is_equal_approx(clip.track_get_key_value(track, 1)):
				held = false
		print("LOCO %s  %.3f s  %s" % [clip.resource_path.get_file(), clip.length, "FOTOGRAMMA FERMO a inizio ciclo" if held else "ciclo continuo"])
	quit()
