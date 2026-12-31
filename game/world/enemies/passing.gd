class_name Passing
## Come finisce un nemico (docs/world.md → «Come finiscono i nemici»). Un non morto (`Enemy.remains`) si sgretola in polvere mentre cade
## e lascia un mucchietto d'ossa; una bestia o un uomo restano dove cadono; svuotato, quello che c'è si disfa e il vento se lo porta.
## Solo disegno: bottino, bersagli e salvataggio restano di Enemy.

const DISSOLVE := preload("res://game/world/enemies/dissolve.gdshader")
const GRAIN := preload("res://assets/creatures/crumble_grain_v01.png")
const CRUMBLE_FROM := 0.5              ## parte della clip di morte a cui comincia a sgretolarsi: sta ancora cadendo
const CRUMBLE := 1.0                   ## secondi per sgretolarsi…
const FADE := 1.2                      ## …e perché si disfi quello che resta a terra
const PILE_AT := 0.35                  ## parte dello sgretolarsi a cui il mucchietto è sotto la polvere
const PUFFS := 3                       ## nuvolette per osso, una dopo l'altra
const EARTH := Color(0.1, 0.085, 0.065)   ## in cosa si disfa un corpo svuotato dove non c'è neve
const DROP := 0.16                     ## secondi in cui l'arma, uscita di mano, si stende a terra
const STREAK := 0.25                   ## secondi in cui la polvere segue una spaccatura fino in fondo
const DUST := {speed = 0.55, lift = 0.35, size = 0.3, life = 1.25, fall = 1.2, drag = 1.3, spread = 0.12, bits = 0.35}
## Ossa da cui esce la polvere, nel profilo umanoide; chi ha altri nomi (lupo, orso) ne prende a caso.
const JOINTS: Array[StringName] = [&"Hips", &"Spine", &"Chest", &"UpperChest", &"Head", &"LeftUpperArm", &"RightUpperArm", &"LeftLowerArm",
		&"RightLowerArm", &"LeftUpperLeg", &"RightUpperLeg", &"LeftLowerLeg", &"RightLowerLeg"]


## Il corpo si sgretola mentre cade; `away` = verso in cui l'ha spinto il colpo. Ritorna quando finisce.
static func crumble(enemy: Enemy, model: Node3D, away: Vector3, fall: float) -> Tween:
	var tween := enemy.create_tween()
	tween.tween_interval(fall * CRUMBLE_FROM)
	tween.tween_callback(func() -> void:
		var meshes := _dress(model, enemy.ash, enemy.spark, enemy.global_position.y)
		var melt := enemy.create_tween()
		melt.tween_method(_wear.bind(meshes), 0.0, 1.0, CRUMBLE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		for i in PUFFS:
			enemy.create_tween().tween_callback(_smoke.bind(model, enemy.ash, away * 0.9, 1)).set_delay(CRUMBLE * (0.1 + 0.28 * i))
		enemy.create_tween().tween_callback(func() -> void:
			imprint(enemy, model)
			_raise(lay(enemy, model))).set_delay(CRUMBLE * PILE_AT))
	tween.tween_interval(CRUMBLE)
	tween.tween_callback(model.hide)
	return tween


## Il mucchietto, dove il corpo è caduto.
static func lay(enemy: Enemy, model: Node3D) -> Node3D:
	var pile := enemy.remains.instantiate() as Node3D
	pile.name = "Remains"
	enemy.add_child(pile)
	var at := enemy.global_position
	var skeleton := _skeleton(model)
	var hips := skeleton.find_bone(&"Hips")
	if hips >= 0:
		at = skeleton.global_transform * skeleton.get_bone_global_pose(hips).origin
	var yaw := float(hash(enemy.home) % 628) * 0.01      # a caso, ma lo stesso quando si ricarica la partita
	pile.global_basis = Basis(Vector3.UP, yaw)
	at.y = _ground(enemy, at)
	pile.global_position = at
	if GroundMarks.here and is_finite(Ground.height(GroundMarks.here.terrain.data, at)):   # in una cripta il terreno di sopra non arriva
		pile.global_basis = Ground.lie(GroundMarks.here.terrain.data, at, yaw)
	pile.scale = Vector3.ONE * clampf((enemy.get_node(^"Shape").shape as CapsuleShape3D).radius / 0.35, 1.0, 2.0)
	return pile


## Dove il corpo si è fermato resta il suo stampo: neve affossata, erba schiacciata.
static func imprint(enemy: Enemy, model: Node3D) -> void:
	GroundMarks.leave(GroundMarks.Kind.BODY, middle(model), enemy.global_rotation.y)


## Un corpo tocca terra: schizza neve, o polvere, e l'arma gli esce di mano.
static func land(enemy: Enemy, model: Node3D, away: Vector3, snowy: bool) -> void:
	var at := middle(model)
	at.y = enemy.global_position.y + 0.1
	if snowy:
		Flurry.puff(at, 26, {ahead = away * 1.3, speed = 1.3, lift = 1.2, size = 0.24, life = 0.8, spread = Vector3(0.5, 0.06, 0.5), bits = 0.55})
	else:
		Flurry.puff(at, 18, {color = Color(EARTH * 2.0, 0.32), ahead = away * 0.7, speed = 1.3, lift = 0.5, size = 0.42, life = 0.8, fall = 1.0,
				spread = Vector3(0.5, 0.05, 0.5), bits = 0.25})
	_let_go(enemy, model, DROP)


## Quello che si alza dal suolo dove batte una mano, un piede o un'arma: neve dove ce n'è, polvere di pietra al chiuso, terra altrove.
## `push` = verso cui è buttato.
static func stir(enemy: Enemy, at: Vector3, many: int, push := Vector3.ZERO, wide := 0.3) -> void:
	var spot := Vector3(at.x, enemy.global_position.y + 0.08, at.z)
	var around := Vector3(wide, 0.05, wide)
	if on_snow(enemy):
		Flurry.puff(spot, many, {ahead = push, speed = 1.3, lift = 1.2, size = 0.22, life = 0.8, spread = around, bits = 0.55})
	else:
		Flurry.puff(spot, many, {color = Color(Flurry.STONE, 0.42) if GroundMarks.here == null else Color(EARTH * 2.0, 0.4), ahead = push, speed = 1.3,
				lift = 0.5, size = 0.36, life = 1.0, fall = 1.2, spread = around, bits = 0.45})


## La stessa cosa che corre via tutto attorno, fino a circa `reach` metri: una botta a terra, un grido.
static func ring(enemy: Enemy, at: Vector3, reach: float) -> void:
	for i in 28:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 28.0)
		stir(enemy, at + way * randf_range(0.2, 0.9), 1, way * reach * randf_range(0.4, 1.7), 0.15)


