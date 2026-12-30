class_name Litter
extends GPUParticles3D
## Aghi, rametti, foglie, stecchi e fili d'erba che un gesto fa volare: l'albero che tocca terra, una pianta strappata. Salgono, ricadono
## dondolando nel vento, restano un momento a terra e spariscono. Come Flurry: un emettitore per forma in ogni mappa, lanciato da
## codice, che non disegna niente finché nessuno lo chiama; nasce alla prima richiesta.
##   Litter.toss(Litter.Kind.NEEDLES, at, 24, {speed = 2.0, lift = 2.6, spread = Vector3(2, 0.2, 1)})

enum Kind { NEEDLES, SPRIG, LEAF, BLADE, TWIG, BIRCH, OAK }

const AMOUNT := 90                     ## insieme al massimo per forma: oltre, le nuove si perdono
const LOOK := {speed = 1.2, lift = 1.6, ahead = Vector3.ZERO, spread = 0.2, life = 2.6, size = 1.0}
const SHAPES := {                      ## forma, metri di lunghezza e i due colori fra cui varia (gli stessi di quel che vola col vento)
	Kind.NEEDLES: [preload("res://assets/environment/air/air_needles_model_v01.res"), 0.24, Color(0.42, 0.48, 0.22), Color(0.72, 0.6, 0.34)],
	Kind.SPRIG: [preload("res://assets/environment/air/air_sprig_model_v01.res"), 0.4, Color(0.3, 0.4, 0.2), Color(0.46, 0.5, 0.26)],
	Kind.LEAF: [preload("res://assets/environment/air/air_leaf_oak_model_v01.res"), 0.15, Color(0.32, 0.42, 0.18), Color(0.56, 0.52, 0.24)],
	Kind.BLADE: [preload("res://assets/environment/air/air_grass_model_v01.res"), 0.26, Color(0.4, 0.46, 0.22), Color(0.68, 0.62, 0.36)],
	Kind.TWIG: [preload("res://assets/environment/air/air_twig_model_v01.res"), 0.34, Color(0.27, 0.22, 0.17), Color(0.5, 0.45, 0.38)],
	Kind.BIRCH: [preload("res://assets/environment/air/air_leaf_birch_model_v01.res"), 0.085, Color(0.5, 0.47, 0.16), Color(0.78, 0.6, 0.2)],
	Kind.OAK: [preload("res://assets/environment/air/air_leaf_oak_model_v01.res"), 0.15, Color(0.42, 0.26, 0.13), Color(0.68, 0.42, 0.17)]}
const FLAGS := EMIT_FLAG_POSITION | EMIT_FLAG_VELOCITY | EMIT_FLAG_COLOR | EMIT_FLAG_CUSTOM

static var _motion: ShaderMaterial
static var _skin: StandardMaterial3D


func _init(kind: Kind) -> void:
	name = "Litter%d" % kind
	emitting = false
	amount = AMOUNT
	lifetime = 4.0
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))
	if not _motion:
		_motion = ShaderMaterial.new()
		_motion.shader = preload("res://game/world/marks/litter.gdshader")
		_skin = StandardMaterial3D.new()
		_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		_skin.vertex_color_use_as_albedo = true
		_skin.roughness = 0.9
		_skin.metallic_specular = 0.2
		_skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # opachi, la sagoma del PG nascosto ci si disegna sopra
		_skin.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	process_material = _motion
	material_override = _skin
	draw_pass_1 = SHAPES[kind][0]


## `count` pezzetti attorno ad `at`, che ricadono sulla quota `floor_y`. In `wish`: `speed` in ogni direzione, `lift` in su, `ahead`
## velocità comune, `spread` quanto sono sparsi alla nascita (m o Vector3), `life` secondi (compreso il riposo a terra), `size` ×.
static func toss(kind: Kind, at: Vector3, count: int, floor_y: float, wish := {}) -> void:
	if Flurry.here == null:            # niente mappa: come gli sbuffi, non fa niente
		return
	var map := Flurry.here.get_parent()
	var me := map.get_node_or_null("Litter%d" % kind) as Litter
	if not me:
		me = Litter.new(kind)
		map.add_child(me)
	var opt := LOOK.merged(wish, true)
	var wide: Vector3 = opt.spread if opt.spread is Vector3 else Vector3.ONE * opt.spread
	var dice := Flurry.dice
	for i in count:
		var from := at + Vector3(dice.randf_range(-wide.x, wide.x), dice.randf_range(-wide.y, wide.y), dice.randf_range(-wide.z, wide.z))
		var go := Vector3(dice.randfn(0.0, 0.6), dice.randfn(0.0, 0.3), dice.randfn(0.0, 0.6)) * float(opt.speed)
		go += opt.ahead + Vector3.UP * float(opt.lift) * dice.randf_range(0.4, 1.2)
		var tint: Color = (SHAPES[kind][2] as Color).lerp(SHAPES[kind][3], dice.randf())
		me.emit_particle(Transform3D(Basis(), from), go, tint.srgb_to_linear(), Color(SHAPES[kind][1] * opt.size * dice.randf_range(0.75, 1.3), floor_y,
				opt.life * dice.randf_range(0.7, 1.2), dice.randf()), FLAGS)
