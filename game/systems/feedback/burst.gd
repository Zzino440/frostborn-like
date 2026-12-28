class_name Burst
extends CPUParticles3D
## Uno sbuffo di particelle usa e getta: polvere della schivata, faville, scintille, nebbia. Poche (≤ 40), un materiale solo per
## tipo, si toglie da sé. `way` = un getto da quella parte, largo `spread` gradi, invece che attorno; `pull` = si raccolgono verso il
## centro invece di scappare.
##   Burst.spawn(map, at, {count = 12, color = Color("8a8577"), size = 0.35, speed = 1.6, seconds = 0.5})

const DEFAULTS := {count = 12, color = Color.WHITE, end = Color.TRANSPARENT, size = 0.2, speed = 2.0, seconds = 0.6, fall = -1.5,
		radius = 0.25, lift = 0.35, spread = 180.0, drag = 1.5, glow = false, way = Vector3.ZERO, pull = 0.0}

static var _materials := {}            ## luminoso (true) o no → materiale


static func spawn(parent: Node, at: Vector3, wish: Dictionary) -> Burst:
	var opt := DEFAULTS.merged(wish, true)
	var me := Burst.new()
	me.emitting = false
	me.one_shot = true
	me.explosiveness = 0.92
	me.amount = mini(opt.count, 40)
	me.lifetime = opt.seconds
	me.lifetime_randomness = 0.4
	me.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	me.emission_sphere_radius = opt.radius
	me.direction = opt.way if opt.way != Vector3.ZERO else Vector3(0.0, opt.lift, 0.0) if opt.lift > 0.0 else Vector3.UP
	me.spread = opt.spread
	me.initial_velocity_min = opt.speed * 0.45
	me.initial_velocity_max = opt.speed
	me.gravity = Vector3(0.0, opt.fall, 0.0)
	me.radial_accel_min = -opt.pull
	me.radial_accel_max = -opt.pull
	me.damping_min = opt.drag * 0.5
	me.damping_max = opt.drag
	me.scale_amount_min = opt.size * 0.55
	me.scale_amount_max = opt.size
	var ramp := Gradient.new()
	ramp.set_color(0, opt.color)
	ramp.set_color(1, opt.end if opt.end.a > 0.0 else Color(opt.color, 0.0))
	me.color_ramp = ramp
	me.mesh = _quad(opt.glow)
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(me)
	me.global_position = at
	me.emitting = true
	me.get_tree().create_timer(opt.seconds + 0.3, false).timeout.connect(me.queue_free)
	return me


static func _quad(glow: bool) -> Mesh:
	if not _materials.has(glow):
		var dot := GradientTexture2D.new()
		dot.width = 32
		dot.height = 32
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(0.5, 0.0)
		dot.gradient = Gradient.new()
		dot.gradient.set_color(0, Color.WHITE)
		dot.gradient.set_color(1, Color(1, 1, 1, 0))
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glow else BaseMaterial3D.BLEND_MODE_MIX
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = dot
		var quad := QuadMesh.new()
		quad.material = material
		_materials[glow] = quad
	return _materials[glow]
