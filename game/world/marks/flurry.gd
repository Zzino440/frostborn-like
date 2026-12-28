class_name Flurry
extends GPUParticles3D
## Gli sbuffi leggeri della mappa, tutti in un emettitore solo: neve alzata dai passi e scesa dai rami, fiato, corpi che cadono.
## Le particelle si lanciano da codice (`emit_particle`): una draw call e un materiale in tutto, pronti dal caricamento, niente nodi
## nuovi a ogni passo. Lo mette GameMap in ogni mappa, tumuli compresi; altrove le chiamate non fanno niente.
##   Flurry.puff(at, 12, {speed = 1.4, lift = 0.8})
## Per sbuffi rari e colorati (faville, polvere delle rune) c'è Burst.

const AMOUNT := 360                    ## insieme al massimo: oltre, le nuove si perdono
const SNOW := Color(0.62, 0.69, 0.8, 0.75)
const WATER := Color(0.55, 0.62, 0.7, 0.55)
const BREATH := Color(0.74, 0.79, 0.86, 0.34)
const STONE := Color(0.62, 0.55, 0.47, 0.6)        ## polvere di pietra: `light` la scurisce, nei tumuli non c'è il cielo
const INDOORS := 0.3                   ## quanta luce prendono nei tumuli
const KICK_FROM := 0.4                 ## neve mostrata da cui un passo ne alza un po'
const LOOK := {color = SNOW, speed = 1.2, lift = 0.6, ahead = Vector3.ZERO, spread = 0.12, size = 0.16, life = 0.7, fall = 3.5, drag = 1.6, bits = 0.4}
const FLAGS := EMIT_FLAG_POSITION | EMIT_FLAG_VELOCITY | EMIT_FLAG_COLOR | EMIT_FLAG_CUSTOM

static var here: Flurry
static var dice := RandomNumberGenerator.new()   ## suo: i numeri a caso del gioco restano quelli di sempre


func _init(indoors := false) -> void:
	name = "Flurry"
	emitting = false
	amount = AMOUNT
	lifetime = 2.5
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))
	if indoors:                            # le stanze di un tumulo vanno a nord una dopo l'altra: la sala del re è oltre i 60 m, e lì gli sbuffi sparivano
		visibility_aabb = AABB(Vector3(-100, -20, -300), Vector3(200, 60, 340))
	var motion := ShaderMaterial.new()
	motion.shader = preload("res://game/world/marks/flurry.gdshader")
	process_material = motion
	var dot := ShaderMaterial.new()
	dot.shader = preload("res://game/world/marks/flurry_dot.gdshader")
	dot.set_shader_parameter(&"puff", preload("res://assets/environment/ground/puff_v01.png"))
	dot.set_shader_parameter(&"light", INDOORS if indoors else 1.0)
	var quad := QuadMesh.new()
	quad.material = dot
	draw_pass_1 = quad


func _enter_tree() -> void:
	here = self


func _exit_tree() -> void:
	if here == self:
		here = null


## `count` particelle attorno ad `at`. In `wish`: `speed` in ogni direzione, `lift` in più verso l'alto, `ahead` velocità comune,
## `spread` quanto sono sparse alla nascita (m o Vector3), `size` metri, `life` secondi, `fall` gravità, `drag` freno; `bits` è la
## parte di grumi piccoli e netti che ricadono, il resto è polvere larga e leggera che resta in aria.
static func puff(at: Vector3, count: int, wish := {}) -> void:
	if here == null:
		return
	var opt := LOOK.merged(wish, true)
	var wide: Vector3 = opt.spread if opt.spread is Vector3 else Vector3.ONE * opt.spread
	for i in count:
		var way := Vector3(dice.randfn(0.0, 0.5), dice.randfn(0.0, 0.5), dice.randfn(0.0, 0.5))
		var from := at + Vector3(dice.randf_range(-wide.x, wide.x), dice.randf_range(-wide.y, wide.y), dice.randf_range(-wide.z, wide.z))
		var go: Vector3 = way * opt.speed + opt.ahead + Vector3.UP * opt.lift * dice.randf_range(0.4, 1.2)
		var tint: Color = opt.color
		var how := Color(opt.size * dice.randf_range(0.7, 1.4), opt.fall, opt.drag, opt.life * dice.randf_range(0.65, 1.15))
		if dice.randf() < opt.bits:
			how.r *= 0.35
		else:
			tint.a *= 0.55
			how = Color(how.r * 1.7, how.g * 0.3, how.b * 1.8, how.a * 1.3)
		here.emit_particle(Transform3D(Basis(), from), go, tint, how, FLAGS)


## Neve alzata da un passo in `at`, buttata indietro rispetto a dove va (`yaw`).
static func kick(at: Vector3, yaw: float, force := 1.0) -> void:
	if here and here.get_node(^"/root/Seasons").snow_shown >= KICK_FROM:
		puff(at + Vector3.UP * 0.05, roundi(6.0 * force), {ahead = Vector3(-sin(yaw), 0.0, -cos(yaw)) * 0.6, lift = 1.3, size = 0.17,
				speed = 0.9, life = 0.55, spread = 0.09, bits = 0.6})
