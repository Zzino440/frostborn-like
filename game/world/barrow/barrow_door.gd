class_name BarrowDoor
extends StaticBody3D
## Porta di quercia ferrata fra una stanza e l'altra (docs/dungeon.md → «Le porte»). Chiusa, oltre non c'è niente: né da vedere né da
## sentire, tranne un filo di luce sotto e un rumore smorzato. Tre momenti:
##   sbarrata  la stanza non è finita: la sbarra è al suo posto e il segno è spento;
##   pronta    la sbarra si ritira da sola, il segno si accende, il pulsante dice «Apri»;
##   aperta    l'ha aperta il PG: i battenti girano verso il buio, e restano così.
## Il segno inciso dice qualcosa di vero, mai tutto. Origine a terra, sul filo del muro; il davanti è +Z. Di chi sta dietro si
## occupano `Barrow` e `BarrowSide` coi segnali.

signal opening                         ## il PG ha spinto: da adesso si comincia a vedere
signal opened                          ## i battenti sono fermi: da adesso si passa

enum State { BARRED, READY, OPENING, OPEN }

const TIME := 1.2
const WIDE := 0.7                      ## quota di TIME da cui i battenti non sono più fra i piedi: chi spinge camminando non aspetta la fine
const SWING := 86.0                    ## gradi per battente
const LEAF_Z := -0.2                   ## centro dei battenti dietro il filo del muro
const LEAF := Vector3(1.0, 2.3, 0.14)
const SIGN := 1.0                      ## lato del segno (m), metà per battente
const SIGN_Y := 1.34
const HEARD := 4.6                     ## metri da cui si sente cosa c'è dietro
const ICON := preload("res://assets/third_party/game_icons/dungeon_gate.svg")
const CREAK := preload("res://assets/third_party/darkworld/door/door_open_01.ogg")
const GROAN := preload("res://assets/third_party/freesound/ambience/amb_creak_03.ogg")
const LEVER := preload("res://assets/third_party/freesound/barrow/lever.ogg")
const GLOW := preload("res://game/systems/crafting/forge_glow.gdshader")

## Segno → immagine, nome, cosa se ne capisce, rumore dietro la porta e la sua altezza.
const SIGNS: Dictionary[StringName, Array] = {
	&"dead": [preload("res://assets/environment/barrow/barrow_door_sign_dead_v01.png"), "Un teschio", "Dietro, qualcuno non ha finito di morire.",
			preload("res://assets/third_party/freesound/barrow/niche_wake_01.ogg"), 0.8],
	&"axe": [preload("res://assets/environment/barrow/barrow_door_sign_axe_v01.png"), "Un'ascia", "Chi la portava è ancora in piedi.",
			preload("res://assets/third_party/freesound/barrow/niche_wake_02.ogg"), 0.65],
	&"blade": [preload("res://assets/environment/barrow/barrow_door_sign_blade_v01.png"), "Una lama appesa", "Guarda dove metti i piedi.",
			preload("res://assets/third_party/freesound/barrow/trap_axe_01.ogg"), 0.75],
	&"flame": [preload("res://assets/environment/barrow/barrow_door_sign_flame_v01.png"), "Tre lingue di fuoco", "Il legno è caldo sotto la mano.",
			preload("res://assets/third_party/freesound/barrow/trap_fire_02.ogg"), 0.7],
	&"eye": [preload("res://assets/environment/barrow/barrow_door_sign_eye_v01.png"), "Un occhio aperto", "Qui conta guardare, prima di toccare.",
			preload("res://assets/third_party/freesound/barrow/ring_turn_02.ogg"), 0.7],
	&"hoard": [preload("res://assets/environment/barrow/barrow_door_sign_hoard_v01.png"), "Un bracciale spezzato", "Qualcosa è stato chiuso qui dentro.",
			preload("res://assets/third_party/freesound/barrow/barrow_near_03.ogg"), 0.85],
	&"crown": [preload("res://assets/environment/barrow/barrow_door_sign_crown_v01.png"), "Una corona, due occhi chiusi", "Non svegliarlo prima di essere pronto.",
			preload("res://assets/third_party/freesound/barrow/barrow_far_04.ogg"), 0.7],
	&"hand": [preload("res://assets/environment/barrow/barrow_door_sign_hand_v01.png"), "Una mano aperta", "Oltre il legno, solo silenzio.",
			preload("res://assets/third_party/freesound/barrow/barrow_near_01.ogg"), 0.8],
	&"worn": [preload("res://assets/environment/barrow/barrow_door_sign_worn_v01.png"), "Un segno grattato via", "Qualcuno non voleva che si sapesse.",
			preload("res://assets/third_party/freesound/barrow/barrow_far_03.ogg"), 0.8],
}

