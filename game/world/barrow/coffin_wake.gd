class_name CoffinWake
extends Node3D
## Quello che si vede attorno a chi si sveglia nel sarcofago dopo secoli (docs/dungeon.md → «Come si alza dal sarcofago»): la luce del suo
## fuoco che esce dalla vasca, l'aria chiusa che trabocca dal bordo, la polvere che ha addosso e che perde, gli occhi e le rune spenti
## finché non alza la testa. Un colore solo, quello del tumulo (`BarrowKit.fire`). I momenti li dà BarrowCoffin.

const COAT := preload("res://game/world/barrow/grave_dust.gdshader")
const GLOW := preload("res://game/world/barrow/grave_light.gdshader")
const GRAIN := preload("res://assets/creatures/crumble_grain_v01.png")
const SHEETS := 4                      ## teli di luce dentro la vasca
const HIGH := 2.3                      ## metri a cui arriva la luce
const FRONT := Vector2(2.4, 6.5)       ## forza e portata della luce che lo mostra: quelle che seguono il PG non arrivano fin qui
const UNDER := Vector2(3.2, 3.2)       ## …e di quella che sale dalla vasca
const CRUMBLE := 0.09                  ## secondi fra un filo di polvere che gli cade di dosso e l'altro
const SHED: Array[StringName] = [&"Head", &"LeftUpperArm", &"RightUpperArm", &"LeftLowerArm", &"RightLowerArm", &"UpperChest", &"Chest", &"Hips"]

var _size := Vector3.ONE
var _who: Enemy
var _skeleton: Skeleton3D
var _lid: Node3D
var _glow := ShaderMaterial.new()
var _coats := {}                       ## texture di quello che fa luce (o niente) → polvere
var _sheets: Array[MeshInstance3D] = []
var _under: OmniLight3D
var _lights: Array[Array] = []         ## quello che in lui fa luce: [mesh, superficie, materiale di prima, copia, quanta]
var _dust := BarrowKit.DUST.lerp(Color(BarrowKit.look.mist_color, BarrowKit.DUST.a), 0.55) if BarrowKit.look else BarrowKit.DUST
var _left := 0.0                       ## quanta polvere perde ancora
var _next := 0.0


func _init(size: Vector3, lid: Node3D) -> void:
	_size = size
	_lid = lid
	_glow.shader = GLOW
	_glow.set_shader_parameter(&"mist", BarrowKit.MIST)


func _ready() -> void:
	set_process(false)
	_glow.set_shader_parameter(&"color", BarrowKit.fire)
	var quad := QuadMesh.new()
	quad.size = Vector2(CoffinRise.INSIDE.x * 2.0 * _size.x, HIGH)
	quad.material = _glow
	for i in SHEETS:
		var sheet := MeshInstance3D.new()
		sheet.mesh = quad
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.visible = false
		add_child(sheet)
		sheet.position = Vector3(0.0, CoffinRise.INSIDE.y * _size.y + HIGH * 0.5, lerpf(-0.8, 0.8, i / (SHEETS - 1.0)) * CoffinRise.INSIDE.z * _size.z)
		_sheets.append(sheet)


## Sotto la schermata di caricamento (LoadingScreen): i due materiali si disegnano una volta, così il risveglio non scatta.
static func warm(holder: Node3D, at: Vector3) -> void:
	for shader: Shader in [COAT, GLOW]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = QuadMesh.new()
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter(&"strength", 0.01)
		material.set_shader_parameter(&"lid", 10.0)
		mesh.material_override = material
		holder.add_child(mesh)
		mesh.global_position = at


## Chi ci dorme: grigio di polvere, occhi e rune spenti.
func cover(who: Enemy) -> void:
	_who = who
	_skeleton = who.find_child("GeneralSkeleton", true, false)
	for mesh: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
		var shines: Texture2D = null
		for i in mesh.mesh.get_surface_count():
			var was := mesh.get_active_material(i) as BaseMaterial3D
			if was and was.emission_enabled:
				var now := was.duplicate() as BaseMaterial3D
				now.emission_energy_multiplier = 0.0
				_lights.append([mesh, i, mesh.get_surface_override_material(i), now, was.emission_energy_multiplier])
				mesh.set_surface_override_material(i, now)
				shines = was.emission_texture
		if not _coats.has(shines):
			var coat := ShaderMaterial.new()
			coat.shader = COAT
			coat.render_priority = -1       # prima di fiato, sbuffi e luce: dopo, li bucherebbe a puntini
			coat.set_shader_parameter(&"grain", GRAIN)
			coat.set_shader_parameter(&"lights", shines)
			_coats[shines] = coat
		mesh.material_overlay = _coats[shines]


