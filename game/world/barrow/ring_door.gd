class_name RingDoor
extends StaticBody3D
## Porta della sala del re: tre anelli di pietra col lupo, il corvo e il serpente. Si gira un anello toccandolo; quando in alto
## ci sono i segni visti sulle tre lastre della discesa, la porta sprofonda. Mai un vicolo cieco: dopo `HINTS` mosse a vuoto i
## segni giusti si accendono sulla cornice. docs/dungeon.md → «Porta ad anelli».

signal opening                         ## comincia a sprofondare: dietro si vede
signal opened

const R := 1.32
const HINT_AFTER := 9                  ## giri senza riuscirci (tre tentativi per tre anelli)
const RINGS: Array[String] = ["ring_outer", "ring_middle", "ring_inner"]
const MID: Array[float] = [1.13, 0.745, 0.375]      ## raggio a cui stanno i segni
const EDGE: Array[float] = [1.31, 0.93, 0.55]       ## bordo esterno di ogni anello, per il tocco
const FRONT: Array[float] = [0.175, 0.225, 0.275]
const SIGN_SIZE: Array[float] = [0.4, 0.38, 0.33]
const TURN_TIME := 0.75
const DOOR_ICON := preload("res://assets/third_party/game_icons/dungeon_gate.svg")
const VIEW := preload("res://game/ui/barrow/ring_door_view.tscn")

var answer: Array[int] = [0, 1, 2]     ## segno in alto per anello, da fuori a dentro
var shown: Array[int] = [0, 0, 0]
var known: Array[bool] = [false, false, false]      ## lastre lette lungo la strada
var turns := 0
var is_open := false

var _disc := Node3D.new()
var _rings: Array[Node3D] = []
var _signs: Array = []                 ## per anello: tre incisioni
var _hints: Array[MeshInstance3D] = []
var _busy: Array[bool] = [false, false, false]
var _shape := CollisionShape3D.new()
var _use := Interactable.new()


func setup(rng: RandomNumberGenerator) -> void:
	for i in 3:
		answer[i] = rng.randi_range(0, 2)
	if answer[0] == answer[1] and answer[1] == answer[2]:
		answer[2] = (answer[2] + 1) % 3
	for i in 3:
		shown[i] = (answer[i] + rng.randi_range(1, 2)) % 3   # nessun anello parte già a posto


func _ready() -> void:
	set_meta(&"surface", &"stone")
	var frame := BarrowKit.piece("ringdoor_frame")
	frame.mesh = BarrowRoom.pinned(frame.mesh, BarrowRoom.SINK)
	frame.layers = 2
	add_child(frame)
	add_child(_disc)
	for part: String in ["ringdoor_back", "ring_hub"]:
		var mesh := BarrowKit.piece(part)
		mesh.layers = 2
		_disc.add_child(mesh)
		if part == "ring_hub":
			mesh.position = Vector3(0.0, R, 0.0)
	for i in 3:
		var ring := Node3D.new()
		ring.position = Vector3(0.0, R, 0.0)
		_disc.add_child(ring)
		var mesh := BarrowKit.piece(RINGS[i])
		mesh.layers = 2
		mesh.rotation.z = PI / 6.0         # i solchi cadono fra un segno e l'altro
		ring.add_child(mesh)
		var signs: Array[MeshInstance3D] = []
		for k in 3:
			var angle := TAU * k / 3.0
			var carving := BarrowKit.carving(BarrowKit.SIGNS[k], Vector2.ONE * SIGN_SIZE[i])
			carving.position = Vector3(sin(angle) * MID[i], cos(angle) * MID[i], FRONT[i])
			carving.rotation.z = -angle
			carving.set_instance_shader_parameter(&"light", 0.8)
			carving.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 0.22))
			ring.add_child(carving)
			signs.append(carving)
		ring.rotation.z = TAU * shown[i] / 3.0
		_rings.append(ring)
		_signs.append(signs)
		var hint := BarrowKit.carving(BarrowKit.SIGNS[answer[i]], Vector2(0.42, 0.42))
		hint.position = Vector3((i - 1) * 0.62, 2.0 * R + 0.68, 0.36)
		hint.visible = false
		add_child(hint)
		_hints.append(hint)
	var box := BoxShape3D.new()
	box.size = Vector3(2.7, 3.0, 0.7)
	_shape.shape = box
	_shape.position = Vector3(0.0, 1.5, 0.0)
	add_child(_shape)
	_use.icon = DOOR_ICON
	add_child(_use)
	_use.used.connect(_look)


## Da vicino: camera davanti alla porta, un tocco per anello.
func _look(player: Node3D) -> void:
	if is_open:
		return
	var view := VIEW.instantiate()
	add_child(view)
	view.open(self, player)


## Anello sotto un punto della porta (metri dal centro); -1 = nessuno.
static func ring_at(point: Vector2) -> int:
	var r := point.length()
	if r > EDGE[0] + 0.12:
		return -1
	return 2 if r <= EDGE[2] else 1 if r <= EDGE[1] else 0


func turn(ring: int) -> void:
	if is_open or _busy[ring]:
		return
	_busy[ring] = true
	turns += 1
	shown[ring] = (shown[ring] + 1) % 3
	BarrowKit.sound(self, BarrowKit.RING, global_position + Vector3.UP * R, 0.0, 1.12 + 0.08 * ring)
	var tween := create_tween()
	tween.tween_property(_rings[ring], ^"rotation:z", _rings[ring].rotation.z + TAU / 3.0, TURN_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	_busy[ring] = false
	if shown == answer and not _busy.has(true):
		_solve()
	elif turns >= HINT_AFTER and not _hints[0].visible:
		show_answer()


func show_answer() -> void:
	for hint in _hints:
		hint.visible = true
		BarrowKit.glow(hint, 0.8, 1.2)


func _solve() -> void:
	if is_open:
		return
	is_open = true
	_use.active = false
	for i in 3:
		BarrowKit.glow(_signs[i][shown[i]], 1.6, 0.5)
	await get_tree().create_timer(1.0, false).timeout
	opening.emit()
	BarrowKit.sound(self, BarrowKit.RING_DOOR, global_position + Vector3.UP, 2.0)
	BarrowKit.dust(self, global_position + Vector3(0.0, 0.1, 0.3), Vector3(1.3, 0.05, 0.25), 26)
	var tween := create_tween()
	tween.tween_property(_disc, ^"position:y", -2.0 * R - 0.1, 4.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_disc.visible = false
		_shape.set_deferred(&"disabled", true)
		opened.emit())
