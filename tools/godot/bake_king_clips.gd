extends SceneTree
## Cuoce i gesti dei re dei tumuli e delle guardie con lo scudo (docs/dungeon.md → «I gesti dei re»), l'affondo del draugr e il
## barcollare di chi viene schivato (docs/combat.md): uno per mossa, a pose chiave con gesture_rig.gd. Niente crediti, niente Blender.
##   timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_king_clips.gd -- [--only=howl,swipe] [--body=lord|guard|human|draugr]
## `impact` = secondo in cui il colpo arriva: lo stesso di `windup` nelle mosse (test_king_moves.gd lo controlla), scritto vicino
## all'avviso perché il gesto giri alla sua velocità. Un gesto con `mirror` esce due volte, dalle due mani (`_b`).
## `cues` = gli istanti in cui il corpo fa qualcosa che si deve vedere (nocche a terra, piede che raspa, mano che lancia): [secondo,
## cosa, osso]. Finiscono nella clip (meta `cues`) e li disegna LordKing (Enemy.cue).

const Rig := preload("res://tools/godot/gesture_rig.gd")
const BODIES := {
	lord = {scene = "res://assets/creatures/lord/creature_lord_base_model_v01.glb", clips = "res://assets/creatures/lord/creature_lord_base_clips_v01.tres",
			out = "res://assets/creatures/lord/creature_lord_base_%s_v01.tres"},
	guard = {scene = "res://assets/characters/human/body/char_body_base_male_model_v10.glb", idle = "res://assets/third_party/human_pack/locomotion_idle01.tres",
			out = "res://assets/characters/human/poses/clip_shield_%s.tres"},
	human = {scene = "res://assets/characters/human/body/char_body_base_male_model_v10.glb", idle = "res://assets/third_party/human_pack/locomotion_idle01.tres",
			out = "res://assets/characters/human/poses/clip_%s.tres"},
	draugr = {scene = "res://assets/creatures/draugr/creature_draugr_base_model_v01.glb", clips = "res://assets/creatures/draugr/creature_draugr_base_clips_v01.tres",
			out = "res://assets/creatures/draugr/creature_draugr_base_%s_v01.tres"},
}
const SHIELD_ARMS := "res://assets/characters/human/poses/pose_arms_shield.tres"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only: PackedStringArray = []
	var body_only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
		elif arg.begins_with("--body="):
			body_only = arg.trim_prefix("--body=")
	for body: String in BODIES:
		if body_only and body != body_only:
			continue
		var kit: Dictionary = BODIES[body]
		var model: Node3D = load(kit.scene).instantiate()
		root.add_child(model)
		var idle: Animation = load(kit.idle) if kit.has("idle") else (load(kit.clips) as AnimationLibrary).get_animation(&"idle")
		if body == "guard":
			idle = _behind_shield(model, idle)
		var rig := Rig.new(model, idle)
		var recipes: Dictionary = call(body)
		for name: String in recipes:
			if only and not name in only:
				continue
			var it: Dictionary = recipes[name]
			_cook(rig, it, name, it.keys, kit.out)
			if it.get("mirror", false):
				_cook(rig, it, name + "_b", Rig.mirrored(it.keys), kit.out)
		model.free()
	quit()


## Le braccia di chi porta lo scudo (HumanoidModel.arms_pose): lo tiene davanti, dal mento alla coscia, e la spada gli resta di fianco,
## fuori dal bordo. Stampa anche come sta lo scudo nella mano, da copiare in `off_hand_at`. Restituisce il fermo di chi lo porta: i
## gesti partono da lì.
func _behind_shield(model: Node3D, idle: Animation) -> Animation:
	var rig := Rig.new(model, idle)
	var arm: Animation = rig.still({lh = near(0.26, 1.66, 0.48), lg = Rig.turned(v(-0.35, 0.05, 0.93), v(-0.93, 0, -0.35)), le = v(0.85, -0.5, -0.2),
			rh = near(-0.74, 1.52, 0.06), rg = Rig.turned(v(-0.10, -0.95, 0.28), v(0.97, -0.03, 0.24)), re = v(-0.6, 0.0, -0.8)})
	print("SCUDO off_hand_at = ", var_to_str(rig.in_hand("l", Transform3D(Basis.from_euler(Vector3(deg_to_rad(-6), deg_to_rad(8), 0)), v(0.01, 0.0, 0.08)))))
	print("SCUDO ", SHIELD_ARMS, "  ", error_string(ResourceSaver.save(arm, SHIELD_ARMS)))
	idle = idle.duplicate()
	for side: String in ["Left", "Right"]:
		load("res://game/world/enemies/humanoid_model.gd")._lay_pose(idle, arm, side)
	return idle


func _cook(rig: RefCounted, it: Dictionary, name: String, keys: Array, out: String) -> void:
	var loop: bool = it.get("loop", false)
	var length: float = keys[-1][0]
	var clip: Animation = rig.bake(length, rig.play(keys, it.get("hits", []), it.get("tense", []), true, loop),
			0.0 if loop else it.get("into", 0.12), 0.0 if loop else it.get("back", 0.25), loop, it.get("fps", Rig.FPS))
	clip.resource_name = name
	if it.has("impact"):
		clip.set_meta(&"impact", it.impact)
	if it.has("cues"):
		clip.set_meta(&"cues", it.cues.map(func(cue: Array) -> Array: return [cue[0], cue[1], _other(cue[2]) if name.ends_with("_b") else cue[2]]))
	var path := out % name
	var error := ResourceSaver.save(clip, path)
	print("CLIP %-14s %s  %d KB%s" % [name, rig.report, FileAccess.get_file_as_bytes(path).size() / 1024, "" if error == OK else "  ERRORE %d" % error])


static func _other(bone: StringName) -> StringName:
	var name := String(bone)
	return StringName(name.replace("Right", "Left") if name.begins_with("Right") else name.replace("Left", "Right"))


# --- scorciatoie --------------------------------------------------------------------------------------------------------------------------

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func arm(yaw: float, up: float, long: float) -> Dictionary:
	return Rig.arm(yaw, up, long)


static func along(yaw: float, up: float, roll := 0.0) -> Dictionary:
	return Rig.along(yaw, up, roll)


static func fixed(x: float, y: float, z: float) -> Dictionary:
	return Rig.fixed(x, y, z)


static func near(x: float, y: float, z: float) -> Dictionary:
	return Rig.near(x, y, z)


# --- i signori dei tumuli -----------------------------------------------------------------------------------------------------------------

