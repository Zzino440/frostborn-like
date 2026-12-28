class_name LinenBand
extends MeshInstance3D
## Una benda del Veglio che si srotola e corre (docs/dungeon.md → «Le figure delle cripte»). Una striscia di stoffa sola, piegata dallo
## shader lungo POINTS punti: dove stanno lo dice qui, un gesto per funzione, `s` da 0 (la mano) a 1 (la punta). Si toglie da sé.
##   LinenBand.lash(self, &"LeftHand", dir, 5.2, 120.0, 0.3)     # spazza il ventaglio, a metà fra 0,3 s
##   band.drop()                                                  # colpo annullato: torna alla mano
## Solo da vedere: il colpo è di EnemyMoves.

const POINTS := 14
const ROWS := 38
const FLOOR := 0.035                   ## metri da terra di una benda stesa
const BACK := 0.24                     ## secondi per tornare alla mano
const LINEN := Color(0.52, 0.47, 0.39) ## le sue bende nella luce

const LASH_FROM := 0.32                ## secondi prima del colpo da cui si srotola
const CRACK_FROM := 0.42
const LIES := 0.34                     ## quanto resta stesa la frusta dritta, prima che lui la tiri a sé
const SHOOTS := 0.09                   ## secondi per arrivare dove si aggrappa
const FLIES := 2.6                     ## quanto dura un brandello

static var _strip: ArrayMesh

var _who: Enemy
var _bone := &"LeftHand"
var _spine: Callable                   ## (s, secondi dal colpo) → dov'è, nel mondo
var _time := 0.0                       ## secondi dal colpo: prima è negativo
var _ends := 0.0                       ## …a cui non c'è più
var _dropped := INF
var _look := ShaderMaterial.new()
var _points := PackedVector3Array()


func _init() -> void:
	if _strip == null:
		_strip = _weave()
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-9.0, -1.0, -9.0), Vector3(18.0, 5.0, 18.0))
	_look.shader = preload("res://game/world/enemies/linen_band.gdshader")
	material_override = _look
	_points.resize(POINTS)
	process_priority = 1                   # dopo che la mano si è mossa


# --- i gesti ------------------------------------------------------------------------------------------------------------------------------

## La frusta larga: si srotola dalla sua destra, spazza il ventaglio e a metà strada prende chi c'è (fra `lands` secondi).
static func lash(who: Enemy, bone: StringName, dir: Vector3, reach: float, arc_deg: float, lands: float) -> LinenBand:
	var me := _of(who, bone, -lands, 0.26 + BACK)
	var half := deg_to_rad(arc_deg) * 0.5
	me._spine = func(s: float, t: float) -> Vector3:
		var hand := me._hand()
		var turn := lerpf(-half * 1.35, half * 1.1, smoothstep(-0.12, 0.17, t - 0.055 * (s - 0.5)))
		var long := smoothstep(-LASH_FROM, -0.10, t) * me._still(t, 0.26) * reach
		var out := who.global_position + dir.rotated(Vector3.UP, turn) * maxf(long * s, 0.3)
		out.y += lerpf(hand.y - who.global_position.y, 0.42, pow(s, 0.8)) + 0.10 * s * sin(s * 10.0 - t * 26.0)
		return hand.lerp(out, smoothstep(0.0, 0.22, s))
	return me


## La frusta dritta: dietro la testa, poi giù per tutta la striscia; resta stesa un attimo e lui la tira a sé.
static func crack(who: Enemy, bone: StringName, dir: Vector3, reach: float, lands: float) -> LinenBand:
	var me := _of(who, bone, -lands, LIES + BACK)
	me._spine = func(s: float, t: float) -> Vector3:
		var hand := me._hand()
		var over := deg_to_rad(155.0) * (1.0 - smoothstep(-0.16, -0.05, t - 0.05 * s))
		var down := smoothstep(-0.09, 0.0, t) * smoothstep(0.0, 0.3, s)
		var long := (reach - (hand - who.global_position).dot(dir)) * smoothstep(-CRACK_FROM, -0.16, t) * me._still(t, LIES)
		var out := hand + (dir * cos(over) + Vector3.UP * sin(over)) * long * s
		out.y = maxf(lerpf(out.y, who.global_position.y + FLOOR, down), who.global_position.y + FLOOR)
		return out + dir.cross(Vector3.UP) * 0.10 * s * sin(s * 13.0 + t * 7.0)
	return me


## Si aggrappa a `hook`, sul pavimento, e lui ci si tira: tesa per `seconds`, poi torna.
static func haul(who: Enemy, bone: StringName, hook: Vector3, seconds: float) -> LinenBand:
	var me := _of(who, bone, 0.0, seconds + BACK)
	me._spine = func(s: float, t: float) -> Vector3:
		var hand := me._hand()
		var far := smoothstep(0.0, SHOOTS, t) * me._still(t, seconds)
		var slack := 1.0 - smoothstep(SHOOTS * 0.6, SHOOTS * 1.4, t) * (1.0 - smoothstep(seconds - 0.05, seconds + 0.05, t))
		return hand.lerp(hook, far * s) + Vector3.UP * 0.16 * slack * sin(s * 9.0 + t * 30.0) * s
	return me


