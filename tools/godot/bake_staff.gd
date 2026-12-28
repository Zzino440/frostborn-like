extends "res://tools/godot/bake_carry_weapon.gd"
## Cuoce come un corpo porta il bastone del mago (BodyProfile.staff_idle / walk / run): da fermo il puntale è piantato a terra e non si
## muove col respiro; camminando si appoggia a ogni passo del piede sinistro, resta fermo mentre il corpo gli passa accanto e torna
## avanti; in corsa sta sollevato di fianco, la brace in avanti. Parte dalle tre clip del corpo e ne tiene tutto, tranne il braccio
## destro. I gesti d'attacco stanno in bake_staff_clips.gd, che riparte da questo fermo.
## Da rilanciare per ogni corpo nuovo o quando cambiano fermo e passi. Stampa quanto lavorano polso, avambraccio e gomito.
##   Godot --headless --path . --script tools/godot/bake_all.gd -- bastone

const GRIP := 1.085                          ## metri dal puntale al centro del pugno: la media dei due bastoni (1,075 e 1,095)
const STAND := {fist = Vector3(-0.31, 0.0, 0.25), up = Vector3(-0.05, 1.0, 0.07)}   ## da fermo: +X la sua sinistra, +Z davanti
const STEP := Vector2(-0.04, 0.40)           ## quando il puntale tocca terra e quando la lascia, in giri del passo (0 = tacco sinistro)
const PLANT := 0.41                          ## metri davanti al bacino a cui si pianta
const LIFT := 0.05                           ## quanto si alza tornando avanti
const WALK_FIST := Vector3(0.22, 0.13, 0.05) ## pugno: metri avanti, quanto va avanti e indietro, e in che ritardo (giri)
const WALK_SIDE := Vector2(-0.33, -0.37)     ## di lato: pugno e puntale
const RUN := {fist = Vector3(-0.35, 0.945, 0.15), sway = 0.055, lean = 52.0, rock = 4.0, aside = 0.10}   ## in corsa: inclinato in avanti di `lean` gradi
const PALM := Vector3(0.00482, 0.08904, 0.0228)   ## dove sta l'arma nella mano, come nelle clip dei pacchetti: uguale in tutte e tre, se no scorrerebbe
const BOUNCE := 0.55                         ## in corsa, quanto del saliscendi del petto arriva al pugno
const KNUCKLES := {"idle": Vector3(0.45, 0.0, 0.9), "walk": Vector3(0.40, 0.0, 0.9), "run": Vector3(0.30, 0.0, 0.95)}


func _bake() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	_body = load(path)
	var model := _body.scene.instantiate() as Node3D
	root.add_child(model)
	_sk = model.get_node("%GeneralSkeleton")
	for i in _sk.get_bone_count():
		_rest[_sk.get_bone_name(i)] = _sk.get_bone_global_rest(i)
	model.add_child(_player)
	_player.root_node = _player.get_path_to(model)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.add_animation_library(&"", AnimationLibrary.new())
	for gait: String in KNUCKLES:
		var source: Animation = _body.get(gait)
		_player.get_animation_library(&"").add_animation(gait, source)
		var clip := _with_staff(source, gait)
		var out := path.get_basename().trim_suffix("_profile") + "_staff_%s.tres" % gait
		ResourceSaver.save(clip, out)
		_body.set("staff_" + gait, load(out))
		print("%s  %.2f s  manca al manico %.1f cm  %s" % [out.get_file(), clip.length, _short * 100.0, _strain.Right])
	ResourceSaver.save(_body, path)
	quit()


