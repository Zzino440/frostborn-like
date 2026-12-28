class_name WeaponTrail
extends MeshInstance3D
## Scia dell'arma: un nastro fra impugnatura e punta del modello in mano, da poco prima a poco dopo l'impatto. Un disegno solo,
## senza luci né ombra. Un affondo (`ActionData.thrust`) lascia una striscia corta e dritta. Gli attrezzi non ce l'hanno.
## Quella dei nemici (`follow`) la guida BlowTrail: senza arma segue una mano o una zampa (`limb`, `claws`).
##   trail.sweep(model, item, action, from)    # parte quel colpo della catena dal secondo `from` della clip (Player._start_swing)
##   trail.strong = true               # colpo speciale delle rune, terzo colpo, mossa: d'oro
##   trail.stop()                      # colpo interrotto: quello che c'è sfuma
## Il tempo è quello di gioco: col fermo immagine si ferma anche lei. A 30 fotogrammi al secondo i punti presi sono 5–7 e fra
## due la lama gira anche di 90°: il nastro li unisce con una curva (Catmull-Rom) di SEGMENTS pezzi, girando attorno alla mano.
## Lo shader non deve prepararsi al primo colpo di uno scontro: `WeaponTrail.warm(parent, at)` ne disegna uno nel caricamento.

const BEFORE := 0.15                   ## secondi prima dell'impatto da cui si vede
const AFTER := 0.08                    ## …e dopo (in un giro, da quando la lama l'ha finito)
const FADE := 0.12                     ## secondi per sparire
const SEGMENTS := 20
const STEP := 0.02                     ## metri: un punto più vicino di così all'ultimo lo sostituisce (fermo immagine, molti fps)
const STREAK_WIDTH := 0.3              ## striscia dell'affondo, metri: larga più della punta, o il modello la copre
const STREAK_LENGTH := 1.3
const STREAK_LEAD := 0.2               ## quanto va oltre la punta
const STREAK_TRAVEL := 0.35            ## metri di corsa della punta perché si veda del tutto
const OPACITY := 0.8
const STEEL := Color(0.86, 0.91, 0.96)
const GOLD := Color(1.0, 0.78, 0.4)
const EMBER := Color(1.0, 0.5, 0.16)
const EMBER_WIDE := 0.26               ## metri
const TINT := 0.35                     ## quanto entra il colore della rarità
const RARITY := { ItemData.Rarity.UNCOMMON: &"uncommon_line", ItemData.Rarity.RARE: &"rare_line", ItemData.Rarity.EPIC: &"epic_line" }

static var _material: ShaderMaterial
static var _ends := {}                 ## scena dell'arma → [impugnatura, punta] nello spazio della sua radice

var strong := false
var limb := 0.0                        ## metri: quanto è largo il segno di una mano o di una zampa (0 = arma, da impugnatura a punta)
var claws := false                     ## …e se sono graffi

var _skeleton: Skeleton3D
var _blade: Node3D                     ## il modello in mano, o l'osso
var _tint := STEEL
var _thrust := false
var _grip := Vector3.ZERO
var _tip := Vector3.ZERO
var _time := 0.0                       ## secondi da quando si comincia a prendere punti (negativo = aspetta)
var _until := 0.0                      ## …e fino a quando
var _fade := 1.0
var _grips := PackedVector3Array()
var _tips := PackedVector3Array()
var _frame := -1                       ## fotogramma dell'ultimo punto: lo scheletro può aggiornarsi più volte
var _ribbon := ImmediateMesh.new()


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _ribbon
	material_override = _shared()
	hide()
	set_process(false)


func sweep(model: CharacterModel, item: ItemData, action: ActionData, from := 0.0) -> void:
	var held := model.held_model()
	if not held:
		return
	_thrust = action.thrust
	limb = EMBER_WIDE if item.staff else 0.0
	if item.staff:                     # il bastone: solo la brace si lascia dietro una striscia di fuoco
		follow(model.skeleton, (held as Staff).ember, action.seconds(from, action.impact_time), EMBER)
		return
	follow(model.skeleton, held, action.seconds(from, action.impact_time),
			STEEL.lerp(_rarity_color(item.rarity), TINT) if RARITY.has(item.rarity) else STEEL, action.seconds(0.0, action.whirl))
	strong = action.golden


