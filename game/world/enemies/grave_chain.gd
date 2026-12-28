class_name GraveChain
extends MeshInstance3D
## La catena dei Legati, da un polso all'altro (docs/dungeon.md → «Le figure delle cripte»): pesa e striscia per terra, si tende quando
## tirano (`taut`), si accorcia se uno se l'avvolge al pugno (`out`), resta sul pavimento quando non la tiene più nessuno. Con un capo solo
## è una frusta. Un disegno solo: POINTS punti si muovono come una fune e lo shader ci stende sopra gli anelli. Solo da vedere: i colpi
## sono di EnemyMoves.

const LONG := 6.0                      ## metri da un polso all'altro
const BURIED := 9.6                    ## …e finché dormono: quella che non serve sta con loro nella bara
const POINTS := 14
const LINKS := 85
const PITCH := 0.114                   ## metri fra un anello e il successivo: grossi, si devono vedere dalla camera di gioco
const LINK := Vector3(0.039, 0.036, 0.017)    ## un anello: mezzo tratto dritto, raggio dei due giri, spessore del ferro
const IRON := Vector3(0.17, 0.15, 0.136)      ## lineare
const EMBER := 0.04                    ## la luce che ci cova sempre
const STEP := 1.0 / 60.0
const ROUNDS := 4                      ## quante volte a ogni passo i punti si rimettono alla loro distanza
const LIES := 0.035                    ## metri da terra di un anello posato
const TIGHTENS := 26.0                 ## m/s con cui si tende…
const LOOSENS := 3.6                   ## …e si allenta
const OFF_RIM := 0.3                   ## metri oltre il bordo della bara a cui la catena ne cade
const SETTLES := 3.0                   ## secondi in cui si posa: poi, finché dormono, non si muove più
const CLIMBS := 0.12                   ## metri a passo con cui sale su una pietra

static var _links: ArrayMesh

var out := LONG                        ## metri che ne restano fuori quando nessuno tira: il resto è avvolto al pugno
var taut := false                      ## la stanno tirando

var _ends: Array[Callable] = [Callable(), Callable()]      ## func() -> Vector3: dov'è il polso che tiene quel capo
var _rims: Array[Vector3] = [Vector3.INF, Vector3.INF]     ## il bordo della bara su cui passa, finché chi la porta non è sceso…
var _steps: Array[Vector3] = [Vector3.INF, Vector3.INF]    ## …e lo zoccolo lì sotto
var _inside: Array[int] = [0, 0]       ## quanti punti stanno ancora dentro
var _stones: Array[Vector3] = []       ## le bare: la catena ci passa sopra, non attraverso
var _long := LONG                      ## metri fuori adesso
var _now := PackedVector3Array()
var _was := PackedVector3Array()
var _fixed := PackedByteArray()        ## chi non cade: un polso, il bordo di pietra
var _left := 0.0
var _lain := 0.0
var _look := ShaderMaterial.new()
var _light: Tween


func _init() -> void:
	if _links == null:
		_links = _forge()
	mesh = _links
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-6.0, -4.0, -6.0), Vector3(12.0, 8.0, 12.0))
	top_level = true
	process_priority = 1                   # dopo che i polsi si sono mossi
	_look.shader = preload("res://game/world/enemies/grave_chain.gdshader")
	_look.set_shader_parameter(&"pitch", PITCH)
	_look.set_shader_parameter(&"heat", EMBER)
	material_override = _look
	_now.resize(POINTS)
	_fixed.resize(POINTS)


## Un capo (0 o 1) a chi sa dire dov'è il suo polso.
func hold(end: int, by: Callable) -> void:
	_ends[end] = by


## Il colore della terra in cui è sepolto chi la porta, e della sua luce.
func wear(tint: Color, glow: Color) -> void:
	var lit := tint.srgb_to_linear()
	_look.set_shader_parameter(&"color", IRON * Vector3(lit.r, lit.g, lit.b))
	_look.set_shader_parameter(&"glow", glow)


## Chi tiene quel capo dorme nella bara in `stone`: la catena ne esce sotto il coperchio, passa sul bordo in `rim` e sullo zoccolo in `step`.
func lay(end: int, stone: Vector3, rim: Vector3, step: Vector3) -> void:
	_stones.append(stone)
	_rims[end] = rim
	_steps[end] = step
	out = BURIED


## Non la tiene più nessuno: cade dov'è.
func let_go() -> void:
	_ends = [Callable(), Callable()]
	out = LONG
	taut = false