## E lungo una spaccatura che corre, da `at` verso `way`.
static func streak(enemy: Enemy, at: Vector3, way: Vector3, far: float) -> void:
	var steps := ceili(far / 0.6)
	for i in steps:
		enemy.get_tree().create_timer(STREAK * i / steps, false).timeout.connect(func() -> void:
			if is_instance_valid(enemy):
				stir(enemy, at + way * far * (i + 0.5) / steps, 3, way * 0.8, 0.25))


## Quello che ha in mano resta a terra, disteso di piatto: nel pugno di chi è caduto si pianterebbe nel suolo.
static func _let_go(enemy: Enemy, model: Node3D, seconds: float) -> void:
	for hand: BoneAttachment3D in model.find_children("Hand?", "BoneAttachment3D", true, false):
		for thing: Node3D in hand.get_children():
			var meshes := thing.find_children("*", "MeshInstance3D", true, false)
			if meshes.is_empty():
				continue
			var from := thing.global_transform
			var to := _flat_on_ground(enemy, from, meshes[0])
			thing.reparent(enemy)          # non al modello, che a terra scende ancora un po'
			if seconds > 0.0:
				thing.create_tween().tween_method(func(t: float) -> void: thing.global_transform = from.interpolate_with(to, t), 0.0, 1.0, seconds)
			else:
				thing.global_transform = to


## `from` girato attorno al suo punto finché il lato lungo di `mesh` è orizzontale e quello sottile sta in piedi, e posato sul suolo.
static func _flat_on_ground(enemy: Enemy, from: Transform3D, mesh: MeshInstance3D) -> Transform3D:
	var box := mesh.get_aabb()
	var long := (mesh.global_basis * box.get_longest_axis()).normalized()
	var thin := (mesh.global_basis * box.get_shortest_axis()).normalized()
	var along := Vector3(long.x, 0.0, long.z)
	along = along.normalized() if along.length() > 0.05 else Vector3.RIGHT
	var turn := Quaternion(long, along)
	var side := turn * thin
	turn = Quaternion(side, Vector3.UP if side.y >= 0.0 else Vector3.DOWN) * turn
	var to := Transform3D(Basis(turn) * from.basis, from.origin)
	var middle := to * (from.affine_inverse() * (mesh.global_transform * box.get_center()))
	to.origin.y += _ground(enemy, middle) + box.get_shortest_axis_size() * mesh.global_basis.get_scale().x * 0.5 + 0.015 - middle.y
	return to


## Altezza del suolo in `at`; nei tumuli il pavimento è piano.
static func _ground(enemy: Enemy, at: Vector3) -> float:
	var y := Ground.height(GroundMarks.here.terrain.data, at) if GroundMarks.here else NAN
	return y if is_finite(y) else enemy.global_position.y


## Dove sta davvero il corpo: a terra le clip lo lasciano anche un metro più in là del nodo.
static func middle(model: Node3D) -> Vector3:
	var skeleton := _skeleton(model)
	var box := AABB(skeleton.get_bone_global_pose(0).origin, Vector3.ZERO)
	for i in skeleton.get_bone_count():
		box = box.expand(skeleton.get_bone_global_pose(i).origin)
	return skeleton.global_transform * box.get_center()