## `blade` (un'arma, o l'osso di una mano) arriva al colpo fra `left` secondi e continua a correre per `longer`.
func follow(skeleton: Skeleton3D, blade: Node3D, left: float, tint: Color, longer := 0.0) -> void:
	if _skeleton != skeleton:          # i punti si prendono a scheletro aggiornato: in _process l'arma sarebbe quella di prima
		_skeleton = skeleton
		skeleton.skeleton_updated.connect(_sample)
	_blade = blade
	if limb == 0.0:
		var ends := _ends_of(blade)
		_grip = ends[0]
		_tip = ends[1]
	else:                              # segue il punto dov'è, non le misure dell'arma di prima
		_grip = Vector3.ZERO
		_tip = Vector3.ZERO
	_tint = tint
	strong = false
	_time = BEFORE - left
	_until = BEFORE + longer + AFTER
	_fade = 1.0
	_grips.clear()
	_tips.clear()
	_ribbon.clear_surfaces()
	show()
	set_process(true)


## Metri corsi finora dalla punta.
func road() -> float:
	var far := 0.0
	for i in _tips.size() - 1:
		far += _tips[i].distance_to(_tips[i + 1])
	return far


## Il colpo non c'è più: niente punti nuovi, quello che si vede sfuma.
func stop() -> void:
	_time = maxf(_time, _until)


func _process(delta: float) -> void:
	_time += delta
	if _time <= _until:
		return
	_fade -= delta / FADE
	if _fade <= 0.0 or _tips.size() < 2:
		hide()
		set_process(false)
		_ribbon.clear_surfaces()
		return
	_draw_ribbon()


func _sample() -> void:
	if not is_processing() or not is_inside_tree() or _time < 0.0 or _time > _until or not is_instance_valid(_blade) or _blade.is_queued_for_deletion():
		return
	var tip := _blade.global_transform * _tip
	var again := _frame == Engine.get_process_frames() or (not _tips.is_empty() and _tips[-1].distance_to(tip) < STEP)
	if again and not _tips.is_empty():
		_tips[-1] = tip
		_grips[-1] = _blade.global_transform * _grip
	else:
		_tips.append(tip)
		_grips.append(_blade.global_transform * _grip)
	_frame = Engine.get_process_frames()
	if _tips.size() >= 2:
		_draw_ribbon()


func _draw_ribbon() -> void:
	var color := (GOLD if strong else _tint).srgb_to_linear()
	_ribbon.clear_surfaces()
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	if limb > 0.0:
		_add_swipe(color)
	elif _thrust:
		_add_streak(color)
	else:
		_add_fan(color)
	_ribbon.surface_end()


## Ventaglio: punti a distanze uguali lungo la strada della punta, più chiaro verso l'arma.
func _add_fan(color: Color) -> void:
	var last := _tips.size() - 1
	var road := PackedFloat32Array([0.0])
	for i in last:
		road.append(road[i] + maxf(_tips[i].distance_to(_tips[i + 1]), 0.001))
	var at := 0
	for k in SEGMENTS + 1:
		var u := float(k) / SEGMENTS
		while at < last - 1 and road[at + 1] < u * road[last]:
			at += 1
		var t := clampf((u * road[last] - road[at]) / (road[at + 1] - road[at]), 0.0, 1.0)
		var before := maxi(at - 1, 0)
		var after := mini(at + 2, last)
		var grip := _grips[at].cubic_interpolate(_grips[at + 1], _grips[before], _grips[after], t)
		var from := _tips[at] - _grips[at]
		var to := _tips[at + 1] - _grips[at + 1]
		var blade := from.cubic_interpolate(to, _tips[before] - _grips[before], _tips[after] - _grips[after], t)
		blade = blade.normalized() * lerpf(from.length(), to.length(), t)   # la lama non si accorcia: gira
		_add_pair(grip, grip + blade, Color(color, OPACITY * _fade * u), 0.0)


## Affondo: striscia lungo l'asta fino a poco oltre il punto più lontano toccato dalla punta, di taglio verso la camera.
func _add_streak(color: Color) -> void:
	var far := 0
	for i in _tips.size():
		if _tips[0].distance_squared_to(_tips[i]) > _tips[0].distance_squared_to(_tips[far]):
			far = i
	var axis := (_tips[far] - _grips[far]).normalized()
	var to := _tips[far] + axis * STREAK_LEAD
	var from := to - axis * STREAK_LENGTH
	var shown := OPACITY * _fade * clampf(_tips[0].distance_to(_tips[far]) / STREAK_TRAVEL, 0.0, 1.0)
	var camera := get_viewport().get_camera_3d()
	var side := axis.cross(camera.global_basis.z if camera else Vector3.UP).normalized() * STREAK_WIDTH * 0.5
	for i in SEGMENTS + 1:
		var u := float(i) / SEGMENTS
		var at := from.lerp(to, u)
		var width := side * minf(u * 1.4, (1.0 - u) * 4.0)   # sottile in coda, a punta davanti
		_add_pair(at - width, at + width, Color(color, shown * u), 1.0)