func _with_staff(source: Animation, gait: String) -> Animation:
	var count := 32 if source.length < 2.0 else roundi(source.length * 6.0)
	var frames := []
	var level := 0.0
	_player.play(gait)
	for i in count:
		_player.seek(source.length * i / count, true)
		var pose := {}
		for bone in ["Chest", "RightShoulder"]:
			pose[bone] = _sk.get_bone_global_pose(_sk.find_bone(bone)).orthonormalized()
		frames.append(pose)
		level += pose.Chest.origin.y / count
	var staffs: Array[Transform3D] = []
	for i in count:
		staffs.append(_staff(gait, float(i) / count, source.length, frames[i].Chest.origin.y - level))
	# come tenerlo: la mano girata attorno all'asta e il gomito, uguali per tutto il giro, scelti sul momento più scomodo
	var held := []
	var least := INF
	for elbow in range(-30, 61, 5):
		for hand in range(-60, 61, 6):
			var worst := pow(elbow / 60.0, 2.0)
			for i in range(0, count, maxi(count / 8, 1)):
				worst = maxf(worst, _arm(frames[i].duplicate(), "Right", staffs[i], [deg_to_rad(hand), deg_to_rad(elbow)]))
			if worst < least:
				least = worst
				held = [deg_to_rad(hand), deg_to_rad(elbow)]
	_short = 0.0
	var keys := {"slide": [PALM]}
	for i in count + 1:
		var pose: Dictionary = frames[i % count].duplicate()
		_arm(pose, "Right", staffs[i % count], held)
		var prop: Transform3D = (pose.RightHand as Transform3D).affine_inverse() * staffs[i % count] * Transform3D(Basis.IDENTITY, Vector3(0, RIGHT_AT, 0)) * _body.hand_socket().affine_inverse()
		_key(keys, "B-handProp.R", prop.basis.get_rotation_quaternion())
		for bone in ["RightUpperArm", "RightLowerArm", "RightHand"]:
			var up := _sk.get_bone_name(_sk.get_bone_parent(_sk.find_bone(bone)))
			_key(keys, bone, ((pose[up].basis as Basis).inverse() * pose[bone].basis).get_rotation_quaternion())
	return _clip(source, keys, count, false)


## Il bastone al giro `turn` (0–1) dell'andatura, nello spazio del suo Grip (+Y verso la brace, +X dove guardano le nocche). `_arm` mette
## il pugno RIGHT_AT sopra quel punto: qui è già tolto.
func _staff(gait: String, turn: float, seconds: float, bob: float) -> Transform3D:
	var fist: Vector3 = STAND.fist
	var up: Vector3 = (STAND.up as Vector3).normalized()
	match gait:
		"idle":
			fist.y = up.y * GRIP
		"walk":
			var swing := cos((turn - WALK_FIST.z) * TAU)
			fist = Vector3(WALK_SIDE.x, 0.0, WALK_FIST.x + WALK_FIST.y * swing)
			var tip := Vector3(WALK_SIDE.y, 0.0, 0.0)
			var road := _body.walk_speed * seconds
			var t := fposmod(turn - STEP.x, 1.0)
			var down := STEP.y - STEP.x
			if t <= down:                          # piantato: è il corpo che va avanti
				tip.z = PLANT - road * t
			else:                                  # torna avanti: parte e arriva alla velocità del terreno
				var u := (t - down) / (1.0 - down)
				var from := PLANT - road * down
				var speed := -road * (1.0 - down)
				var u2 := u * u
				var u3 := u2 * u
				tip.z = from * (2.0 * u3 - 3.0 * u2 + 1.0) + speed * (u3 - 2.0 * u2 + u) + PLANT * (3.0 * u2 - 2.0 * u3) + speed * (u3 - u2)
				tip.y = LIFT * pow(sin(PI * u), 1.3)
			var flat := (fist - tip) * Vector3(1, 0, 1)
			fist.y = tip.y + sqrt(GRIP * GRIP - flat.length_squared())
			up = (fist - tip).normalized()
		"run":
			fist = RUN.fist
			fist.z += RUN.sway * cos(turn * TAU)
			fist.y += bob * BOUNCE
			var lean := deg_to_rad(RUN.lean + RUN.rock * sin((turn * 2.0 + 0.1) * TAU))
			up = Vector3(RUN.aside, cos(lean), sin(lean)).normalized()
	var face := (KNUCKLES[gait] as Vector3).slide(up).normalized()
	return Transform3D(Basis(face, up, face.cross(up)), fist - up * RIGHT_AT)