## All'aperto, con abbastanza neve a terra da alzarne.
static func on_snow(who: Node) -> bool:
	return GroundMarks.here != null and who.get_node(^"/root/Seasons").snow_shown >= Flurry.KICK_FROM


## Dal salvataggio: già a terra com'era, senza niente da guardare.
static func rest(enemy: Enemy, model: Node3D) -> void:
	if enemy.remains:
		lay(enemy, model)
		model.hide()
	else:
		_let_go(enemy, model, 0.0)


## Quello che c'è a terra (corpo o mucchietto) si disfa: torna terra, o neve dove nevica.
static func fade(enemy: Enemy) -> Tween:
	var snowy := on_snow(enemy)
	var color := Flurry.SNOW if snowy else EARTH
	var meshes := _dress(enemy, color if GroundMarks.here else EARTH * 0.4, Color.TRANSPARENT, enemy.global_position.y)   # al chiuso è più buio
	_smoke(enemy, color, Vector3.ZERO, 1)
	var tween := enemy.create_tween()
	tween.tween_method(_wear.bind(meshes), 0.0, 1.0, FADE)
	var ash := enemy.get_node_or_null(^"Remains/Ash") as MeshInstance3D
	if ash:
		var veil := ash.get_active_material(0).duplicate() as BaseMaterial3D
		ash.set_surface_override_material(0, veil)
		tween.parallel().tween_property(veil, ^"albedo_color:a", 0.0, FADE)
	return tween


## Riscaldamento degli shader (LoadingScreen): due copie del modello in `at`, figlie di `holder`, una col lampo addosso e una che si disfa,
## e il mucchietto nei due modi. Copie davanti alla camera e non il nemico vero: chiuso in una stanza, o lontano, non si disegnerebbe.
static func warm(enemy: Enemy, model: Node3D, flash: Material, holder: Node3D, at: Vector3) -> void:
	for falling in [false, true]:
		var things: Array[Node] = [model.duplicate(0)]   # senza script né segnali: solo l'aspetto
		if enemy.remains:
			things.append(enemy.remains.instantiate())
		for thing: Node3D in things:
			holder.add_child(thing)
			thing.global_position = at
			if falling:
				_dress(thing, enemy.ash, enemy.spark, at.y)
		if not falling:
			for mesh: MeshInstance3D in things[0].find_children("*", "MeshInstance3D", true, false):
				mesh.material_overlay = flash


## Mette a tutte le mesh il materiale che si disfa.
static func _dress(model: Node3D, ash: Color, spark: Color, ground: float) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		_swap(mesh)
		mesh.material_overlay = null       # anche l'ombra a terra (Enemy.always): resterebbe intera sotto un corpo che si disfa
		mesh.set_instance_shader_parameter(&"ground", ground)
		mesh.set_instance_shader_parameter(&"ash", Vector3(ash.r, ash.g, ash.b))
		mesh.set_instance_shader_parameter(&"spark", Vector3(spark.r, spark.g, spark.b) * spark.a)
		out.append(mesh)
	return out


static func _swap(mesh: MeshInstance3D) -> void:
	for i in mesh.get_surface_override_material_count():
		var was := mesh.get_active_material(i) as BaseMaterial3D
		if was and was.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			continue                        # il velo di cenere: sfuma da sé (`fade`)
		var now := ShaderMaterial.new()
		now.shader = DISSOLVE
		now.set_shader_parameter(&"grain", GRAIN)
		if was:
			now.set_shader_parameter(&"albedo", was.albedo_color)
			now.set_shader_parameter(&"albedo_map", was.albedo_texture)
			now.set_shader_parameter(&"orm_map", was.roughness_texture if not was is ORMMaterial3D else was.orm_texture)
			now.set_shader_parameter(&"metal", was.metallic)
			now.set_shader_parameter(&"rough", was.roughness)
			now.set_shader_parameter(&"tinted", 1.0 if was.vertex_color_use_as_albedo else 0.0)
		mesh.set_surface_override_material(i, now)


static func _wear(gone: float, meshes: Array[MeshInstance3D]) -> void:
	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.set_instance_shader_parameter(&"gone", gone)


## Il mucchietto affiora dalla polvere.
static func _raise(pile: Node3D) -> void:
	var there := pile.position
	pile.position.y -= 0.22
	pile.create_tween().tween_property(pile, ^"position", there, CRUMBLE * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Polvere dalle ossa del corpo.
static func _smoke(model: Node3D, color: Color, push: Vector3, count: int) -> void:
	var look := DUST.merged({color = Color(color, 0.6), ahead = push}, true)
	var skeleton := _skeleton(model)
	for i in JOINTS.size():
		var bone := skeleton.find_bone(JOINTS[i])
		if bone < 0:
			bone = Flurry.dice.randi() % skeleton.get_bone_count()
		Flurry.puff(skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin, 2 * count, look)


static func _skeleton(model: Node3D) -> Skeleton3D:
	return model.find_children("*", "Skeleton3D", true, false)[0]