## Tesa di colpo: vibra e la luce la prende tutta.
func snap(peak := 3.2) -> void:
	taut = true
	_long = _span()
	GaldrEffect.glide(create_tween(), _look, &"twang", 0.075, 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	burn(peak, 0.7)


## Si accende tutta e si spegne in `seconds`.
func burn(peak: float, seconds: float) -> void:
	GaldrEffect.glide(create_tween(), _look, &"heat", peak, EMBER, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## La luce corre dal capo `end` all'altro in `seconds`.
func shine(end: int, seconds: float, peak := 2.6) -> void:
	if _light:
		_light.kill()
	_light = create_tween()
	_look.set_shader_parameter(&"pulse", peak)
	GaldrEffect.glide(_light, _look, &"pulse_at", -0.15 + 1.3 * end, 1.15 - 1.3 * end, seconds)
	_light.tween_callback(_look.set_shader_parameter.bind(&"pulse", 0.0))


## Uno strattone dal capo `end`: un'onda che va verso l'altro.
func flick(end: int, strength := 1.0) -> void:
	if _was.is_empty():
		return
	for i in range(1, 6):
		var k := i if end == 0 else POINTS - 1 - i
		_was[k] -= Vector3(0.0, 0.075, 0.0) * strength * sin(PI * i / 6.0)


## Dov'è adesso il capo `end`.
func tip(end: int) -> Vector3:
	return _now[(POINTS - 1) * end]


## Lo shader non deve prepararsi a metà scontro: una nel caricamento, dal `warm` di chi la usa.
static func warm(holder: Node3D, at: Vector3) -> void:
	var me := GraveChain.new()
	for i in POINTS:
		me._now[i] = Vector3(i * 0.05, 0.3, 0.0)
	me._look.set_shader_parameter(&"spine", me._now)
	me.set_process(false)
	holder.add_child(me)
	me.global_position = at


# --- come va ------------------------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	for i in 2:
		_fixed[(POINTS - 1) * i] = 1 if _ends[i].is_valid() else 0
		if _ends[i].is_valid():
			_now[(POINTS - 1) * i] = _ends[i].call()
	if _was.is_empty():
		_lay_out()
	if _rims[0].is_finite() and _rims[1].is_finite():
		_lain += delta
		if _lain > SETTLES and _now[0] == _was[0] and _now[-1] == _was[-1]:
			return
	for i in 2:
		if _rims[i].is_finite():
			_over_rim(i)
	var span := _span()
	_long = maxf(move_toward(_long, span if taut else out, (TIGHTENS if taut else LOOSENS) * delta), span * 1.0005)
	_left = minf(_left + delta, STEP * 3.0)
	while _left >= STEP:
		_left -= STEP
		_fall()
	var straight := smoothstep(0.975, 1.0, span / _long)
	if straight > 0.0:                     # tesa: dritta da un polso all'altro
		for i in range(1, POINTS - 1):
			_now[i] = _now[i].lerp(_now[0].lerp(_now[-1], i / float(POINTS - 1)), straight)
	_draw_there()


## Il punto che sta sul bordo di pietra: quanta ne serve dentro, da lì al polso; quello dopo sullo zoccolo. Sceso lui, cade giù.
func _over_rim(end: int) -> void:
	var hand := _now[(POINTS - 1) * end]
	var rim := _rims[end]
	for i in range(1, 6):
		_fixed[i if end == 0 else POINTS - 1 - i] = 0
	if hand.z > rim.z + OFF_RIM:
		_rims[end] = Vector3.INF
		_inside[end] = 0
		out = LONG if not (_rims[0].is_finite() or _rims[1].is_finite()) else BURIED
		return
	_inside[end] = clampi(ceili(hand.distance_to(rim) / (_long / (POINTS - 1))), 1, 4)
	for point: Array in [[_inside[end], rim], [_inside[end] + 1, _steps[end]]]:
		var i: int = point[0] if end == 0 else POINTS - 1 - point[0]
		_fixed[i] = 1
		_now[i] = point[1]


## Quanto sono lontani i due capi (0 = uno è libero, o passa sul bordo di una bara: resta lenta).
func _span() -> float:
	if _rims[0].is_finite() or _rims[1].is_finite() or not (_ends[0].is_valid() and _ends[1].is_valid()):
		return 0.0
	return _now[0].distance_to(_now[-1])


## Dove sta all'inizio: a terra fra i due, a zig zag; una frusta pende dal suo polso.
func _lay_out() -> void:
	var from := _now[0] if not _rims[0].is_finite() else _rims[0]
	if not _ends[1].is_valid():
		for i in POINTS:
			_now[i] = from + Vector3.DOWN * out * i / float(POINTS - 1)
	else:
		var way := (_now[-1] if not _rims[1].is_finite() else _rims[1]) - from
		for i in range(1, POINTS - 1):
			var p := from + way * i / float(POINTS - 1) + way.cross(Vector3.UP).normalized() * (0.22 if i % 2 else -0.22)
			_now[i] = Vector3(p.x, global_position.y + LIES, p.z)
	_long = out
	_was = _now.duplicate()


## Un passo: cade, striscia, torna lunga quanto deve.
func _fall() -> void:
	for i in POINTS:
		if _fixed[i]:
			_was[i] = _now[i]
			continue
		var p := _now[i]
		var v := ((p - _was[i]) * 0.985).limit_length(0.5)
		if p.y < _floor_at(i) + 0.01:
			v *= 0.7
		_was[i] = p
		p += v
		p.y -= 9.8 * STEP * STEP
		_now[i] = p
	var rest := _long / (POINTS - 1)
	for r in ROUNDS:
		for k in POINTS - 1:
			var i := k if r % 2 == 0 else POINTS - 2 - k
			var way := _now[i + 1] - _now[i]
			var far := way.length()
			if far < 0.0001 or (_fixed[i] and _fixed[i + 1]):
				continue
			way *= (1.0 - rest / far) * (1.0 if far > rest else 0.35)      # tirata è ferro, spinta cede
			if not _fixed[i]:
				_now[i] += way * (1.0 if _fixed[i + 1] else 0.5)
			if not _fixed[i + 1]:
				_now[i + 1] -= way * (1.0 if _fixed[i] else 0.5)
	for i in POINTS:
		var low := _floor_at(i)
		if not _fixed[i] and _now[i].y < low:
			_now[i].y = minf(low, _now[i].y + CLIMBS)
			_was[i].y = maxf(_was[i].y, _now[i].y - 0.02)


## Dove si posa quel punto: il pavimento è alla quota del nodo; dentro la bara, sul fondo; altrimenti sopra le sue pietre.
func _floor_at(i: int) -> float:
	var low := global_position.y + LIES
	if i <= _inside[0] or i >= POINTS - 1 - _inside[1]:
		return low + (CoffinRise.INSIDE.y if _inside[0 if i < POINTS / 2 else 1] else 0.0)
	for stone in _stones:
		var x := absf(_now[i].x - stone.x)
		var z := absf(_now[i].z - stone.z)
		if x < CoffinRise.PLINTH and z < CoffinRise.OUTSIDE.z + 0.25:
			return low + (CoffinRise.OUTSIDE.y if x < CoffinRise.OUTSIDE.x and z < CoffinRise.OUTSIDE.z else 0.21)
	return low


## Il nodo sta in mezzo ai due capi, sul pavimento: lo shader vuole i punti da lì, e chi disegna sa dov'è.
func _draw_there() -> void:
	var middle := (_now[0] + _now[-1]) * 0.5
	global_position = Vector3(middle.x, global_position.y, middle.z)
	var here := PackedVector3Array()
	for p in _now:
		here.append(p - global_position)
	_look.set_shader_parameter(&"spine", here)
	_look.set_shader_parameter(&"out_long", _long)


## Gli anelli in fila, ognuno nel suo spazio (+Z lungo la catena): li mette al loro posto lo shader, che dalla UV sa a che numero è.
static func _forge() -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	const AROUND := 8
	const SIDES := 3
	for link in LINKS:
		for i in AROUND:
			var turn := TAU * (i + 0.5) / AROUND
			var away := Vector3(cos(turn), 0.0, sin(turn))
			var middle := away * LINK.y + Vector3(0.0, 0.0, signf(away.z) * LINK.x)
			for s in SIDES:
				var angle := TAU * s / SIDES
				var n := away * cos(angle) + Vector3.UP * sin(angle)
				made.set_normal(n)
				made.set_uv(Vector2(link, 0.0))
				made.add_vertex(middle + n * LINK.z)
		for i in AROUND:
			for s in SIDES:
				var a := i * SIDES + s
				var b := i * SIDES + (s + 1) % SIDES
				var c := (i + 1) % AROUND * SIDES + s
				var d := (i + 1) % AROUND * SIDES + (s + 1) % SIDES
				for k: int in [a, c, b, b, c, d]:
					made.add_index(link * AROUND * SIDES + k)
	return made.commit()