func lord() -> Dictionary:
	var knuckles := Rig.set_down(v(0, -0.55, 0.85), v(0, -0.85, -0.5))      ## nocche a terra
	var out := {}

	# --- Vemund, la bestia ---
	# artigliata: si carica sulla gamba di dietro, passo avanti, la mano aperta attraversa tutto
	out.swipe = {impact = 0.85, mirror = true, hits = [[0.9, 0.5]], tense = [[0.42, 0.66]], keys = [
		[0.0, {}],
		[0.30, {p = v(-0.05, -0.08, -0.06), pr = v(-20, 6, -3), c = v(-20, 6, -4), h = v(-4, 4, 0), rh = arm(-100, 2, 0.74), rg = along(-100, 10), rc = 0.35, re = v(-0.5, 0.3, -0.8),
				lh = arm(28, -24, 0.62), lg = along(20, 0, 200), lc = 0.45, le = v(0.8, -0.3, -0.3)}],
		[0.60, {p = v(-0.09, -0.11, -0.12), pr = v(-34, 3, -4), c = v(-32, -4, -7), h = v(-8, 0, 0), rh = arm(-128, 26, 0.90), rg = along(-120, 40), rc = 0.3, rs = 8.0, lh = arm(18, -10, 0.70), rt = Vector2(-14, 0)}],
		[0.68, {rh = arm(-130, 28, 0.91), lf = v(0.02, 0.11, 0.10), lt = Vector2(4, -10)}],
		[0.78, {p = v(-0.02, -0.12, 0.04), pr = v(-12, 9, 0), c = v(-8, 8, 0), rh = arm(-78, 6, 0.98), rg = along(-88, 0), rc = 0.25, re = v(-0.7, 0.6, -0.3)}],
		[0.85, {p = v(0.04, -0.17, 0.17), pr = v(8, 13, 3), c = v(14, 17, 4), h = v(0, 7, 0), rh = arm(-14, -10, 0.99), rg = along(-24, -8), lf = v(0.04, 0, 0.34), lt = Vector2(8, 0), rt = Vector2(-10, 22), lh = arm(84, -34, 0.66)}],
		[0.95, {rh = arm(46, -26, 0.94), rg = along(44, -20), rs = 0.0, pr = v(24, 13, 4), c = v(30, 19, 5), h = v(5, 9, 0), lh = arm(116, -40, 0.66), rt = Vector2(-4, 34)}],
		[1.10, {p = v(0.05, -0.17, 0.16), rh = arm(60, -38, 0.82), rg = along(56, -40), rc = 0.5, pr = v(26, 12, 4), c = v(32, 17, 4)}],
		[1.32, {pr = v(12, 9, 2), c = v(12, 12, 1), rf = v(0, 0, 0), lf = v(0.04, 0, 0.34)}],
		[1.44, {lf = v(0.02, 0.07, 0.16), lt = Vector2(4, 6), rt = Vector2(0, 4)}],
		[1.65, {}]]}

	# urlo del branco: si raccoglie, poi il petto in fuori e la testa buttata all'indietro
	out.howl = {impact = 0.8, tense = [[0.72, 1.32]], cues = [[0.76, &"roar", &"Head"], [0.92, &"roar", &"Head"], [1.08, &"roar", &"Head"], [1.24, &"roar", &"Head"]], keys = [
		[0.0, {}],
		[0.32, {p = v(0, -0.20, 0.02), pr = v(0, 14, 0), c = v(0, 24, 0), h = v(0, 34, 0), rh = arm(-8, -52, 0.66), lh = arm(8, -52, 0.66), rc = 1.0, lc = 1.0, re = v(-0.9, 0.1, -0.3), le = v(0.9, 0.1, -0.3)}],
		[0.42, {p = v(0, -0.22, 0.02), c = v(0, 27, 0), h = v(0, 38, 0)}],
		[0.74, {p = v(0, -0.02, -0.04), pr = v(0, -7, 0), c = v(0, -25, 0), h = v(0, -56, 0), rh = arm(-126, -34, 0.94), lh = arm(126, -34, 0.94), rg = along(-120, -50, -60), lg = along(120, -50, 240), rc = 0.3, lc = 0.3,
				rs = 6.0, ls = 6.0, lf = v(0.05, 0, 0.10), rf = v(-0.05, 0, -0.06), rt = Vector2(-12, 0), lt = Vector2(12, 0), re = v(-0.6, 0.1, -0.8), le = v(0.6, 0.1, -0.8)}],
		[0.95, {p = v(0.02, 0.0, -0.05), c = v(3, -28, 2), h = v(5, -62, 3)}],
		[1.28, {p = v(-0.01, -0.01, -0.05), c = v(-3, -26, -2), h = v(-5, -58, -2), rh = arm(-122, -28, 0.95), lh = arm(122, -28, 0.95)}],
		[1.50, {pr = v(0, 4, 0), c = v(0, 4, 0), h = v(0, 6, 0), lf = v(0.03, 0.04, 0.05), rf = v(0, 0, 0)}],
		[1.72, {}]]}

	# si butta sulle nocche, raspa due volte col piede, si tira indietro come una molla
	out.charge = {impact = 0.95, back = 0.0, tense = [[0.70, 0.94]], hits = [[0.30, 0.5]],
			cues = [[0.29, &"knock", &"RightHand"], [0.30, &"knock", &"LeftHand"], [0.48, &"scrape", &"RightToes"], [0.71, &"scrape", &"RightToes"]], keys = [
		[0.0, {}],
		[0.14, {p = v(0, -0.16, 0.02), pr = v(0, 14, 0), c = v(0, 16, 0), h = v(0, 6, 0), rh = arm(-20, -30, 0.80), lh = arm(20, -30, 0.80)}],
		[0.30, {p = v(0, -0.60, 0.04), pr = v(0, 42, 0), c = v(0, 32, 0), h = v(0, 6, 0), rh = fixed(-0.46, 0.14, 0.92), lh = fixed(0.50, 0.14, 0.86), rg = knuckles, lg = knuckles, re = v(-0.8, 0.2, -0.6), le = v(0.8, 0.2, -0.6),
				rf = v(-0.04, 0, -0.08), rt = Vector2(-8, 24), lf = v(0.02, 0, -0.10), lt = Vector2(8, 16)}],
		[0.42, {rf = v(-0.04, 0.12, 0.10), rt = Vector2(-6, 30), h = v(0, 0, 0)}],
		[0.54, {rf = v(-0.05, 0.0, -0.40), rt = Vector2(-10, 44), p = v(0, -0.58, -0.02), c = v(-4, 33, 0)}],
		[0.64, {rf = v(-0.04, 0.12, 0.06), rt = Vector2(-6, 30)}],
		[0.76, {rf = v(-0.05, 0.0, -0.44), rt = Vector2(-10, 48), p = v(0, -0.63, -0.08), pr = v(0, 38, 0), c = v(4, 38, 0), h = v(0, -2, 0)}],
		[0.88, {p = v(0, -0.66, -0.13), pr = v(0, 36, 0), c = v(0, 41, 0), h = v(0, -3, 0)}],
		[0.95, {p = v(0, -0.52, 0.14), pr = v(0, 42, 0), c = v(0, 26, 0), rh = fixed(-0.44, 0.20, 1.02), lh = fixed(0.46, 0.20, 0.98)}],
		[1.05, {p = v(0, -0.42, 0.30), pr = v(0, 40, 0), c = v(0, 20, 0), rh = fixed(-0.40, 0.50, 1.42), lh = fixed(0.42, 0.50, 1.42)}]]}

	# a quattro zampe, a balzi: le mani toccano insieme, il corpo passa sopra, i piedi spingono
	out.charge_run = {loop = true, fps = 60.0, cues = [[0.03, &"knock", &"RightHand"], [0.04, &"knock", &"LeftHand"]], keys = [
		[0.0, {p = v(0, -0.58, 0.02), pr = v(0, 46, 0), c = v(0, 28, 0), h = v(0, 0, 0), rh = fixed(-0.38, 0.15, 1.14), lh = fixed(0.36, 0.15, 1.08), rg = knuckles, lg = knuckles, rc = 0.8, lc = 0.8,
				re = v(-0.8, 0.3, -0.5), le = v(0.8, 0.3, -0.5), rf = v(0.04, 0.36, -0.62), lf = v(-0.02, 0.38, -0.80), rt = Vector2(0, 62), lt = Vector2(0, 62)}],
		[0.09, {p = v(0, -0.54, 0.0), pr = v(0, 54, 0), c = v(0, 32, 0), rh = fixed(-0.40, 0.13, 0.62), lh = fixed(0.38, 0.13, 0.58), rf = v(0.05, 0.30, -0.10), lf = v(-0.05, 0.32, -0.28), rt = Vector2(0, 26), lt = Vector2(0, 26)}],
		[0.17, {p = v(0, -0.56, -0.02), pr = v(0, 48, 0), c = v(0, 40, 0), h = v(0, 4, 0), rh = fixed(-0.46, 0.28, 0.24), lh = fixed(0.46, 0.28, 0.20), rf = v(0.05, 0.04, 0.52), lf = v(-0.05, 0.04, 0.26), rt = Vector2(-4, -4), lt = Vector2(4, -4)}],
		[0.25, {p = v(0, -0.58, 0.0), pr = v(0, 38, 0), c = v(0, 34, 0), rh = fixed(-0.50, 0.58, 0.72), lh = fixed(0.50, 0.58, 0.70), rf = v(0.04, 0.0, -0.02), lf = v(-0.04, 0.0, -0.28), rt = Vector2(-4, 22), lt = Vector2(4, 22)}],
		[0.33, {p = v(0, -0.50, 0.04), pr = v(0, 38, 0), c = v(0, 24, 0), h = v(0, -2, 0), rh = fixed(-0.42, 0.44, 1.26), lh = fixed(0.40, 0.44, 1.22), rf = v(0.03, 0.10, -0.62), lf = v(-0.03, 0.10, -0.86), rt = Vector2(0, 58), lt = Vector2(0, 58)}],
		[0.40, {}]]}

	# pianta mani e piedi e scivola, poi si tira su
	out.brake = {into = 0.0, hits = [[0.06, 0.8]], cues = [[0.01, &"slide", &"Hips"], [0.02, &"skid", &"RightToes"], [0.07, &"skid", &"LeftToes"], [0.12, &"skid", &"RightHand"], [0.17, &"skid", &"LeftHand"]], keys = [
		[0.0, {p = v(0, -0.58, 0.12), pr = v(0, 44, 0), c = v(0, 28, 0), h = v(0, 4, 0), rh = fixed(-0.46, 0.14, 1.08), lh = fixed(0.46, 0.14, 1.02), rg = knuckles, lg = knuckles, re = v(-0.8, 0.3, -0.5), le = v(0.8, 0.3, -0.5),
				rf = v(-0.04, 0.02, 0.40), lf = v(0.04, 0.02, 0.36), rt = Vector2(-10, -16), lt = Vector2(10, -16)}],
		[0.14, {p = v(0, -0.72, -0.08), pr = v(0, 44, 0), c = v(0, 40, 0), h = v(0, 8, 0), rh = fixed(-0.50, 0.14, 0.82), lh = fixed(0.50, 0.14, 0.78), rf = v(-0.05, 0, 0.36), lf = v(0.06, 0, 0.30), rt = Vector2(-12, -6), lt = Vector2(12, -6)}],
		[0.34, {p = v(0, -0.62, -0.10), pr = v(0, 34, 0), c = v(0, 40, 0), h = v(4, 4, 0), rh = fixed(-0.56, 0.32, 0.70), lh = fixed(0.54, 0.16, 0.72), rt = Vector2(-10, 0), lt = Vector2(10, 0)}],
		[0.56, {p = v(0, -0.22, -0.04), pr = v(-4, 12, 0), c = v(-6, 20, 0), rh = arm(-30, -50, 0.86), lh = arm(26, -46, 0.80), rf = v(-0.05, 0, 0.36), lf = v(0.04, 0.06, 0.16)}],
		[0.70, {lf = v(0, 0, 0), rf = v(-0.04, 0.07, 0.20)}],
		[0.84, {rf = v(0, 0, 0)}],
		[1.10, {}]]}

	# contro un muro: rimbalza, si tiene la testa
	out.crash = {into = 0.0, hits = [[0.02, 1.4]], keys = [
		[0.0, {p = v(0, -0.26, 0.10), pr = v(0, 22, 0), c = v(0, 16, 0), h = v(0, 10, 0), rh = near(-0.42, 1.80, 0.62), lh = near(0.42, 1.80, 0.62), rc = 0.4, lc = 0.4, re = v(-0.9, -0.2, 0.0), le = v(0.9, -0.2, 0.0), rf = v(0, 0, 0.22), lf = v(0, 0, 0.26), rt = Vector2(0, 20)}],
		[0.12, {p = v(0.03, -0.16, -0.20), pr = v(-4, -8, 4), c = v(10, -22, 8), h = v(-12, -26, 12), rh = arm(-96, 18, 0.86), lh = arm(104, 4, 0.82), rf = v(-0.02, 0.05, -0.04)}],
		[0.26, {rf = v(-0.06, 0, -0.30), rt = Vector2(-14, 0), p = v(0.0, -0.22, -0.26), pr = v(-6, 2, -4), c = v(-4, 8, -4), h = v(10, 22, -10), rh = near(-0.30, 1.95, 0.40), rc = 0.3, lh = arm(60, -36, 0.76)}],
		[0.48, {p = v(0, -0.20, -0.22), c = v(-2, 16, 2), h = v(-14, 26, 10), rh = near(-0.20, 2.05, 0.42), rg = Rig.turned(v(0.5, 0.8, 0.0), v(0.6, -0.2, -0.7)), lf = v(0, 0, 0.26)}],
		[0.62, {lf = v(0, 0.06, 0.10), h = v(10, 16, -6)}],
		[0.76, {lf = v(0, 0, 0), p = v(0, -0.12, -0.14), h = v(-4, 8, 2), rh = near(-0.42, 1.80, 0.46)}],
		[0.92, {rf = v(-0.03, 0.06, -0.14)}],
		[1.18, {}]]}

	# contro un pilastro, che crolla: rimbalza, barcolla indietro, va giù su un ginocchio con una mano a terra e l'altra sulla testa; la
	# scrolla due volte, si tira su. Lungo quanto resta stordito (LordKing.STUNNED)
	out.stun = {into = 0.0, hits = [[0.02, 1.6], [0.62, 0.7]], cues = [[0.60, &"knock", &"LeftHand"], [1.62, &"scrape", &"RightToes"]], keys = [
		[0.0, {p = v(0, -0.26, 0.10), pr = v(0, 22, 0), c = v(0, 16, 0), h = v(0, 10, 0), rh = near(-0.42, 1.80, 0.62), lh = near(0.42, 1.80, 0.62), rc = 0.4, lc = 0.4, re = v(-0.9, -0.2, 0.0), le = v(0.9, -0.2, 0.0), rf = v(0, 0, 0.22), lf = v(0, 0, 0.26), rt = Vector2(0, 20)}],
		[0.11, {p = v(0.03, -0.14, -0.24), pr = v(-4, -12, 4), c = v(12, -26, 9), h = v(-14, -30, 14), rh = arm(-98, 22, 0.90), lh = arm(106, 8, 0.86), rf = v(-0.02, 0.06, -0.06)}],
		[0.24, {rf = v(-0.07, 0, -0.36), rt = Vector2(-14, 0), p = v(0.0, -0.26, -0.34), pr = v(-8, 4, -5), c = v(-6, 10, -6), h = v(12, 20, -12), rh = near(-0.30, 1.95, 0.40), rc = 0.3, lh = arm(66, -20, 0.80)}],
		[0.36, {lf = v(0.03, 0.09, 0.04), lt = Vector2(6, 8), p = v(-0.03, -0.36, -0.38), c = v(-2, 16, -2)}],
		[0.46, {lf = v(0.05, 0, -0.06), lt = Vector2(10, 0)}],
		[0.62, {p = v(0.02, -0.74, -0.34), pr = v(4, 26, 3), c = v(4, 30, 6), h = v(-8, 42, 8), rh = near(-0.18, 2.04, 0.44), rg = Rig.turned(v(0.5, 0.8, 0.0), v(0.6, -0.2, -0.7)),
				lh = fixed(0.52, 0.14, 0.42), lg = knuckles, rf = v(-0.07, 0.02, -0.66), rt = Vector2(-8, 58)}],
		[0.80, {p = v(0.02, -0.70, -0.33), c = v(3, 27, 5), h = v(-4, 36, 4)}],
		[0.98, {h = v(16, 34, -8), c = v(6, 28, 4)}],
		[1.14, {h = v(-16, 36, 9), c = v(-1, 29, 6)}],
		[1.28, {h = v(12, 30, -6), c = v(4, 27, 4)}],
		[1.44, {p = v(0.02, -0.68, -0.30), h = v(-2, 26, 2), c = v(2, 26, 3), rh = near(-0.34, 1.84, 0.46)}],
		[1.58, {p = v(0.01, -0.60, -0.22), pr = v(0, 28, 0), h = v(0, 12, 0), rh = arm(-24, -52, 0.80)}],
		[1.74, {rf = v(-0.05, 0.10, -0.24), rt = Vector2(-6, 30), p = v(0, -0.42, -0.12), pr = v(0, 22, 0), c = v(0, 22, 0)}],
		[1.88, {rf = v(-0.02, 0.0, 0.02), rt = Vector2(-2, 0), p = v(0, -0.24, -0.05), pr = v(0, 14, 0), c = v(0, 18, 0), h = v(0, 6, 0), lh = arm(22, -48, 0.82), rh = arm(-26, -46, 0.82)}],
		[2.02, {lf = v(0.02, 0.05, -0.02), lt = Vector2(4, 0)}],
		[2.25, {}]]}

	# passa di fase: due pugni sul petto, poi le braccia aperte e il ruggito addosso a chi ha davanti
	out.rage = {hits = [[0.30, 0.5], [0.52, 0.6]], tense = [[0.74, 1.10]],
			cues = [[0.30, &"bang", &"RightHand"], [0.52, &"bang", &"LeftHand"], [0.80, &"burst", &"Head"], [0.94, &"roar", &"Head"], [1.08, &"roar", &"Head"]], keys = [
		[0.0, {}],
		[0.18, {p = v(0, 0.0, -0.06), pr = v(0, -4, 0), c = v(-6, -12, 0), h = v(0, -10, 0), rh = arm(-60, -6, 0.62), lh = near(0.24, 1.72, 0.46), lg = Rig.turned(v(-0.9, 0.2, 0.3), v(-0.2, 0, -1)), rg = along(10, 0, 40), re = v(-0.9, 0.3, 0.1), le = v(0.9, 0.3, 0.1)}],
		[0.30, {c = v(6, -8, 0), rh = near(-0.20, 1.72, 0.46), rg = Rig.turned(v(0.9, 0.2, 0.3), v(0.2, 0, -1)), lh = arm(60, -6, 0.62)}],
		[0.52, {c = v(-6, -8, 0), lh = near(0.20, 1.72, 0.46), rh = arm(-64, -4, 0.62)}],
		[0.64, {p = v(0, -0.02, -0.08), c = v(0, -16, 0), h = v(0, -22, 0), rh = arm(-80, -10, 0.72), lh = arm(80, -10, 0.72)}],
		[0.82, {p = v(0, -0.18, 0.12), pr = v(0, 14, 0), c = v(0, 20, 0), h = v(0, -2, 0), rh = arm(-98, -8, 0.95), lh = arm(98, -8, 0.95), rg = along(-90, 10, -30), lg = along(90, 10, 210), rc = 0.25, lc = 0.25, rs = 6.0, ls = 6.0, lf = v(0.05, 0, 0.22), lt = Vector2(10, 0),
				re = v(-0.3, 0.5, -0.8), le = v(0.3, 0.5, -0.8)}],
		[1.08, {p = v(0, -0.19, 0.13), c = v(3, 22, 1), h = v(4, -4, 2)}],
		[1.22, {lf = v(0.03, 0.06, 0.10)}],
		[1.45, {}]]}

	# --- Ketill, il fabbro ---
	# manrovescio: il pugno parte dalla spalla opposta e spazza in fuori, col dorso
	out.backhand = {impact = 0.85, mirror = true, hits = [[0.9, 0.5]], tense = [[0.44, 0.68]], keys = [
		[0.0, {}],
		[0.30, {p = v(0.05, -0.08, -0.04), pr = v(20, 6, 3), c = v(22, 8, 4), h = v(4, 4, 0), rh = near(0.22, 1.70, 0.52), rg = Rig.turned(v(0.8, 0.5, 0.2), v(0.1, 0.1, -1)), re = v(-0.5, 0.2, 0.9), lh = arm(70, -40, 0.66), le = v(0.8, 0, -0.6)}],
		[0.62, {p = v(0.08, -0.12, -0.08), pr = v(34, 5, 4), c = v(34, 6, 8), h = v(8, 2, 0), rh = near(0.40, 1.92, 0.46), rg = Rig.turned(v(0.7, 0.7, 0.0), v(0.1, 0.1, -1)), rs = 6.0, lh = arm(104, -34, 0.72), rf = v(0, 0, 0), rt = Vector2(0, 0), lt = Vector2(10, 0)}],
		[0.70, {rf = v(-0.02, 0.10, 0.16), rt = Vector2(-4, -8)}],
		[0.79, {p = v(0.0, -0.13, 0.05), pr = v(12, 10, 0), c = v(14, 12, 2), rh = arm(46, 4, 0.88), rg = along(50, 6), re = v(-0.6, 0.7, 0.2)}],
		[0.85, {p = v(-0.05, -0.18, 0.20), pr = v(-2, 13, -3), c = v(-2, 16, -4), h = v(0, 7, 0), rh = arm(20, -4, 0.99), rg = along(24, -2), rf = v(-0.05, 0, 0.44), rt = Vector2(-14, 0), lt = Vector2(8, 20), re = v(-0.4, 0.8, -0.4), lh = arm(60, -46, 0.7)}],
		[0.97, {rh = arm(-68, -4, 0.98), rg = along(-64, -2), rs = 0.0, pr = v(-22, 12, -4), c = v(-28, 16, -5), h = v(-4, 9, 0), lh = arm(30, -40, 0.66), lt = Vector2(6, 32)}],
		[1.10, {p = v(-0.06, -0.17, 0.15), rh = arm(-98, -14, 0.94), rg = along(-94, -10), pr = v(-25, 11, -4), c = v(-31, 14, -4)}],
		[1.32, {pr = v(-10, 8, -1), c = v(-12, 11, -1), lf = v(0, 0, 0), rf = v(-0.05, 0, 0.44)}],
		[1.45, {rf = v(-0.03, 0.08, 0.20), rt = Vector2(-4, 6), lt = Vector2(0, 4)}],
		[1.65, {}]]}

	# pugno a martello: la mano di qua prende la mira come con la tenaglia, l'altra cala dall'alto sull'incudine
	out.hammer = {impact = 1.15, mirror = true, hits = [[1.15, 1.5]], tense = [[0.62, 0.92]], cues = [[0.56, &"gather", &"RightHand"], [0.74, &"gather", &"RightHand"]], keys = [
		[0.0, {}],
		[0.34, {p = v(-0.04, -0.10, -0.04), pr = v(-14, 8, 0), c = v(-14, 8, -4), h = v(0, 8, 0), rh = arm(-70, -10, 0.72), re = v(-0.8, 0.2, -0.5), lh = arm(6, -32, 0.90), lg = Rig.turned(v(0, -0.4, 0.9), v(-0.3, -0.9, -0.3)), lc = 0.2, le = v(0.8, -0.3, -0.3)}],
		[0.78, {p = v(-0.05, 0.0, -0.12), pr = v(-22, -6, -4), c = v(-22, -16, -10), h = v(-2, 6, 0), rh = arm(-66, 74, 0.86), rg = Rig.turned(v(-0.1, 0.9, -0.5), v(0.6, 0.3, 0.7)), rs = 16.0, re = v(-0.9, 0.0, 0.4), lh = arm(4, -22, 0.96)}],
		[0.94, {p = v(-0.04, 0.02, -0.13), c = v(-23, -19, -11), rh = arm(-64, 80, 0.86), lf = v(0.03, 0.12, 0.10), lt = Vector2(6, -8)}],
		[1.06, {p = v(0.0, -0.22, 0.08), pr = v(-4, 16, 0), c = v(0, 14, -8), rh = arm(-14, 34, 0.96), rg = Rig.turned(v(0, 0.5, 0.9), v(1, 0.1, 0)), rs = 6.0}],
		[1.15, {p = v(0.02, -0.60, 0.20), pr = v(6, 40, 0), c = v(16, 40, -12), h = v(0, 18, 0), rh = fixed(-0.14, 0.17, 1.08), rg = Rig.set_down(v(0.15, -0.35, 0.9), v(1, 0, -0.1)), re = v(-0.9, 0.4, -0.2), rs = 0.0,
				lh = near(0.62, 1.30, 0.55), lg = null, lc = 0.6, lf = v(0.05, 0, 0.34), lt = Vector2(10, 0), rt = Vector2(-12, 34)}],
		[1.24, {p = v(0.02, -0.63, 0.20), c = v(17, 43, -12), h = v(0, 24, 0)}],
		[1.55, {p = v(0.01, -0.57, 0.17), pr = v(4, 37, 0), c = v(12, 38, -9), h = v(0, 6, 0), rh = fixed(-0.16, 0.18, 1.04), rg = Rig.set_down(v(0.1, -0.35, 0.9), v(1, 0, -0.1)), lf = v(0.05, 0, 0.34)}],
		[1.88, {p = v(0, -0.22, 0.06), pr = v(0, 14, 0), c = v(2, 18, 0), rh = arm(-24, -40, 0.80), lf = v(0.05, 0, 0.34), rt = Vector2(-6, 8)}],
		[2.04, {lf = v(0.03, 0.08, 0.14)}],
		[2.18, {lf = v(0, 0, 0)}],
		[2.40, {}]]}

	# soffia il fuoco: petto pieno, testa indietro, poi tutto il corpo dietro al fiato
	out.flame = {impact = 1.1, hits = [[1.1, 0.7]], tense = [[0.72, 1.02], [1.14, 1.72]],
			cues = [[0.42, &"gather", &"Head"], [0.58, &"gather", &"Head"], [0.74, &"gather", &"Head"], [1.12, &"roar", &"Head"], [1.22, &"roar", &"Head"], [1.32, &"roar", &"Head"], [1.42, &"roar", &"Head"], [1.52, &"roar", &"Head"]], keys = [
		[0.0, {}],
		[0.24, {p = v(0, -0.10, 0.04), pr = v(0, 10, 0), c = v(0, 14, 0), h = v(0, 18, 0), rh = arm(-30, -56, 0.78), lh = arm(30, -56, 0.78)}],
		[0.78, {p = v(0, 0.02, -0.12), pr = v(0, -10, 0), c = v(0, -22, 0), h = v(0, -30, 0), rh = arm(-136, -34, 0.80), lh = arm(136, -34, 0.80), rs = 8.0, ls = 8.0, re = v(-0.6, 0.2, -0.8), le = v(0.6, 0.2, -0.8)}],
		[0.94, {p = v(0, 0.03, -0.14), c = v(0, -25, 0), h = v(0, -34, 0), lf = v(0.02, 0.06, 0.08)}],
		[1.10, {p = v(0, -0.24, 0.18), pr = v(0, 20, 0), c = v(0, 32, 0), h = v(0, 14, 0), rh = arm(-142, 4, 0.90), lh = arm(142, 4, 0.90), rs = 0.0, ls = 0.0, lf = v(0.05, 0, 0.32), lt = Vector2(8, 0), rt = Vector2(-10, 24)}],
		[1.20, {p = v(0, -0.27, 0.20), c = v(0, 36, 0), h = v(-8, 15, 0)}],
		[1.45, {c = v(4, 35, 0), h = v(10, 14, 0)}],
		[1.70, {p = v(0, -0.25, 0.19), pr = v(0, 19, 0), c = v(-2, 32, 0), h = v(-6, 15, 0), rh = arm(-136, -4, 0.88), lh = arm(136, -4, 0.88), lf = v(0.05, 0, 0.32), rt = Vector2(-8, 22)}],
		[1.92, {p = v(0, -0.12, 0.06), pr = v(0, 8, 0), c = v(0, 14, 0), h = v(0, 10, 0), rt = Vector2(0, 4)}],
		[2.04, {lf = v(0.02, 0.07, 0.14)}],
		[2.14, {lf = v(0, 0, 0)}],
		[2.32, {}]]}

	# raccoglie le braci da terra e le lancia in aria, una per colpo: ognuna parte 0,4 s prima di cadere
	out.embers = {impact = 1.15, cues = [[0.30, &"knock", &"RightHand"], [0.38, &"scoop", &"RightHand"], [0.40, &"scoop", &"LeftHand"], [0.76, &"throw", &"RightHand"], [1.31, &"throw", &"LeftHand"], [1.86, &"throw", &"RightHand"]], keys = [
		[0.0, {}],
		[0.30, {p = v(0, -0.62, 0.04), pr = v(0, 42, 0), c = v(-6, 38, 0), h = v(0, 28, 0), rh = fixed(-0.40, 0.17, 0.84), lh = fixed(0.36, 0.17, 0.90), rg = Rig.set_down(v(0.2, -0.5, 0.8), v(0.5, 0.2, 0.3)), lg = Rig.set_down(v(-0.2, -0.5, 0.8), v(-0.5, 0.2, 0.3)), rc = 0.35, lc = 0.35,
				re = v(-0.9, 0.2, -0.3), le = v(0.9, 0.2, -0.3)}],
		[0.40, {rh = fixed(-0.24, 0.16, 0.92), lh = fixed(0.20, 0.16, 0.96), rc = 0.7, lc = 0.7, p = v(0, -0.62, 0.04), pr = v(0, 42, 0), c = v(-4, 38, 0)}],
		[0.58, {p = v(-0.03, -0.18, -0.06), pr = v(-12, 6, 0), c = v(-16, 4, -4), h = v(0, 0, 0), rh = arm(-60, -36, 0.80), rg = along(-40, -40, -70), lh = near(0.30, 1.52, 0.52), lg = Rig.turned(v(-0.5, 0.3, 0.8), v(0, 1, -0.2)), re = v(-0.7, 0.1, -0.7)}],
		[0.76, {p = v(0.02, -0.05, 0.08), pr = v(8, -2, 0), c = v(14, -8, 4), h = v(0, -18, 0), rh = arm(6, 58, 0.95), rg = along(6, 58, -80), rc = 0.1, rf = v(0, 0, 0), rt = Vector2(-4, 18)}],
		[0.92, {rh = arm(18, 74, 0.90), c = v(16, -9, 4)}],
		[1.14, {p = v(0.03, -0.18, -0.04), pr = v(12, 6, 0), c = v(16, 4, 4), h = v(0, -4, 0), rh = arm(-20, -20, 0.70), rc = 0.5, rt = Vector2(0, 0), lh = arm(60, -36, 0.80), lg = along(40, -40, -110), le = v(0.7, 0.1, -0.7)}],
		[1.31, {p = v(-0.02, -0.05, 0.08), pr = v(-8, -2, 0), c = v(-14, -8, -4), h = v(0, -18, 0), lh = arm(-6, 58, 0.95), lg = along(-6, 58, -100), lc = 0.1, lt = Vector2(4, 14)}],
		[1.46, {lh = arm(-18, 74, 0.90), c = v(-16, -9, -4)}],
		[1.69, {p = v(-0.03, -0.20, -0.06), pr = v(-12, 6, 0), c = v(-18, 4, -4), h = v(0, -4, 0), lh = arm(20, -20, 0.70), lc = 0.5, lt = Vector2(0, 0), rh = arm(-64, -38, 0.82), rg = along(-40, -40, -70), rc = 0.7}],
		[1.86, {p = v(0.02, -0.03, 0.10), pr = v(8, -4, 0), c = v(16, -12, 4), h = v(0, -24, 0), rh = arm(6, 62, 0.97), rg = along(6, 62, -80), rc = 0.1, rt = Vector2(-4, 22)}],
		[2.02, {rh = arm(18, 78, 0.92)}],
		[2.30, {p = v(0, -0.10, 0.02), pr = v(2, 6, 0), c = v(4, 10, 0), h = v(0, 6, 0), rh = arm(-20, -30, 0.80), rc = 0.6}],
		[2.70, {}]]}

	# passa di fase: batte i pugni uno sull'altro come ferro sull'incudine, poi li apre e il petto avvampa
	out.kindle = {hits = [[0.36, 0.7], [0.66, 1.0]], tense = [[0.86, 1.14]], cues = [[0.36, &"bang", &"RightHand"], [0.66, &"bang", &"RightHand"], [0.88, &"burst", &"Chest"], [1.04, &"roar", &"Head"]], keys = [
		[0.0, {}],
		[0.20, {p = v(0, -0.04, -0.04), pr = v(0, 4, 0), c = v(0, 2, 0), h = v(0, 8, 0), rh = arm(-70, 10, 0.78), lh = arm(70, 10, 0.78), re = v(-0.8, 0.4, -0.5), le = v(0.8, 0.4, -0.5)}],
		[0.36, {p = v(0, -0.12, 0.0), c = v(0, 14, 0), h = v(0, 20, 0), rh = near(-0.10, 1.60, 0.72), lh = near(0.10, 1.60, 0.72), rg = Rig.turned(v(0.95, 0, 0.3), v(0.2, 0, -1)), lg = Rig.turned(v(-0.95, 0, 0.3), v(-0.2, 0, -1))}],
		[0.50, {p = v(0, -0.03, -0.05), c = v(0, -2, 0), h = v(0, 10, 0), rh = arm(-78, 16, 0.84), lh = arm(78, 16, 0.84)}],
		[0.66, {p = v(0, -0.18, 0.02), c = v(0, 20, 0), h = v(0, 22, 0), rh = near(-0.10, 1.58, 0.74), lh = near(0.10, 1.58, 0.74)}],
		[0.74, {rh = near(-0.12, 1.56, 0.72), lh = near(0.12, 1.56, 0.72)}],
		[0.92, {p = v(0, 0.0, -0.05), pr = v(0, -6, 0), c = v(0, -22, 0), h = v(0, -20, 0), rh = arm(-100, -18, 0.92), lh = arm(100, -18, 0.92), rg = along(-95, -10), lg = along(95, -10, 180), rs = 6.0, ls = 6.0, re = v(-0.4, 0.3, -0.8), le = v(0.4, 0.3, -0.8)}],
		[1.14, {c = v(2, -24, 1), h = v(4, -22, 2)}],
		[1.45, {}]]}

	# --- Skarde, il gelido ---
	# chiude le braccia come una tenaglia: aperte larghe dietro, poi tutte e due davanti
	out.scissor = {impact = 0.85, hits = [[0.9, 0.5]], tense = [[0.44, 0.68]], keys = [
		[0.0, {}],
		[0.28, {p = v(0, -0.06, -0.02), pr = v(0, 4, 0), c = v(0, 2, 0), h = v(0, 4, 0), rh = arm(-76, -8, 0.86), lh = arm(76, -8, 0.86), rg = along(-76, 0), lg = along(76, 0, 180), rc = 0.35, lc = 0.35, re = v(-0.4, 0.4, -0.8), le = v(0.4, 0.4, -0.8)}],
		[0.62, {p = v(0, -0.04, -0.13), pr = v(0, -4, 0), c = v(0, -16, 0), h = v(0, 0, 0), rh = arm(-112, 14, 0.96), lh = arm(112, 14, 0.96), rg = along(-108, 24), lg = along(108, 24, 180), rs = 6.0, ls = 6.0}],
		[0.70, {rh = arm(-114, 16, 0.96), lh = arm(114, 16, 0.96), lf = v(0.02, 0.10, 0.12), lt = Vector2(4, -8)}],
		[0.79, {p = v(0, -0.14, 0.06), pr = v(0, 8, 0), c = v(0, 6, 0), rh = arm(-60, 4, 0.98), lh = arm(60, 2, 0.98), rg = along(-64, 4), lg = along(64, 2, 180)}],
		[0.85, {p = v(0, -0.20, 0.18), pr = v(0, 14, 0), c = v(0, 20, 0), h = v(0, 8, 0), rh = arm(-6, -4, 0.97), lh = arm(6, -16, 0.97), rg = along(-6, -4), lg = along(6, -16, 180), rc = 0.2, lc = 0.2, rs = 0.0, ls = 0.0, lf = v(0.04, 0, 0.34), lt = Vector2(6, 0), rt = Vector2(-8, 24)}],
		[0.95, {p = v(0, -0.22, 0.18), c = v(0, 25, 0), h = v(0, 11, 0), rh = arm(36, -10, 0.84), lh = arm(-36, -26, 0.84), rg = along(40, -10), lg = along(-40, -26, 180), rc = 0.6, lc = 0.6}],
		[1.10, {rh = arm(44, -16, 0.76), lh = arm(-44, -32, 0.76)}],
		[1.32, {p = v(0, -0.12, 0.10), pr = v(0, 8, 0), c = v(0, 12, 0), rh = arm(-10, -40, 0.74), lh = arm(12, -44, 0.74), lf = v(0.04, 0, 0.34), rt = Vector2(-4, 6)}],
		[1.44, {lf = v(0.02, 0.07, 0.16)}],
		[1.65, {}]]}

	# striscia il pugno a terra da dietro e lo lancia avanti: il ghiaccio corre dove va la mano
	out.ice_line = {impact = 1.1, hits = [[1.12, 0.8]], tense = [[0.60, 0.88]],
			cues = [[0.68, &"knock", &"RightHand"], [0.90, &"crack", &"RightHand"], [0.91, &"drag", &"RightHand"], [0.95, &"drag", &"RightHand"], [0.99, &"drag", &"RightHand"], [1.03, &"drag", &"RightHand"], [1.07, &"drag", &"RightHand"]], keys = [
		[0.0, {}],
		[0.34, {p = v(-0.06, -0.26, -0.08), pr = v(-28, 16, -4), c = v(-22, 14, -8), h = v(0, 6, 0), rh = arm(-122, -40, 0.90), rg = along(-120, -60), re = v(-0.7, 0.3, -0.6), lh = arm(10, -6, 0.90), lg = Rig.turned(v(0, 0.1, 1), v(-0.4, -0.9, 0)), lc = 0.15, le = v(0.8, -0.3, -0.2)}],
		[0.70, {p = v(-0.09, -0.58, -0.16), pr = v(-40, 26, -8), c = v(-28, 24, -20), h = v(0, 4, 0), rh = fixed(-0.74, 0.17, -0.44), rg = Rig.set_down(v(-0.3, -0.8, -0.4), v(0.6, -0.3, 0.7)), lh = arm(16, 2, 0.95), rt = Vector2(-24, 0), lf = v(0.02, 0, 0.10)}],
		[0.88, {p = v(-0.09, -0.60, -0.17), rh = fixed(-0.76, 0.16, -0.46), lf = v(0.02, 0, 0.10)}],
		[0.98, {p = v(-0.02, -0.56, 0.04), pr = v(-14, 34, 0), c = v(-8, 32, -14), rh = fixed(-0.62, 0.15, 0.42), rg = Rig.set_down(v(0, -0.8, 0.5), v(0.9, 0, 0.3)), lf = v(0.03, 0.06, 0.30), lt = Vector2(4, -6)}],
		[1.10, {p = v(0.04, -0.44, 0.24), pr = v(10, 28, 2), c = v(16, 28, -2), h = v(0, 6, 0), rh = fixed(-0.24, 0.32, 1.22), rg = Rig.set_down(v(0, -0.1, 1), v(0.8, 0.5, 0)), rc = 0.4, lh = arm(86, -20, 0.80), lc = 0.5, lf = v(0.05, 0, 0.52), lt = Vector2(6, 0), rt = Vector2(-10, 36)}],
		[1.22, {p = v(0.05, -0.30, 0.26), pr = v(16, 14, 3), c = v(22, 10, 4), h = v(0, -2, 0), rh = arm(4, 26, 0.97), rg = along(4, 26, -50), rc = 0.1, lh = arm(108, -30, 0.80)}],
		[1.42, {p = v(0.05, -0.29, 0.25), rh = arm(8, 34, 0.95), c = v(23, 8, 4), lf = v(0.05, 0, 0.52), rt = Vector2(-8, 32)}],
		[1.76, {p = v(0.02, -0.16, 0.12), pr = v(6, 8, 0), c = v(8, 8, 0), rh = arm(-10, -30, 0.80), rc = 0.7, lh = arm(50, -40, 0.74), lf = v(0.05, 0, 0.52), rt = Vector2(-4, 6)}],
		[1.92, {lf = v(0.03, 0.09, 0.22)}],
		[2.06, {lf = v(0, 0, 0)}],
		[2.30, {}]]}

	# braccia al cielo, poi giù in ginocchio coi palmi a terra: il cerchio gli si apre attorno
	out.ring = {impact = 1.25, hits = [[1.25, 1.5]], tense = [[0.64, 1.02]],
			cues = [[0.58, &"gather", &"RightHand"], [0.62, &"gather", &"LeftHand"], [0.80, &"gather", &"RightHand"], [0.84, &"gather", &"LeftHand"]], keys = [
		[0.0, {}],
		[0.30, {p = v(0, -0.24, 0.0), pr = v(0, 16, 0), c = v(0, 20, 0), h = v(0, 20, 0), rh = arm(-20, -56, 0.78), lh = arm(20, -56, 0.78), rc = 0.4, lc = 0.4}],
		[0.80, {p = v(0, 0.04, -0.06), pr = v(0, -6, 0), c = v(0, -20, 0), h = v(0, -20, 0), rh = arm(-74, 66, 0.94), lh = arm(74, 66, 0.94), rg = Rig.turned(v(-0.3, 0.95, 0), v(0.3, 0.1, 0.95)), lg = Rig.turned(v(0.3, 0.95, 0), v(-0.3, 0.1, 0.95)), rc = 0.15, lc = 0.15, rs = 16.0, ls = 16.0,
				re = v(-0.9, -0.1, 0.2), le = v(0.9, -0.1, 0.2), rt = Vector2(-6, 10), lt = Vector2(6, 10)}],
		[1.04, {p = v(0, 0.06, -0.07), c = v(0, -23, 0), h = v(0, -24, 0), rh = arm(-70, 72, 0.96), lh = arm(70, 72, 0.96), rt = Vector2(-6, 16), lt = Vector2(6, 16)}],
		[1.16, {p = v(0, -0.30, 0.02), pr = v(0, 14, 0), c = v(0, 14, 0), h = v(0, 6, 0), rh = arm(-50, 6, 0.95), lh = arm(50, 6, 0.95), rs = 0.0, ls = 0.0, lf = v(0.05, 0.03, 0.18), rf = v(-0.05, 0.02, -0.08), lt = Vector2(8, 0), rt = Vector2(-8, 36)}],
		[1.25, {p = v(0, -0.76, 0.04), pr = v(0, 40, 0), c = v(0, 38, 0), h = v(0, 8, 0), rh = fixed(-0.70, 0.12, 0.72), lh = fixed(0.70, 0.12, 0.72), rg = Rig.set_down(v(-0.35, 0.1, 0.9), v(0, -1, 0.1)), lg = Rig.set_down(v(0.35, 0.1, 0.9), v(0, -1, 0.1)), rc = 0.0, lc = 0.0,
				re = v(-0.9, 0.3, -0.3), le = v(0.9, 0.3, -0.3), lf = v(0.06, 0, 0.26), rf = v(-0.06, 0, -0.14), rt = Vector2(-10, 56)}],
		[1.36, {p = v(0, -0.79, 0.04), c = v(0, 42, 0), h = v(0, 16, 0)}],
		[1.72, {p = v(0, -0.74, 0.03), pr = v(0, 38, 0), c = v(0, 37, 0), h = v(0, -4, 0), rh = fixed(-0.70, 0.13, 0.72), lh = fixed(0.70, 0.13, 0.72), rg = Rig.set_down(v(-0.35, 0.1, 0.9), v(0, -1, 0.1)), lg = Rig.set_down(v(0.35, 0.1, 0.9), v(0, -1, 0.1)), rf = v(-0.06, 0, -0.14), lf = v(0.06, 0, 0.26)}],
		[2.04, {p = v(0, -0.28, 0.0), pr = v(0, 14, 0), c = v(0, 18, 0), rh = arm(-34, -46, 0.82), lh = arm(34, -46, 0.82), rc = 0.5, lc = 0.5, rt = Vector2(-6, 20), rf = v(-0.06, 0, -0.14), lf = v(0.06, 0, 0.26)}],
		[2.18, {lf = v(0.03, 0.07, 0.10), rt = Vector2(0, 0)}],
		[2.30, {lf = v(0, 0, 0), rf = v(0, 0, 0)}],
		[2.55, {}]]}

	# tira su le punte di ghiaccio da terra, una per colpo: destra, sinistra, tutte e due
	out.freeze = {impact = 1.05, hits = [[1.05, 0.4], [1.80, 0.4], [2.55, 0.6]], tense = [[0.55, 0.9], [2.2, 2.45]],
			cues = [[0.62, &"gather", &"RightHand"], [1.03, &"pull", &"RightHand"], [1.78, &"pull", &"LeftHand"], [2.53, &"pull", &"RightHand"], [2.54, &"pull", &"LeftHand"]], keys = [
		[0.0, {}],
		[0.40, {p = v(-0.02, -0.26, 0.04), pr = v(-6, 16, 0), c = v(6, 20, -6), h = v(0, 6, 0), rh = arm(-14, -56, 0.96), rg = Rig.turned(v(0.1, -0.7, 0.7), v(0.3, 0.6, 0.6)), rc = 0.1, lh = arm(70, -26, 0.80), lg = along(60, -30, 180), lc = 0.3, re = v(-0.8, 0.1, -0.5), le = v(0.8, 0.1, -0.5)}],
		[0.88, {p = v(-0.02, -0.30, 0.04), c = v(7, 22, -7), rh = arm(-12, -58, 0.97), rc = 0.6}],
		[1.05, {p = v(0, -0.02, -0.02), pr = v(4, 0, 0), c = v(-10, -8, 4), h = v(0, -4, 0), rh = arm(-18, 30, 0.80), rg = Rig.turned(v(0.2, 0.9, 0.3), v(0.2, 0.3, -0.9)), rc = 1.0, rs = 6.0}],
		[1.20, {rh = arm(-20, 36, 0.78), c = v(-11, -9, 4)}],
		[1.62, {p = v(0.02, -0.28, 0.04), pr = v(6, 16, 0), c = v(-6, 20, 6), h = v(0, 6, 0), lh = arm(14, -56, 0.96), lg = Rig.turned(v(-0.1, -0.7, 0.7), v(-0.3, 0.6, 0.6)), lc = 0.6, rh = arm(-66, -20, 0.76), rg = along(-60, -30), rc = 0.4, rs = 0.0}],
		[1.80, {p = v(0, -0.02, -0.02), pr = v(-4, 0, 0), c = v(10, -8, -4), h = v(0, -4, 0), lh = arm(18, 30, 0.80), lg = Rig.turned(v(-0.2, 0.9, 0.3), v(-0.2, 0.3, -0.9)), lc = 1.0, ls = 6.0}],
		[1.95, {lh = arm(20, 36, 0.78), c = v(11, -9, -4)}],
		[2.34, {p = v(0, -0.38, 0.04), pr = v(0, 22, 0), c = v(0, 26, 0), h = v(0, 8, 0), rh = arm(-14, -58, 0.97), lh = arm(14, -58, 0.97), rg = Rig.turned(v(0.1, -0.7, 0.7), v(0.3, 0.6, 0.6)), lg = Rig.turned(v(-0.1, -0.7, 0.7), v(-0.3, 0.6, 0.6)), rc = 0.6, lc = 0.6, ls = 0.0}],
		[2.55, {p = v(0, 0.02, -0.05), pr = v(0, -6, 0), c = v(0, -16, 0), h = v(0, -10, 0), rh = arm(-26, 40, 0.86), lh = arm(26, 40, 0.86), rg = Rig.turned(v(0.1, 0.95, 0.2), v(0.3, 0.2, -0.9)), lg = Rig.turned(v(-0.1, 0.95, 0.2), v(-0.3, 0.2, -0.9)), rc = 1.0, lc = 1.0, rs = 8.0, ls = 8.0}],
		[2.72, {rh = arm(-28, 46, 0.84), lh = arm(28, 46, 0.84)}],
		[3.10, {p = v(0, -0.06, 0.0), pr = v(0, 4, 0), c = v(0, 6, 0), h = v(0, 4, 0), rh = arm(-30, -36, 0.76), lh = arm(30, -36, 0.76)}],
		[3.45, {}]]}

	# richiama i suoi morti: i palmi salgono piano, come a tirarli fuori dalla terra
	out.dead = {impact = 0.8, tense = [[0.55, 1.28]], cues = [[0.30, &"wake", &"Hips"], [0.36, &"rise", &"Hips"], [0.52, &"rise", &"Hips"], [0.68, &"rise", &"Hips"], [0.84, &"rise", &"Hips"]], keys = [
		[0.0, {}],
		[0.24, {p = v(0, -0.22, 0.02), pr = v(0, 12, 0), c = v(0, 18, 0), h = v(0, 22, 0), rh = arm(-36, -56, 0.90), lh = arm(36, -56, 0.90), rg = Rig.turned(v(-0.2, -0.3, 0.9), v(0.1, 1, 0.3)), lg = Rig.turned(v(0.2, -0.3, 0.9), v(-0.1, 1, 0.3)), rc = 0.3, lc = 0.3, re = v(-0.7, 0.1, -0.7), le = v(0.7, 0.1, -0.7)}],
		[0.80, {p = v(0, 0.02, -0.05), pr = v(0, -4, 0), c = v(0, -16, 0), h = v(0, -18, 0), rh = arm(-52, 24, 0.92), lh = arm(52, 24, 0.92), rg = Rig.turned(v(-0.4, 0.4, 0.8), v(0.2, 0.9, -0.4)), lg = Rig.turned(v(0.4, 0.4, 0.8), v(-0.2, 0.9, -0.4)), rc = 0.45, lc = 0.45, rs = 8.0, ls = 8.0}],
		[1.20, {p = v(0, 0.03, -0.06), c = v(0, -19, 0), h = v(0, -24, 0), rh = arm(-54, 38, 0.92), lh = arm(54, 38, 0.92), rc = 0.7, lc = 0.7}],
		[1.42, {pr = v(0, 6, 0), c = v(0, 10, 0), h = v(0, 6, 0), rh = arm(-40, -20, 0.74), lh = arm(40, -20, 0.74), rc = 1.0, lc = 1.0}],
		[1.82, {}]]}

	# passa di fase: si chiude su sé stesso tremando, poi il gelo gli scoppia addosso
	out.shatter = {hits = [[0.82, 1.0]], tense = [[0.22, 0.72], [0.9, 1.15]], cues = [[0.24, &"gather", &"Chest"], [0.42, &"gather", &"Chest"], [0.58, &"gather", &"Chest"], [0.80, &"burst", &"Chest"], [0.96, &"roar", &"Head"]], keys = [
		[0.0, {}],
		[0.26, {p = v(0, -0.26, 0.02), pr = v(0, 16, 0), c = v(0, 28, 0), h = v(0, 34, 0), rh = near(0.16, 1.66, 0.50), lh = near(-0.16, 1.54, 0.54), rg = Rig.turned(v(0.8, 0.5, 0.1), v(0.1, 0, -1)), lg = Rig.turned(v(-0.8, 0.5, 0.1), v(-0.1, 0, -1)), re = v(-0.7, -0.2, 0.7), le = v(0.7, -0.2, 0.7)}],
		[0.70, {p = v(0, -0.34, 0.03), c = v(0, 34, 0), h = v(0, 42, 0)}],
		[0.82, {p = v(0, -0.02, 0.0), pr = v(0, -6, 0), c = v(0, -18, 0), h = v(0, -16, 0), rh = arm(-92, 14, 0.97), lh = arm(92, 14, 0.97), rg = along(-90, 20), lg = along(90, 20, 180), rc = 0.0, lc = 0.0, rs = 8.0, ls = 8.0, re = v(-0.2, 0.3, -0.9), le = v(0.2, 0.3, -0.9), lf = v(0.05, 0, 0.12), rf = v(-0.05, 0, -0.06)}],
		[1.10, {c = v(2, -21, 1), h = v(-3, -20, -2), rh = arm(-96, 10, 0.95), lh = arm(96, 10, 0.95), rc = 0.3, lc = 0.3}],
		[1.26, {lf = v(0.02, 0.05, 0.05), rf = v(0, 0, 0)}],
		[1.45, {}]]}
	return out