## Va a prendere l'osso `what` e lo porta alla mano: arriva fra `seconds`.
static func fetch(who: Enemy, bone: StringName, what: StringName, seconds: float) -> LinenBand:
	var me := _of(who, bone, 0.0, seconds + 0.12)
	me._spine = func(s: float, t: float) -> Vector3:
		var hand := me._hand()
		var to := who.bone_at(what).origin
		return hand.lerp(to, s * smoothstep(0.0, SHOOTS, t)) + Vector3.UP * 0.09 * sin(s * PI) * sin(t * 22.0)
	return me


## Resta attorno alle gambe di `prey`, sempre più stretta, finché dura.
static func wrap(who: Enemy, prey: Node3D, seconds: float) -> LinenBand:
	var me := _of(who, &"", 0.0, seconds)
	me._spine = func(s: float, t: float) -> Vector3:
		var tight := lerpf(1.1, 0.27, smoothstep(0.0, 0.16, t)) + 0.12 * smoothstep(seconds - 0.3, seconds, t)
		var turn := s * TAU * 2.3 + 3.0 * (1.0 - smoothstep(0.0, 0.2, t))
		var high := lerpf(0.16, 0.62, s) * (1.0 - smoothstep(seconds - 0.3, seconds, t)) + FLOOR
		return prey.global_position + Vector3(sin(turn) * tight, high + 0.03 * sin(turn * 1.7), cos(turn) * tight)
	return me


## Un brandello strappato da `from` con velocità `push`: svolazza, cade e resta un momento a terra.
static func tear(who: Enemy, from: Vector3, push: Vector3) -> LinenBand:
	var me := _of(who, &"", 0.0, FLIES)
	me._look.set_shader_parameter(&"half_width", 0.05)
	var floor_y := who.global_position.y + FLOOR
	var waves := randf() * TAU
	me._spine = func(s: float, t: float) -> Vector3:
		var age := maxf(t - 0.16 * s, 0.0)
		var ran := (1.0 - exp(-2.2 * age)) / 2.2       # l'aria la frena subito
		var out := from + push * ran + Vector3.DOWN * 0.95 * age * age / (0.55 + age)
		out += Vector3(sin(waves + age * 6.0 + s * 4.0), 0.5 * cos(waves + age * 5.0 + s * 5.0), cos(waves * 1.7 + age * 5.0 + s * 4.0)) * 0.13 * minf(age * 3.0, 1.0)
		out.y = maxf(out.y, floor_y + 0.012 * sin(s * 20.0 + waves))
		return out
	return me


## Lo shader non deve prepararsi a metà scontro: una nel caricamento, dal `warm` di chi la usa.
static func warm(holder: Node3D, at: Vector3) -> void:
	var me := LinenBand.new()
	for i in POINTS:
		me._points[i] = Vector3(i * 0.05, 0.3, 0.0)
	me._look.set_shader_parameter(&"spine", me._points)
	me.set_process(false)
	holder.add_child(me)
	me.global_position = at


# --- come va ------------------------------------------------------------------------------------------------------------------------------

static func _of(who: Enemy, bone: StringName, from: float, ends: float) -> LinenBand:
	var me := LinenBand.new()
	me._who = who
	me._bone = bone
	me._time = from
	me._ends = ends
	me.top_level = true
	me._look.set_shader_parameter(&"seed", randf() * 10.0)
	me.dye.call_deferred(who)
	who.get_parent().add_child(me)
	me.global_position = who.global_position
	return me


## Del colore delle bende che ha addosso.
func dye(who: Enemy) -> void:
	if not is_instance_valid(who) or not who.has_method(&"linen"):
		return
	var how: Dictionary = who.call(&"linen")
	for part: String in how:
		_look.set_shader_parameter(StringName(part), how[part])


## Si accende della luce di chi la muove, e si spegne in `seconds`.
func flash(peak: float, seconds: float) -> void:
	GaldrEffect.glide(create_tween(), _look, &"heat", peak, 0.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Il colpo non c'è più: torna alla mano da dove si trova.
func drop() -> void:
	if _dropped == INF:
		_dropped = _time
		_ends = minf(_ends, _time + BACK)


func _process(delta: float) -> void:
	_time += delta
	if _time >= _ends or not is_instance_valid(_who):
		queue_free()
		return
	for i in POINTS:
		_points[i] = _spine.call(i / float(POINTS - 1), _time) - global_position
	_look.set_shader_parameter(&"spine", _points)
	_look.set_shader_parameter(&"shown", clampf((_ends - _time) / 0.12, 0.0, 1.0))


func _hand() -> Vector3:
	return _who.bone_at(_bone).origin


## Quanta ne è ancora fuori: tutta fino a `until`, poi rientra. Lasciata prima, rientra da lì.
func _still(t: float, until: float) -> float:
	var from := minf(until, _dropped)
	return 1.0 - smoothstep(from, from + BACK, t)


static func _weave() -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ROWS + 1:
		for side: float in [-1.0, 1.0]:
			made.set_normal(Vector3.UP)
			made.set_uv(Vector2(side * 0.5 + 0.5, float(i) / ROWS))
			made.add_vertex(Vector3(side, 0.0, 0.0))
	for i in ROWS:
		for k: int in [0, 1, 2, 2, 1, 3]:
			made.add_index(i * 2 + k)
	return made.commit()