static var _told: Dictionary[StringName, bool] = {}     ## segni già spiegati: la seconda volta parlano da soli
static var _halves: Array[ArrayMesh] = []
static var _planks: Dictionary[String, ArrayMesh] = {}
static var _crack_mat: ShaderMaterial

var state := State.BARRED
var sign_name := &"worn"
var on_floor := false                  ## porta di lato: dalla camera i battenti sono di taglio, il segno si ripete a terra
var pin := 0.0                         ## porta di lato: il perno del suo telaio (BarrowRoom.ASIDE), da dire prima di metterla nella scena
var gleam := 0.5                       ## luce che passa sotto (0 = di là è buio)
var is_open: bool:
	get: return state == State.OPEN
var is_shut: bool:                     ## ancora chiusa del tutto: di là non c'è niente
	get: return state < State.OPENING

var _leaves: Array[Node3D] = []
var _marks: Array[MeshInstance3D] = []
var _bar: MeshInstance3D
var _crack: MeshInstance3D             ## il filo di luce sotto
var _shape := CollisionShape3D.new()
var _use := Interactable.new()
var _player: Node3D
var _murmur_in := 0.7


func _init() -> void:
	set_meta(&"surface", &"wood")
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 3.0, 0.5)
	_shape.shape = box
	_shape.position = Vector3(0.0, 1.5, LEAF_Z - 0.1)
	add_child(_shape)
	_use.icon = ICON
	_use.verb = "Apri"
	_use.push = true
	_use.active = false
	add_child(_use)
	_use.used.connect(func(_who: Node3D) -> void: open())


func _ready() -> void:
	for side in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.position = Vector3(side, 0.0, LEAF_Z)
		add_child(leaf)
		var panel := _part("door_left" if side < 0.0 else "door_right")
		panel.mesh = BarrowRoom.pinned(BarrowRoom.hung(panel.mesh), Vector2(0.001, pin))          # dal cardine: sparisce col telaio, tutto insieme
		leaf.add_child(panel)
		_leaves.append(leaf)
	if state == State.BARRED:
		_bar = _part("door_bar")
		_bar.position = Vector3(0.0, 0.98, LEAF_Z + 0.15)
		add_child(_bar)


## Che cosa ha inciso sopra e quanta luce passa sotto: dopo che di là è tutto al suo posto.
func tell(what: StringName, light: float) -> void:
	sign_name = what
	gleam = light
	if not is_shut:
		return
	for i in 2:
		var mark := BarrowKit.carving(SIGNS[what][0], Vector2.ONE)
		mark.mesh = _half(i)
		mark.position.z = LEAF.z * 0.5 + 0.03
		mark.set_instance_shader_parameter(&"light", 0.95)
		mark.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 0.85 if state == State.READY else 0.26))
		_leaves[i].add_child(mark)
		_marks.append(mark)
	if on_floor:
		var slab := BarrowKit.carving(SIGNS[what][0], Vector2(1.15, 1.15))
		slab.position = Vector3(0.0, 0.035, 0.95)
		slab.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		slab.set_instance_shader_parameter(&"light", 0.9)
		slab.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 0.4))
		add_child(slab)
		_marks.append(slab)
	if gleam > 0.0:
		_crack = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.3, 0.95)
		_crack.mesh = quad
		_crack.material_override = _crack_material()
		_crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_crack.position = Vector3(0.0, 0.05, LEAF_Z + 0.2)
		_crack.rotation_degrees.x = -90.0
		_crack.set_instance_shader_parameter(&"intensity", gleam)
		add_child(_crack)