# --- la guardia con lo scudo --------------------------------------------------------------------------------------------------------------

func guard() -> Dictionary:
	var out := {}

	# si chiude dietro lo scudo, pianta il piede dietro e si carica: poi parte di corsa, lo scudo davanti a tutto
	var level := Rig.set_down(v(-0.35, 0.05, 0.93), v(-0.93, 0, -0.35))      ## lo scudo resta dritto anche se il busto si piega
	out.bash = {impact = 0.85, back = 0.0, tense = [[0.60, 0.82]], cues = [[0.40, &"scrape", &"RightToes"]], keys = [
		[0.0, {}],
		[0.22, {p = v(-0.02, -0.10, -0.02), pr = v(-14, 8, 0), c = v(-10, 8, 0), h = v(0, 6, 0), lh = near(0.24, 1.76, 0.56), lg = level, rh = arm(-60, -46, 0.80), rf = v(-0.05, 0.09, -0.14), rt = Vector2(-10, 14)}],
		[0.36, {rf = v(-0.08, 0, -0.46), rt = Vector2(-28, 12)}],
		[0.60, {p = v(-0.02, -0.34, -0.20), pr = v(-30, 18, 0), c = v(-18, 18, 0), h = v(0, 14, 0), lh = near(0.30, 1.96, 0.50), rh = arm(-128, -30, 0.86), re = v(-0.6, 0.2, -0.8), rt = Vector2(-28, 6)}],
		[0.74, {p = v(-0.02, -0.38, -0.23), pr = v(-31, 20, 0), c = v(-18, 20, 0), h = v(0, 15, 0)}],
		[0.85, {p = v(0.02, -0.26, 0.20), pr = v(-18, 26, 0), c = v(-12, 20, 0), h = v(0, 8, 0), lh = near(0.24, 2.02, 0.70), rt = Vector2(-16, 46), lf = v(0.02, 0, 0.0)}],
		[0.95, {p = v(0.02, -0.22, 0.30), pr = v(-12, 24, 0), c = v(-10, 16, 0), lh = near(0.24, 2.02, 0.70), lg = level}]]}
	return out


