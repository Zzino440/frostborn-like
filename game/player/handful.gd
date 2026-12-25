class_name Handful
extends Node3D
## Quello che si raccoglie da terra (ramo, sasso, ciuffo, funghi, una manciata di bacche): il modello lascia il suo posto, sta in
## mano mentre il PG si rialza e rimpicciolisce entrando nella borsa. Solo aspetto: il materiale è già nello zaino
## (Player._pick_up, docs/gameplay.md → «Raccolta a mano»).

const FRUIT := "berr"                  ## nel nome della mesh: di una pianta che resta lì (ResourceNode.stump) va in mano solo questo
const FIST := 0.42                     ## metri di largo, al massimo, in una mano
const GRAB := 0.1                      ## secondi per arrivarci
const HOLD := 0.24                     ## quanto ci resta: poi la borsa si sente chiudere
const STOW := 0.16


## Il modello di `node`, appena raccolto, passa alla mano `hand` col centro in `palm` (coordinate dell'osso).
static func take(node: ResourceNode, hand: Node3D, palm := Vector3.ZERO) -> void:
	var model := node.get_node(^"Model") as Node3D
	if node.stump:
		for part in model.find_children("*", "VisualInstance3D", true, false):
			part.visible = part.name.containsn(FRUIT)
	var box := AABB()
	for part: VisualInstance3D in model.find_children("*", "VisualInstance3D", true, false):
		part.set_instance_shader_parameter(&"wind_weight", 0.0)   # in mano il vento non la piega e il PG non la scosta
		if part.visible:
			var mine := model.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
			box = mine if box.size == Vector3.ZERO else box.merge(mine)
	var me := Handful.new()
	hand.add_child(me)
	me.position = palm
	model.reparent(me)
	var sides := (box.size * model.global_basis.get_scale()).abs()
	var middle := sides.x + sides.y + sides.z - sides[sides.max_axis_index()] - sides[sides.min_axis_index()]   # un ramo è lungo, ma in mano ci sta
	var from := model.transform
	var to := Transform3D(from.basis * minf(FIST / middle, 1.0), Vector3.ZERO)
	to.origin = -(to.basis * box.get_center())
	var tween := me.create_tween()
	tween.tween_method(func(t: float) -> void: model.transform = from.interpolate_with(to, t), 0.0, 1.0, GRAB)
	tween.tween_interval(HOLD)
	tween.tween_property(me, ^"scale", Vector3.ONE * 0.01, STOW).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(me.queue_free)