## Quello che di questa porta fa luce da sé: una stanza ancora al buio lo tiene nascosto (BarrowRoom.light_up_from).
func gleaming() -> Node3D:
	return _crack if is_instance_valid(_crack) else null       # aperta la porta, il filo non c'è più


## Qualcuno si è fermato lì dietro (BarrowOmen): il filo di luce sotto si spegne, e torna quando se ne va.
func loom(seconds: float) -> void:
	if not gleaming():
		return
	var shade := _crack.create_tween()
	shade.tween_method(_shine, 1.0, 0.1, 0.3)
	shade.tween_method(_shine, 0.1, 1.0, 0.6).set_delay(seconds)


func _shine(part: float) -> void:
	_crack.set_instance_shader_parameter(&"intensity", gleam * part)


## La sbarra si ritira nello stipite: da adesso si può aprire.
func unbar(quiet := false) -> void:
	if state != State.BARRED:
		return
	state = State.READY
	_use.active = true
	if quiet or not is_inside_tree():
		if _bar:
			_bar.queue_free()
		for mark in _marks:
			mark.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 0.85))
		return
	BarrowKit.works(self, LEVER, global_position + Vector3.UP, 0.0, 0.8)
	BarrowKit.works(self, BarrowKit.SLIDE, global_position + Vector3.UP, -6.0, 1.3)
	var slide := create_tween()
	slide.tween_property(_bar, ^"position:y", _bar.position.y + 0.12, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_property(_bar, ^"position:x", -2.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slide.tween_callback(_bar.queue_free)
	for mark in _marks:
		BarrowKit.glow(mark, 0.85, 1.1)


## `quiet` = già aperta, senza suoni né attese (stanza rivisitata, prove).
func open(quiet := false) -> void:
	if not is_shut:
		return
	if quiet:
		unbar(true)
	elif state == State.BARRED:
		return
	state = State.OPENING
	_use.active = false
	set_physics_process(false)
	if _crack:
		_crack.queue_free()
	opening.emit()
	if quiet:
		for i in 2:
			_leaves[i].rotation.y = _open_angle(i)
		_finish()
		return
	BarrowKit.works(self, CREAK, global_position + Vector3.UP, 1.0, 0.72)
	BarrowKit.works(self, GROAN, global_position + Vector3.UP, 1.0, 0.8)
	BarrowKit.works(self, BarrowKit.SLAB, global_position, -5.0, 0.7)
	BarrowKit.dust(to_global(Vector3(0.0, 2.2, 0.0)), Vector3(1.0, 0.05, 0.15), 12)
	_breath()
	var swing := create_tween().set_parallel()
	for i in 2:
		swing.tween_property(_leaves[i], ^"rotation:y", _open_angle(i), TIME - 0.08 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	swing.tween_callback(_shape.set_disabled.bind(true)).set_delay(TIME * WIDE)
	for mark in _marks:
		BarrowKit.glow(mark, 0.0, TIME * 0.8)
	swing.chain().tween_callback(_finish)


func _finish() -> void:
	for mark in _marks:
		mark.queue_free()                  # di taglio non si leggono più
	_marks.clear()
	_shape.set_deferred(&"disabled", true)
	state = State.OPEN
	opened.emit()


func _open_angle(i: int) -> float:
	return deg_to_rad(SWING if i == 0 else -SWING)


## Da vicino, finché è chiusa: ogni tanto quello che c'è dietro si fa sentire, smorzato dal legno.
func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player")
		return
	var far := BarrowTrap.flat(_player.global_position, global_position)
	if far > HEARD:
		return
	if state == State.READY and far < 2.4 and not _told.has(sign_name):
		_told[sign_name] = true
		GameEvents.notice.emit(SIGNS[sign_name][0], SIGNS[sign_name][1], SIGNS[sign_name][2])
	_murmur_in -= delta
	if _murmur_in <= 0.0:
		_murmur_in = randf_range(8.0, 15.0)
		var behind := BarrowKit.sound(self, SIGNS[sign_name][3], to_global(Vector3(0.0, 1.0, -2.0)), -13.0, SIGNS[sign_name][4] * randf_range(0.95, 1.05))
		behind.attenuation_filter_cutoff_hz = 700.0
		behind.attenuation_filter_db = -30.0


## Aria ferma da secoli che esce rasoterra.
func _breath() -> void:
	Flurry.puff(to_global(Vector3(0.0, 0.25, LEAF_Z)), 16, {color = Color(0.5, 0.58, 0.66, 0.27), spread = (global_basis * Vector3(0.8, 0.12, 0.15)).abs(),
			ahead = global_basis.z * 1.25, speed = 0.4, lift = 0.0, size = 0.8, life = 1.8, fall = 0.04, drag = 0.5, bits = 0.0})


# --- pezzi -------------------------------------------------------------------------------------------------------------------------

static func _crack_material() -> ShaderMaterial:
	if _crack_mat == null:
		_crack_mat = ShaderMaterial.new()
		_crack_mat.shader = GLOW
	_crack_mat.set_shader_parameter(&"center_color", BarrowKit.fire)
	_crack_mat.set_shader_parameter(&"edge_color", BarrowKit.fire * Color(0.5, 0.42, 0.42))
	return _crack_mat


## Mezzo segno sul bordo libero del battente (0 = sinistro). Da pivot a pivot il segno torna intero.
static func _half(i: int) -> ArrayMesh:
	while _halves.size() < 2:
		var k := _halves.size()
		var x0 := LEAF.x - SIGN * 0.5 if k == 0 else -LEAF.x
		var x1 := x0 + SIGN * 0.5
		var u0 := 0.5 * k
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_normal(Vector3.BACK)
		for v: Array in [[x0, 1, u0], [x1, 1, u0 + 0.5], [x1, 0, u0 + 0.5], [x0, 1, u0], [x1, 0, u0 + 0.5], [x0, 0, u0]]:
			tool.set_uv(Vector2(v[2], 1.0 - v[1]))
			tool.add_vertex(Vector3(v[0], SIGN_Y + SIGN * (v[1] - 0.5), 0.0))
		_halves.append(tool.commit())
	return _halves[i]


## Pezzo del kit; finché il kit non ce l'ha, assi e fasce montate qui (colori dei vertici come nel kit: barrow_stone.gdshader).
static func _part(piece: String) -> MeshInstance3D:
	if BarrowKit.has_piece(piece):
		var own := BarrowKit.piece(piece)
		own.layers = 2
		return own
	if not _planks.has(piece):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		if piece == "door_bar":
			_box(tool, Vector3.ZERO, Vector3(1.9, 0.2, 0.13), Color(0.95, 0.6, 0.62))
			for x in [-0.7, 0.0, 0.7]:
				_box(tool, Vector3(x, 0.0, 0.0), Vector3(0.09, 0.24, 0.16), Color(0.32, 0.1, 0.1))
		else:
			var out := 1.0 if piece == "door_left" else -1.0
			for k in 4:
				_box(tool, Vector3(out * (0.125 + 0.25 * k), LEAF.y * 0.5, 0.0), Vector3(0.242, LEAF.y, LEAF.z - 0.02 * (k % 2)), Color(0.8 + 0.1 * (k % 3), 0.2 + 0.17 * k, 0.66))
			for y in [0.3, 2.0]:
				_box(tool, Vector3(out * 0.5, y, 0.0), Vector3(0.98, 0.15, LEAF.z + 0.035), Color(0.32, 0.1, 0.1))
		_planks[piece] = tool.commit()
	var node := MeshInstance3D.new()
	node.mesh = _planks[piece]
	node.material_override = BarrowKit.STONE
	node.layers = 2
	return node


static func _box(tool: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	tool.set_color(color)
	for axis in 3:
		for way in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = way
			var a := Vector3.ZERO
			a[(axis + 1) % 3] = 1.0
			var b := n.cross(a)
			tool.set_normal(n)
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				tool.add_vertex(center + (n + a * c.x + b * c.y) * size * 0.5)