# --- chi colpisce l'aria ------------------------------------------------------------------------------------------------------------------

## Schivato (Enemy.overreach): il colpo se lo porta avanti di `slid` metri in 0,23 s, un passo per non cadere, un altro per ritrovare
## l'equilibrio. I piedi a terra restano dove sono: scivolano indietro nel corpo di quanto lui va avanti.
func _stumble(slid: float) -> Dictionary:
	var gone := func(t: float) -> float: return slid * (1.0 - pow(1.0 - minf(t / 0.23, 1.0), 2.0))
	return {into = 0.0, hits = [[0.10, 0.6], [0.36, 0.5]], cues = [[0.10, &"scrape", &"RightToes"], [0.36, &"scrape", &"LeftToes"]], keys = [
		[0.0, {p = v(0, -0.10, 0.10), pr = v(4, 20, 0), c = v(6, -4, 0), h = v(0, -6, 0), rh = arm(-30, -14, 0.92), lh = arm(70, -44, 0.80), re = v(-0.8, 0.1, -0.5), le = v(0.8, 0.1, -0.5),
				rf = v(-0.04, 0.10, 0.30), rt = Vector2(0, -8), lf = v(0.02, 0, -0.04), lt = Vector2(0, 18)}],
		[0.10, {p = v(0, -0.24, 0.30), pr = v(2, 32, 3), c = v(4, -2, 3), h = v(0, -10, 0), rh = arm(-88, 26, 0.95), lh = arm(84, 18, 0.95), rs = 10.0, ls = 10.0,
				rf = v(-0.05, 0, 0.78), rt = Vector2(0, 0), lf = v(0.02, 0.02, -0.04 - gone.call(0.10)), lt = Vector2(0, 50)}],
		[0.23, {p = v(-0.02, -0.30, 0.26), pr = v(-2, 34, -2), c = v(-2, -2, -4), rh = arm(-112, 40, 0.95), lh = arm(92, -6, 0.92), rf = v(-0.05, 0, 0.78 - gone.call(0.23) + gone.call(0.10)), lf = v(0.05, 0.16, -0.06), lt = Vector2(4, 24)}],
		[0.36, {p = v(0.02, -0.32, 0.24), pr = v(-6, 28, -5), c = v(-8, 2, -6), h = v(4, 0, 2), rh = arm(-98, 10, 0.92), lh = arm(108, 36, 0.95), lf = v(0.09, 0, 0.46), lt = Vector2(8, 0)}],
		[0.54, {p = v(0.04, -0.34, 0.20), pr = v(-6, 20, -4), c = v(-10, 12, -6), h = v(8, 12, 4), rh = arm(-58, -40, 0.84), lh = arm(70, -26, 0.86), rs = 4.0, ls = 4.0}],
		[0.66, {rf = v(-0.07, 0.09, 0.26), rt = Vector2(-6, 8), pr = v(0, 10, 2), c = v(2, 0, 4), h = v(-2, 0, -4)}],
		[0.78, {rf = v(-0.08, 0, 0.12), rt = Vector2(-12, 0), p = v(-0.04, -0.20, 0.04), pr = v(4, 4, 4), c = v(6, -8, 5), h = v(-8, -8, -4), rh = arm(-52, -52, 0.84), lh = arm(44, -58, 0.84)}],
		[1.02, {p = v(0, -0.20, 0.08), pr = v(0, 12, 0), c = v(0, 12, 0), h = v(0, 12, 0), rh = arm(-22, -66, 0.92), lh = arm(20, -66, 0.92), rs = 0.0, ls = 0.0}],
		[1.14, {lf = v(0.05, 0.07, 0.22)}],
		[1.26, {lf = v(0, 0, 0), lt = Vector2(0, 0)}],
		[1.45, {}]]}


