class_name SnowShed
## La neve che viene giù dagli alberi (docs/world.md → «Segni a terra»): a ogni colpo dell'accetta un po' cade dai rami, la chioma
## torna verde e sotto restano i mucchietti; l'albero abbattuto la perde tutta e stampa il tronco nel manto. Solo dove c'è neve.
## Una raffica (Wind) porta via dalle chiome quello che c'è: neve, acqua, aghi o foglie.

const FROM := 0.35                     ## neve mostrata da cui i rami ne hanno abbastanza
const BARE := 0.35                     ## quanta neve hanno addosso gli alberi senza chioma (secchi, spezzati)
const HEAPS := 5                       ## mucchietti a terra per colpo
const LONG := 5.2                      ## metri di tronco che tocca terra
const BRANCHES := 15                   ## rami stampati a terra dall'albero abbattuto
const SHAKE_FROM := 10.0               ## metri entro cui lo schianto si sente nella camera
const SCARES := 22.0                   ## …ed entro cui i corvi si alzano


## Un colpo: `share` 0–1 è quanta neve perde (sommata a quella già caduta).
static func shake(tree: ResourceNode, share: float) -> void:
	if GroundMarks.here == null or tree.get_node(^"/root/Seasons").snow_shown < FROM or not tree.falls:
		return
	var full := 1.0 if tree.scene_file_path.get_file() in SnowLay.LEAFY else BARE
	var crown := _crown(tree)
	Flurry.puff(crown.position, roundi(lerpf(26.0, 70.0, share) * full), {spread = crown.size, speed = 0.5, lift = 0.0,
			ahead = Vector3.DOWN * 1.2, size = 0.36, life = 1.3, fall = 4.6, drag = 0.35, bits = 0.45})
	_strip(tree.get_node(^"Model"), share)
	if GroundMarks.muted:
		return
	var at := tree.global_position
	var reach := crown.size.x * 1.15
	tree.get_tree().create_timer(0.75, false).timeout.connect(func() -> void:
		for i in roundi(HEAPS * full * (1.0 + share)):
			var turn := Flurry.dice.randf() * TAU
			var p := at + Vector3(cos(turn), 0.0, sin(turn)) * reach * sqrt(Flurry.dice.randf_range(0.12, 1.0))
			GroundMarks.leave(GroundMarks.Kind.HEAP, p, turn)
			Flurry.puff(p + Vector3.UP * 0.1, 2, {size = 0.3, life = 0.6, speed = 0.7}))


## Una raffica scrolla la chioma verso `push`: quello che ha addosso se ne va col vento.
static func sway(tree: ResourceNode, push: Vector3, raining: bool) -> void:
	if GroundMarks.here == null or not tree.has_node(^"Model"):
		return
	var crown := _crown(tree)
	if tree.get_node(^"/root/Seasons").snow_shown >= FROM:
		Flurry.puff(crown.position, 26, {spread = crown.size, speed = 0.6, lift = 0.0, ahead = push * 2.4 + Vector3.DOWN * 0.5, size = 0.55,
				life = 1.7, fall = 1.8, drag = 0.4, bits = 0.35})
	elif raining:
		Flurry.puff(crown.position, 34, {color = Flurry.WATER, spread = crown.size, speed = 0.7, lift = 0.0, ahead = push * 1.8 + Vector3.DOWN * 1.2,
				size = 0.2, life = 0.9, fall = 8.0, drag = 0.1, bits = 0.85})
	else:
		var oak := tree.scene_file_path.get_file().begins_with("tree_oak")
		Litter.toss(Litter.Kind.LEAF if oak else Litter.Kind.NEEDLES, crown.position, 7, tree.global_position.y,
				{spread = crown.size, speed = 0.6, lift = 0.2, ahead = push * 1.8, life = 3.6})


## Il mezzo della chioma, e quanto è larga e alta attorno a lì.
static func _crown(tree: ResourceNode) -> AABB:
	var model := tree.get_node(^"Model") as Node3D
	var box := Ground.model_box(model, model.transform)
	var size := tree.global_basis.get_scale().x
	var wide := minf(box.size.x, box.size.z) * 0.32 * size
	return AABB(tree.global_position + Vector3.UP * box.end.y * 0.55 * size, Vector3(wide, box.size.y * 0.24 * size, wide))


## Il tronco tocca terra lungo `away`: solco, nuvola di neve o di polvere con quello che si stacca dalla chioma (`tree`, la sua
## scena), e l'erba sotto resta schiacciata. Da vicino lo sente anche la camera.
static func felled(at: Vector3, away: Vector3, tree := "") -> void:
	if GroundMarks.here == null:
		return
	var way := Vector3(away.x, 0.0, away.z).normalized()
	Crow.startle(at, SCARES, GroundMarks.here)
	var aside := way.cross(Vector3.UP)
	for i in BRANCHES:                 # i rami, a lisca di pesce: più lunghi in basso, verso la punta sempre meno
		var along := clampf((i + Flurry.dice.randf_range(-0.6, 0.6)) / BRANCHES, 0.0, 1.0)
		var side := 1.0 if i % 2 else -1.0
		var go := (way * Flurry.dice.randf_range(0.35, 1.3) + aside * side).normalized()
		for n in 2 if along < Flurry.dice.randf_range(0.3, 0.9) else 1:
			GroundMarks.leave(GroundMarks.Kind.BRANCH, at + way * lerpf(LONG * 0.3, LONG * 0.94, along) + go * (0.35 + 0.6 * n), atan2(go.x, go.z))
	GroundMarks.drag(GroundMarks.Kind.TRUNK, at + way * 0.6, at + way * LONG)
	var middle := at + way * LONG * 0.6
	var along := Vector3(absf(way.x) * 2.2 + 0.5, 0.2, absf(way.z) * 2.2 + 0.5)
	if GroundMarks.here.get_node(^"/root/Seasons").snow_shown >= FROM:
		Flurry.puff(middle, 46, {spread = along, speed = 1.9, lift = 1.7, size = 0.62, life = 1.3, fall = 1.6, drag = 1.9})
	else:
		Flurry.puff(middle, 34, {color = PieceFx.DUST, spread = along, speed = 1.7, lift = 0.9, size = 0.6, life = 1.2, fall = 0.8, drag = 2.0, bits = 0.25})
	if tree in SnowLay.LEAFY:
		var kinds := {Litter.Kind.LEAF: 46} if tree.begins_with("tree_oak") else {Litter.Kind.NEEDLES: 40, Litter.Kind.SPRIG: 14}
		for kind: Litter.Kind in kinds:
			Litter.toss(kind, middle + Vector3.UP * 0.3, kinds[kind], at.y, {spread = along, speed = 2.4, lift = 3.0, life = 3.0})
	var player := GroundMarks.here.get_tree().get_first_node_in_group(&"player") as Node3D
	var near := 1.0 - player.global_position.distance_to(at) / SHAKE_FROM if player else 0.0
	if near > 0.0:
		Haptics.tap(0.5 * near)
		player.nudge_camera(way, 0.45 * near)


## Meno neve su questo albero soltanto (parametro d'istanza, stesso materiale di tutti).
static func _strip(model: Node3D, share: float) -> void:
	for mesh: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		var was: Variant = mesh.get_instance_shader_parameter(&"snow_shed")
		var now: float = was if was != null else 0.0
		mesh.set_instance_shader_parameter(&"snow_shed", now)   # senza, il tween non trova la proprietà
		mesh.create_tween().tween_property(mesh, "instance_shader_parameters/snow_shed", minf(now + share, 1.0), 0.5).set_delay(0.08)
