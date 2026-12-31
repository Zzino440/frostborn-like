class_name SnowShed
## La neve che viene giù dagli alberi (docs/world.md → «Segni a terra»): a ogni colpo dell'accetta un po' cade dai rami, la chioma
## torna verde e sotto restano i mucchietti; l'albero abbattuto la perde tutta (felling.gd). Solo dove c'è neve.
## Una raffica (Wind) porta via dalle chiome quello che c'è: neve, acqua, aghi o foglie.

const FROM := 0.35                     ## neve mostrata da cui i rami ne hanno abbastanza
const BARE := 0.35                     ## quanta neve hanno addosso gli alberi senza chioma (secchi, spezzati)
const HEAPS := 5                       ## mucchietti a terra per colpo
const SHAKE_FROM := 10.0               ## metri entro cui lo schianto si sente nella camera
const SCARES := 22.0                   ## …ed entro cui i corvi si alzano


## Un colpo: `share` 0–1 è quanta neve perde (sommata a quella già caduta).
static func shake(tree: ResourceNode, share: float) -> void:
	if GroundMarks.here == null or tree.get_node(^"/root/Seasons").snow_shown < FROM:
		return
	var full := 1.0 if tree.scene_file_path.get_file() in SnowLay.LEAFY else BARE
	var crown := _crown(tree)
	Flurry.puff(crown.position, roundi(lerpf(26.0, 70.0, share) * full), {spread = crown.size, speed = 0.5, lift = 0.0,
			ahead = Vector3.DOWN * 1.2, size = 0.36, life = 1.3, fall = 4.6, drag = 0.35, bits = 0.45})
	strip(tree.get_node(^"Model"), share)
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
		Litter.toss(tree.get(&"sheds").keys()[0], crown.position, 7, tree.global_position.y,
				{spread = crown.size, speed = 0.6, lift = 0.2, ahead = push * 1.8, life = 3.6})


## Il mezzo della chioma, e quanto è larga e alta attorno a lì.
static func _crown(tree: ResourceNode) -> AABB:
	var model := tree.get_node(^"Model") as Node3D
	var box := Ground.model_box(model, model.transform)
	var size := tree.global_basis.get_scale().x
	var wide := minf(box.size.x, box.size.z) * 0.32 * size
	return AABB(tree.global_position + Vector3.UP * box.end.y * 0.55 * size, Vector3(wide, box.size.y * 0.24 * size, wide))


## Meno neve su questo albero soltanto (parametro d'istanza, stesso materiale di tutti).
static func strip(model: Node3D, share: float) -> void:
	for mesh: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		var was: Variant = mesh.get_instance_shader_parameter(&"snow_shed")
		var now: float = was if was != null else 0.0
		mesh.set_instance_shader_parameter(&"snow_shed", now)   # senza, il tween non trova la proprietà
		mesh.create_tween().tween_property(mesh, "instance_shader_parameters/snow_shed", minf(now + share, 1.0), 0.5).set_delay(0.08)