## Il corpo del PG: predoni, guardie dei tumuli e lui.
func human() -> Dictionary:
	var out := {stumble = _stumble(0.92)}

	# un colpo pesante da davanti (BodyProfile.reel): parte già piegato indietro, così il fermo immagine lo tiene lì; il piede di dietro
	# si pianta, quello davanti striscia sul tallone, il busto si richiude in avanti per frenare. Le braccia restano sull'arma
	out.reel = {into = 0.0, hits = [[0.0, 1.0], [0.13, 0.5]], keys = [
		[0.0, {p = v(0, -0.08, -0.14), pr = v(5, -16, 0), c = v(8, -16, 4), h = v(4, 6, 6), rf = v(-0.04, 0.07, -0.14), rt = Vector2(-6, 26), lf = v(0.0, 0.0, 0.10), lt = Vector2(0, -14)}],
		[0.06, {p = v(-0.01, -0.16, -0.22), pr = v(3, -14, 1), c = v(5, -12, 2), h = v(2, 12, 2), rf = v(-0.10, 0.08, -0.46), rt = Vector2(-14, 18), lf = v(0.02, 0.02, 0.26), lt = Vector2(2, -20)}],
		[0.13, {p = v(-0.02, -0.28, -0.20), pr = v(-4, -2, 2), c = v(-4, 4, 0), h = v(0, 6, 0), rf = v(-0.12, 0.0, -0.66), rt = Vector2(-18, 4), lf = v(0.05, 0.0, 0.38), lt = Vector2(6, -16)}],
		[0.28, {p = v(-0.02, -0.38, -0.08), pr = v(-8, 18, 0), c = v(-6, 20, -2), h = v(0, -10, 0), rf = v(-0.12, 0.0, -0.50), rt = Vector2(-18, 0), lf = v(0.07, 0.0, 0.46), lt = Vector2(8, -6)}],
		[0.40, {p = v(0.0, -0.32, 0.0), pr = v(-4, 16, 0), c = v(-2, 14, 0), h = v(0, -12, 0), lt = Vector2(6, 10)}],
		[0.52, {lf = v(0.05, 0.08, 0.20), lt = Vector2(0, 20), p = v(-0.04, -0.20, -0.04), pr = v(0, 8, 2), c = v(0, 6, -2)}],
		[0.62, {lf = v(0, 0, 0), lt = Vector2(0, 0), p = v(0.02, -0.14, 0.0)}],
		[0.74, {rf = v(-0.04, 0.06, -0.20), rt = Vector2(-6, 18)}],
		[0.84, {rf = v(0, 0, 0), rt = Vector2(0, 0)}],
		[1.0, {}]]}
	return out


