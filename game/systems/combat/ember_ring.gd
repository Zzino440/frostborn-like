class_name EmberRing
extends BarrowAir
## Il Cerchio di braci (mossa del bastone, docs/combat.md → «Il Veggente»): il fuoco corre attorno a chi l'ha piantato, si chiude e resta
## acceso per un po'. Chi ci passa arde e va piano. Dentro si vede bene: le fiamme stanno solo sull'orlo, e basse.

const RADIUS := 3.0
const STEP := 0.72                     ## metri fra una fiamma e l'altra
const FLAME := Vector2(0.95, 0.85)
const CLOSES := 0.28                   ## secondi perché il giro si chiuda, da davanti ai due lati
const FADE := 0.5
const TICK := 0.4
const DEEP := 0.35                     ## metri oltre l'orlo in cui già si brucia
const LIGHT := 1.6

var _seconds := 4.5
var _touch := Callable()
var _starts: Array[float] = []
var _time := 0.0
var _wait := 0.0
var _light := OmniLight3D.new()


## `touch.call(foe: Health)` ogni TICK per chi sta dentro. `ahead` = da dove parte il fuoco.
static func light(player: Node3D, ahead: Vector3, seconds: float, touch: Callable) -> EmberRing:
	var me := EmberRing.new()
	me._seconds = seconds
	me._touch = touch
	me.material_override = Fire.open_air()
	player.get_parent().add_child(me)
	me.global_position = player.global_position
	me._ignite(ahead)
	return me


func _ignite(ahead: Vector3) -> void:
	var map := get_tree().get_first_node_in_group(&"game_map")
	var terrain: Terrain3D = map.terrain if map else null
	var many := roundi(TAU * RADIUS / STEP)
	var spots := []
	for i in many:
		var turn := TAU * i / many
		var spot := ahead.rotated(Vector3.UP, turn + randf_range(-0.05, 0.05)) * (RADIUS + randf_range(-0.12, 0.12))
		if terrain:
			spot.y = Ground.height(terrain.data, global_position + spot) - global_position.y
		spots.append([spot, CLOSES * absf(wrapf(turn, -PI, PI)) / PI])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0].z < b[0].z)   # le più vicine alla camera per ultime
	for spot: Array in spots:
		_starts.append(spot[1])
		put(Kind.PYRE, spot[0], FLAME * randf_range(0.8, 1.2), Color(1.0, 0.57, 0.16), 0.0, 0.07)
	_light.light_color = Color(1.0, 0.5, 0.2)
	_light.omni_range = RADIUS * 2.2
	_light.shadow_enabled = false
	_light.light_energy = 0.0
	_light.position.y = 0.9
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	var going := 1.0 - smoothstep(_seconds, _seconds + FADE, _time)
	for i in _starts.size():
		var age := _time - _starts[i]
		set_level(i, smoothstep(0.0, 0.1, age) * (1.0 + 0.5 * exp(-maxf(age, 0.0) * 5.0)) * going)
	_light.light_energy = LIGHT * smoothstep(0.0, CLOSES, _time) * going * (1.0 + 0.8 * exp(-_time * 4.0))
	if _time > _seconds + FADE:
		queue_free()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _time > _seconds:
		return
	_wait = TICK
	for body: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP):
		var foe := Health.of(body)
		if foe and foe.is_alive() and not Targeting.is_stranger(foe) and Melee.gap(body, global_position) <= RADIUS + DEEP:
			_touch.call(foe)
