class_name Motes
extends CPUParticles3D
## Poche faville lente che salgono da qualcosa: un invito che si nota passando, non un faro. Il baule buono, il cadavere con addosso
## qualcosa di raro, la cura che arriva.

## Il bagliore di quello che non è comune, per rarità: bauli e cadaveri.
const GLOWS := {ItemData.Rarity.UNCOMMON: Color("8fd1a6"), ItemData.Rarity.RARE: Color("8cc4f2"), ItemData.Rarity.EPIC: Color("b892f2")}


## Attorno a `at` (coordinate di `body`), sparse in `box` (mezze misure). `seconds` 0 = finché non si chiama `stop`.
static func over(body: Node3D, color: Color, at: Vector3, box: Vector3, seconds := 0.0) -> Motes:
	var me := Motes.new()
	me.name = "Motes"
	me.amount = 9
	me.lifetime = 2.6 if seconds == 0.0 else 1.1
	me.preprocess = me.lifetime if seconds == 0.0 else 0.0
	me.mesh = Burst._quad(true)
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	me.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	me.emission_box_extents = box
	me.direction = Vector3.UP
	me.spread = 12.0
	me.gravity = Vector3.ZERO
	me.initial_velocity_min = 0.18
	me.initial_velocity_max = 0.45
	me.scale_amount_min = 0.09
	me.scale_amount_max = 0.18
	var tint := color.srgb_to_linear() * 1.5   # sommate allo sfondo: così com'è scritto il colore uscirebbe quasi bianco
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(tint, 0.0), Color(tint, 0.9), Color(tint, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	me.color_ramp = ramp
	body.add_child(me)
	me.position = at
	if seconds > 0.0:
		me.get_tree().create_timer(seconds, false).timeout.connect(me.stop)
	return me


## Le ultime salgono e poi se ne va.
func stop() -> void:
	if emitting:
		emitting = false
		get_tree().create_timer(lifetime, false).timeout.connect(queue_free)