# --- il draugr ----------------------------------------------------------------------------------------------------------------------------

## Le pose si scrivono più dritte di come si vedono: la gobba, circa 36 gradi di schiena, la aggiunge dopo bake_enemy_clips.gd (da lanciare
## sempre dopo questo): nel gioco vanno le sue `_v02`.
func draugr() -> Dictionary:
	var out := {stumble = _stumble(1.11)}

	# si raccoglie sulla gamba di dietro, le braccia tirate indietro ad artiglio, poi si butta avanti
	out.lunge = {impact = 0.85, back = 0.0, tense = [[0.52, 0.76]], cues = [[0.30, &"scrape", &"RightToes"]], keys = [
		[0.0, {}],
		[0.18, {rf = v(-0.03, 0.10, -0.20), rt = Vector2(-6, 20), p = v(0.02, -0.12, -0.04), pr = v(0, 8, 0), c = v(0, 0, 0)}],
		[0.32, {rf = v(-0.05, 0.0, -0.54), rt = Vector2(-14, 34), p = v(0, -0.30, -0.12), pr = v(-4, 14, 0), c = v(-4, 0, 0), h = v(0, -12, 0),
				rh = arm(-122, -40, 0.82), lh = arm(118, -40, 0.82), re = v(-0.7, 0.3, -0.6), le = v(0.7, 0.3, -0.6), rc = 0.35, lc = 0.35}],
		[0.64, {p = v(0, -0.48, -0.26), pr = v(-6, 20, 0), c = v(-6, 0, 0), h = v(0, -26, 0), rh = arm(-142, -16, 0.90), lh = arm(136, -16, 0.90), rs = 8.0, ls = 8.0, rc = 0.15, lc = 0.15}],
		[0.77, {p = v(0, -0.52, -0.29), pr = v(-6, 22, 0), c = v(-6, 0, 0)}],
		[0.85, {p = v(0, -0.34, 0.12), pr = v(0, 34, 0), c = v(0, -14, 0), h = v(0, -34, 0), rh = arm(-92, 0, 0.84), lh = arm(88, 0, 0.84), lf = v(0.0, 0.0, 0.06), lt = Vector2(0, 20)}],
		[0.95, {p = v(0, -0.18, 0.40), pr = v(0, 44, 0), c = v(0, -30, 0), rh = arm(-22, 46, 0.98), lh = arm(20, 50, 0.98)}]]}

	# il tuffo: dura quanto la strada (EnemyMoveData.dash_clip). Stacca col sinistro, vola basso con le mani avanti, cade sul destro
	out.lunge_run = {into = 0.0, back = 0.0, fps = 60.0, keys = [
		[0.0, {p = v(0, -0.26, 0.26), pr = v(0, 40, 0), c = v(0, -22, 0), h = v(0, -34, 0), rh = arm(-50, 28, 0.92), lh = arm(46, 32, 0.92), re = v(-0.8, 0.2, -0.4), le = v(0.8, 0.2, -0.4), rc = 0.1, lc = 0.1, rs = 6.0, ls = 6.0,
				lf = v(0.0, 0.0, -0.20), lt = Vector2(0, 46), rf = v(-0.02, 0.34, -0.34), rt = Vector2(0, 50)}],
		[0.10, {p = v(0, 0.02, 0.40), pr = v(0, 56, 0), c = v(0, -36, 0), h = v(0, -36, 0), rh = arm(-14, 58, 0.99), lh = arm(10, 66, 0.99), lf = v(0.0, 0.36, -0.86), lt = Vector2(0, 74), rf = v(-0.04, 0.56, -0.40), rt = Vector2(0, 56)}],
		[0.23, {p = v(0, -0.02, 0.42), pr = v(0, 58, 0), c = v(0, -36, 0), rh = arm(-8, 56, 0.99), lh = arm(6, 62, 0.99), lf = v(0.02, 0.50, -0.94), lt = Vector2(0, 80), rf = v(-0.04, 0.34, 0.30), rt = Vector2(0, 6)}],
		[0.36, {p = v(0, -0.34, 0.36), pr = v(0, 46, 0), c = v(0, -22, 0), h = v(0, -26, 0), rh = arm(-18, 30, 0.98), lh = arm(16, 34, 0.98), rf = v(-0.05, 0.0, 0.66), rt = Vector2(0, -14), lf = v(0.03, 0.30, -0.70), lt = Vector2(0, 66)}]]}

	# cade in avanti sul piede destro, una mano a terra per non finire lungo, poi si tira su a fatica
	out.lunge_brake = {into = 0.0, hits = [[0.05, 1.0]], cues = [[0.01, &"skid", &"RightToes"], [0.14, &"knock", &"LeftHand"]], keys = [
		[0.0, {p = v(0, -0.36, 0.36), pr = v(0, 46, 0), c = v(0, -20, 0), h = v(0, -24, 0), rh = arm(-18, 26, 0.98), lh = arm(16, 28, 0.98), re = v(-0.8, 0.2, -0.4), le = v(0.8, 0.2, -0.4), rc = 0.1, lc = 0.1,
				rf = v(-0.05, 0.0, 0.66), rt = Vector2(0, -10), lf = v(0.03, 0.26, -0.66), lt = Vector2(0, 62)}],
		[0.13, {p = v(-0.02, -0.62, 0.36), pr = v(10, 48, 4), c = v(10, -8, 6), h = v(6, -8, 0), rh = arm(-78, 0, 0.90), lh = fixed(0.34, 0.10, 1.24), lg = Rig.set_down(v(0.1, -0.4, 0.9), v(0, -1, -0.3)), rf = v(-0.05, 0.0, 0.62), rt = Vector2(-4, 0), lf = v(0.06, 0.04, -0.78), lt = Vector2(4, 56)}],
		[0.34, {p = v(-0.02, -0.66, 0.32), pr = v(12, 46, 5), c = v(12, -4, 6), h = v(-4, 4, 0), rh = arm(-92, -22, 0.84), lh = fixed(0.36, 0.10, 1.20)}],
		[0.58, {p = v(-0.03, -0.46, 0.24), pr = v(6, 30, 2), c = v(6, 0, 3), h = v(4, -2, 0), lh = arm(26, -40, 0.90), lg = null, rh = arm(-58, -46, 0.82), lf = v(0.04, 0.10, -0.30), lt = Vector2(2, 28)}],
		[0.74, {lf = v(0.02, 0.0, 0.04), lt = Vector2(0, 0), p = v(0.02, -0.26, 0.18), pr = v(0, 16, 0), c = v(0, 0, 0), h = v(0, -2, 0), rc = 0.7, lc = 0.7}],
		[0.90, {rf = v(-0.04, 0.09, 0.28), rt = Vector2(0, 14)}],
		[1.02, {rf = v(0, 0, 0), rt = Vector2(0, 0), p = v(0, -0.08, 0.02)}],
		[1.25, {}]]}
	return out