## Sbuffo dalla pietra (come BarrowKit.dust), del colore di questo tumulo.
func puff(at: Vector3, extents: Vector3, many: int) -> void:
	_puff(at, many, {color = _dust, spread = extents, speed = 0.7, lift = 0.5, size = 0.34, life = 1.1, fall = 1.2, bits = 0.35})


## Un colpo da dentro: la polvere salta dal coperchio.
func knock(strength: float) -> void:
	var rim := CoffinRise.OUTSIDE * _size
	puff(Vector3(0.0, rim.y + 0.15, 0.0), Vector3(rim.x, 0.03, rim.z), roundi(26.0 * strength))
	for side: float in [-1.0, 1.0]:       # e fila giù dalla fessura
		_puff(Vector3(rim.x * side, rim.y, 0.0), roundi(10.0 * strength), {color = _dust, spread = Vector3(0.04, 0.02, rim.z), speed = 0.2, lift = 0.0, size = 0.14, life = 0.9, fall = 3.0, bits = 0.8})


## Si apre: la luce esce, l'aria chiusa trabocca, lui comincia a perdere polvere.
func open() -> void:
	set_process(true)
	for sheet in _sheets:
		sheet.visible = true
	var slides := CoffinRise.when(CoffinRise.SLIDES)
	var stands := CoffinRise.when(CoffinRise.STANDS)
	var ends := CoffinRise.when(CoffinRise.LENGTH)
	var glow := create_tween()
	glow.tween_method(_shine, 0.0, 1.0, slides + 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	glow.tween_method(_shine, 1.0, 0.65, stands - slides - 0.9)
	glow.tween_method(_shine, 0.65, 0.0, 1.6)
	_under = BarrowKit.lamp(UNDER.y)
	_under.light_color = BarrowKit.fire
	add_child(_under)
	_under.position = Vector3(0.0, CoffinRise.INSIDE.y * _size.y + 0.15, CoffinRise.INSIDE.z * _size.z * 0.35)
	var front := BarrowKit.lamp(FRONT.y)
	add_child(front)
	front.position = Vector3(-0.8, 3.0, (CoffinRise.OUTSIDE.z * _size.z + CoffinRise.STEP_OUT) + 0.6)
	var lamp := create_tween()
	lamp.tween_property(front, ^"light_energy", FRONT.x, CoffinRise.when(CoffinRise.GRABS[1]))
	lamp.tween_interval(ends - CoffinRise.when(CoffinRise.GRABS[1]))
	lamp.tween_property(front, ^"light_energy", 0.0, 1.5)
	lamp.tween_callback(front.queue_free)
	var air := create_tween()
	air.tween_interval(slides + 0.25)
	air.tween_callback(_motes.bind(18))
	for i in 11:
		air.tween_callback(_spill.bind(1.0 - i / 12.0, i < 4))
		air.tween_interval(0.26)
	var dust := create_tween()
	dust.tween_interval(CoffinRise.when(1.5))
	dust.tween_property(self, ^"_left", 1.0, 1.0)
	dust.tween_interval(stands - CoffinRise.when(1.5) - 1.0)
	dust.tween_property(self, ^"_left", 0.0, ends - stands)
	var coat := create_tween()
	coat.tween_interval(CoffinRise.when(CoffinRise.GRABS[1]))
	coat.tween_method(_clean, 0.0, 0.4, stands - CoffinRise.when(CoffinRise.GRABS[1]))
	coat.tween_method(_clean, 0.4, 1.0, ends - stands)
	coat.tween_callback(_bare)


## Alza la testa: gli occhi si accendono, e con loro le rune, il ghiaccio o la brace che ha addosso. Il primo respiro dopo secoli.
func kindle() -> void:
	for light in _lights:
		var now: BaseMaterial3D = light[3]
		var tween := create_tween()
		tween.tween_property(now, ^"emission_energy_multiplier", light[4] * 3.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(now, ^"emission_energy_multiplier", light[4], 1.1).set_trans(Tween.TRANS_SINE)
	if _under:
		var flare := create_tween()
		flare.tween_property(_under, ^"light_energy", UNDER.x * 1.7, 0.16)
		flare.tween_property(_under, ^"light_energy", UNDER.x * 0.65, 0.9)
	_motes(14)
	var head := _bone(&"Head")
	var ahead := _who.global_basis.z
	Flurry.puff(head + ahead * 0.24, 9, {color = Flurry.BREATH.lerp(Color(BarrowKit.fire, Flurry.BREATH.a), 0.3) * Color(1.7, 1.7, 1.7, 1.2), ahead = ahead * 1.1, spread = 0.05, speed = 0.25,
			lift = 0.15, size = 0.24, life = 1.1, fall = -0.15, drag = 1.4, bits = 0.0})


## Si raddrizza: quello che gli era rimasto sulle spalle viene giù insieme.
func shake_off() -> void:
	for bone: StringName in [&"Head", &"LeftUpperArm", &"RightUpperArm"]:
		Flurry.puff(_bone(bone) + Vector3.UP * 0.08, 14, {color = _dust, spread = Vector3(0.18, 0.06, 0.18), speed = 0.35, lift = 0.1, size = 0.22, life = 1.4, fall = 2.6, drag = 0.7, bits = 0.55})


## Tocca terra col suo peso: la polvere corre via tutto attorno.
func land(at: Vector3) -> void:
	for i in 12:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
		_puff(at + way * 0.3 + Vector3.UP * 0.08, 4, {color = _dust, ahead = way * 2.6, spread = 0.12, speed = 0.4, lift = 0.35, size = 0.34, life = 1.2, fall = 0.8, drag = 2.6, bits = 0.3})


func _process(delta: float) -> void:
	_glow.set_shader_parameter(&"lid", _lid.position.x - CoffinRise.LID.x * _size.x if _lid.position.y >= CoffinRise.OUTSIDE.y * _size.y - 0.02 else 10.0)
	_next -= delta
	if _left > 0.05 and _next <= 0.0:      # fili di polvere da dove si muove
		_next = CRUMBLE / _left
		Flurry.puff(_bone(SHED[randi() % SHED.size()]), 2, {color = _dust, spread = 0.12, speed = 0.12, lift = 0.0, size = 0.15, life = 1.2, fall = 3.2, drag = 0.5, bits = 0.75})


func _shine(level: float) -> void:
	_glow.set_shader_parameter(&"strength", level * 0.9)
	if _under:
		_under.light_energy = level * UNDER.x
	for sheet in _sheets:
		sheet.visible = level > 0.0


## L'aria chiusa da secoli: passa il bordo, scende lungo la pietra e striscia via. All'inizio solo dal lato già aperto.
func _spill(much: float, one_side: bool) -> void:
	var rim := CoffinRise.OUTSIDE * _size
	var tint := Color(BarrowKit.look.mist_color.lerp(BarrowKit.fire, 0.45) * 0.8, 0.34)
	for way: Vector3 in [Vector3.LEFT] if one_side else [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK]:
		var along := Vector3(absf(way.z) * rim.x, 0.03, absf(way.x) * rim.z) * 0.85
		_puff(Vector3(way.x * rim.x, rim.y + 0.05, way.z * rim.z), roundi(5.0 * much), {color = tint, ahead = way * 0.75, spread = along, speed = 0.16, lift = 0.05, size = 0.5, life = 1.75, fall = 1.7, drag = 0.5, bits = 0.0})
		_puff(Vector3(way.x * (rim.x + 0.35), 0.16, way.z * (rim.z + 0.35)), roundi(4.0 * much), {color = tint, ahead = way * 0.9, spread = along, speed = 0.2, lift = 0.0, size = 0.62, life = 1.9, fall = 0.0, drag = 0.7, bits = 0.0})


## Faville del suo fuoco che salgono dalla vasca.
func _motes(many: int) -> void:
	Burst.spawn(self, to_global(Vector3(0.0, CoffinRise.OUTSIDE.y * _size.y, 0.2)), {count = many, color = Color(BarrowKit.fire, 0.9), size = 0.05, speed = 0.7, seconds = 2.2, fall = 0.35, radius = 0.5,
			lift = 1.0, spread = 40.0, drag = 0.3, glow = true})


func _clean(gone: float) -> void:
	for coat: ShaderMaterial in _coats.values():
		coat.set_shader_parameter(&"gone", gone)


## Pulito: i suoi materiali tornano quelli di prima.
func _bare() -> void:
	if is_instance_valid(_who):
		for mesh: MeshInstance3D in _who.find_children("*", "MeshInstance3D", true, false):
			if mesh.material_overlay in _coats.values():
				mesh.material_overlay = _who.shade if _who is Enemy else null
		for light in _lights:
			(light[0] as MeshInstance3D).set_surface_override_material(light[1], light[2])
	_lights.clear()
	set_process(false)
	_under.queue_free()
	_under = null
	for sheet in _sheets:
		sheet.queue_free()
	_sheets.clear()


func _bone(bone: StringName) -> Vector3:
	var i := _skeleton.find_bone(bone)
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(i).origin if i >= 0 else _who.global_position + Vector3.UP


func _puff(at: Vector3, count: int, wish: Dictionary) -> void:
	if wish.has("ahead"):
		wish.ahead = global_basis * (wish.ahead as Vector3)
	Flurry.puff(to_global(at), count, wish)
