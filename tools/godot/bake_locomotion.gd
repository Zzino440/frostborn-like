extends SceneTree
## Cuoce fermo, camminata e corsa del personaggio dalle azioni del .blend del corpo (Idle01, Walk01_naturale,
## Run01_naturale, dai pacchetti in HUMAN PACK/ → .glb in playground/sandbox/anim_candidates/locomotion/ importati col retarget di humanpack_bone_map.tres)
## in clip .tres in loop accanto alla licenza, e stampa a che velocità scorre il piede in appoggio su questo corpo:
## è la velocità a cui camminata e corsa non scivolano (BodyProfile.walk_speed / jog_speed). Le versioni [RM] del pacchetto
## avanzano a 2,0 e 4,0 m/s. La corsa si cuoce rallentata (PLAYBACK, ~170 passi al minuto) e con la falcata accorciata in
## tools/blender/naturalize_locomotion.py (stride): insieme danno la velocità del PG (player.gd speed, 3,2 m/s), così in
## gioco si vede la corsa pura. Controllo in gioco: tools/godot/check_locomotion.gd.
##
## Godot --headless --path . --script tools/godot/bake_locomotion.gd -- <profilo.tres>
const SRC := "res://playground/sandbox/anim_candidates/locomotion/humanpack_%s.glb"
const OUT := "res://assets/third_party/human_pack/locomotion_%s.tres"
const CLIPS := ["idle01", "walk01", "run01"]
const PLAYBACK := {"run01": 0.85}   ## clip → velocità di riproduzione cotta nella clip (1 = originale)


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var profile := load(OS.get_cmdline_user_args()[0]) as BodyProfile
	var model := profile.scene.instantiate() as Node3D
	root.add_child(model)
	var sk: Skeleton3D = model.get_node("%GeneralSkeleton")
	var player := AnimationPlayer.new()
	model.add_child(player)
	var library := AnimationLibrary.new()
	for clip_name: String in CLIPS:
		var source := load(SRC % clip_name) as AnimationLibrary
		var clip := source.get_animation(source.get_animation_list()[0]).duplicate(true) as Animation
		clip.loop_mode = Animation.LOOP_LINEAR
		for track in range(clip.get_track_count() - 1, -1, -1):
			if not str(clip.track_get_path(track)).begins_with("%GeneralSkeleton:"):
				clip.remove_track(track)   # trasformazione dell'oggetto "Rig": sul corpo non esiste
		if clip_name != "idle01":
			_drop_held_frame(clip)
		var playback: float = PLAYBACK.get(clip_name, 1.0)
		for track in clip.get_track_count():
			for key in range(clip.track_get_key_count(track) - 1, -1, -1):   # dall'ultima: i tempi crescono senza scavalcarsi
				clip.track_set_key_time(track, key, clip.track_get_key_time(track, key) / playback)
		clip.length /= playback
		ResourceSaver.save(clip, OUT % clip_name)
		library.add_animation(clip_name, clip)
	player.add_animation_library(&"", library)
	for clip_name: String in CLIPS:
		player.play(clip_name)
		print("LOCO %s  %.2f s  piede in appoggio %.2f m/s" % [OUT % clip_name, library.get_animation(clip_name).length, _stance_speed(player, sk)])
	quit()


## I .glb arrivano con le chiavi da 1/30 s e l'import ne aggiunge una uguale a 0: la posa restava ferma un fotogramma
## a ogni giro. Qui il ciclo parte dalla prima chiave vera (l'ultima è già uguale alla prima) e dura 1/30 s in meno.
func _drop_held_frame(clip: Animation) -> void:
	const FRAME := 1.0 / 30.0
	for track in clip.get_track_count():
		if clip.track_get_key_count(track) > 1 and clip.track_get_key_time(track, 1) < FRAME * 1.5:
			clip.track_remove_key(track, 0)
		for key in clip.track_get_key_count(track):   # dalla prima: i tempi calano senza scavalcarsi
			clip.track_set_key_time(track, key, maxf(clip.track_get_key_time(track, key) - FRAME, 0.0))
	clip.length -= FRAME


## Mediana della velocità orizzontale del piede rispetto al bacino nei campioni in cui la sua punta tocca terra.
func _stance_speed(player: AnimationPlayer, sk: Skeleton3D) -> float:
	const STEPS := 200
	var dt := player.current_animation_length / STEPS
	var samples := []
	for i in STEPS + 1:
		player.seek(i * dt, true)
		var sample := {}
		for bone in ["Hips", "LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
			sample[bone] = sk.get_bone_global_pose(sk.find_bone(bone)).origin
		samples.append(sample)
	var ground := INF
	for sample in samples:
		ground = minf(ground, minf(sample["LeftToes"].y, sample["RightToes"].y))
	var speeds := []
	for i in range(1, samples.size()):
		for side in ["Left", "Right"]:
			if samples[i][side + "Toes"].y - ground < 0.015:
				var step: Vector3 = (samples[i][side + "Foot"] - samples[i]["Hips"]) - (samples[i - 1][side + "Foot"] - samples[i - 1]["Hips"])
				speeds.append(Vector2(step.x, step.z).length() / dt)
	speeds.sort()
	return speeds[speeds.size() / 2] if speeds else 0.0