## Mano o zampa: una fascia lungo la strada che ha fatto, di taglio verso la camera, sottile in coda.
func _add_swipe(color: Color) -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_basis.z if camera else Vector3.UP
	var last := _tips.size() - 1
	for k in SEGMENTS + 1:
		var u := float(k) / SEGMENTS
		var i := mini(floori(u * last), last - 1)
		var t := u * last - i
		var before := _tips[maxi(i - 1, 0)]
		var after := _tips[mini(i + 2, last)]
		var at := _tips[i].cubic_interpolate(_tips[i + 1], before, after, t)
		var side := (after - before).cross(eye).normalized() * limb * 0.5 * minf(0.25 + u * 1.1, (1.0 - u) * 5.0 + 0.15)
		_add_pair(at - side, at + side, Color(color, OPACITY * _fade * u), 2.0 if claws else 1.0)


func _add_pair(a: Vector3, b: Vector3, color: Color, kind: float) -> void:
	_ribbon.surface_set_color(color)
	_ribbon.surface_set_uv(Vector2(kind, 0.0))
	_ribbon.surface_add_vertex(a)
	_ribbon.surface_set_color(color)
	_ribbon.surface_set_uv(Vector2(kind, 1.0))
	_ribbon.surface_add_vertex(b)


## Impugnatura (punto `Grip`) e punta: l'estremo del modello più lontano dalla mano lungo il suo asse lungo. Una volta per arma.
static func _ends_of(held: Node3D) -> Array:
	if held.has_node(^"Tip"):              # un'arma che fa parte del modello (la sbarra del Portachiusa): solo i due punti
		return [(held.get_node(^"Grip") as Node3D).position, (held.get_node(^"Tip") as Node3D).position]
	var scene := held.scene_file_path
	if not _ends.has(scene):
		var box := AABB()
		var first := true
		for part: MeshInstance3D in held.find_children("*", "MeshInstance3D", true, false):
			var here := Transform3D.IDENTITY
			var node: Node3D = part
			while node != held:
				here = node.transform * here
				node = node.get_parent()
			var its := here * part.get_aabb()
			box = its if first else box.merge(its)
			first = false
		var grip_point := held.get_node_or_null(^"Grip") as Node3D
		var grip := grip_point.position if grip_point else box.position
		var axis := box.get_longest_axis_index()
		var tip := box.get_center()
		tip[axis] = box.end[axis] if box.end[axis] - grip[axis] > grip[axis] - box.position[axis] else box.position[axis]
		_ends[scene] = [grip, tip]
	return _ends[scene]


static func _rarity_color(rarity: ItemData.Rarity) -> Color:
	var theme := ThemeDB.get_project_theme()
	return theme.get_color(RARITY[rarity], &"Rarity") if theme and theme.has_color(RARITY[rarity], &"Rarity") else STEEL


static func _shared() -> ShaderMaterial:
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://game/systems/combat/weapon_trail.gdshader")
	return _material


## La coda di una freccia: una striscia ferma dietro a chi vola verso −Z, che si sposta con lei e finisce a punta.
static func tail(length: float, width: float, tint: Color) -> MeshInstance3D:
	var me := MeshInstance3D.new()
	var strip := ImmediateMesh.new()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 9:
		var u := i / 8.0                   # 0 in coda, 1 alla freccia
		for edge in 2:
			strip.surface_set_color(Color(tint.srgb_to_linear(), OPACITY * u))
			strip.surface_set_uv(Vector2(1.0, edge))
			strip.surface_add_vertex(Vector3((edge - 0.5) * width * sqrt(u), 0.0, length * (1.0 - u)))
	strip.surface_end()
	me.mesh = strip
	me.material_override = _shared()
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return me


## Una scia ferma in `at`, per far preparare lo shader durante il caricamento (coperta dalla schermata). Se ne va con `parent`.
static func warm(parent: Node, at: Vector3) -> WeaponTrail:
	var me := WeaponTrail.new()
	parent.add_child(me)
	me._grips = [at, at + Vector3(0.1, 0.0, 0.0)]
	me._tips = [at + Vector3.UP, at + Vector3(0.5, 1.0, 0.0)]
	me._draw_ribbon()
	me.show()
	return me
