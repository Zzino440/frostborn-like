class_name BarrowFire
extends BarrowTrap
## Fila di sfiati nel pavimento: si arrossano, poi buttano fiamme, poi tacciono. Il tempo per passare c'è sempre.

const QUIET := 1.9
const WARN := 0.9
const BURN := 1.2
const HALF := 0.85                     ## mezza larghezza dello sfiato (m)

var vents: Array[Vector3] = []         ## centri nel mondo
var offset := 0.0                      ## secondi di anticipo: due file non bruciano insieme

var _flames: Array[int] = []           ## fiamme e bagliori nell'aria della stanza (BarrowAir)
var _hot: Array[int] = []
var _light := -1                       ## indice del punto luce nella stanza
var _time := 0.0
var _burnt := false
var _roar := AudioStreamPlayer3D.new()


func _ready() -> void:
	_time = offset
	for vent in vents:
		var at := room.to_local(vent)
		for i in 4:
			_flames.append(room.air.put(BarrowAir.Kind.FLAME, at + Vector3(randf_range(-0.5, 0.5), 0.0, -0.45 + 0.3 * i), Vector2(0.95, 1.7), BarrowAir.TRAP, 0.0, 0.3))
		_hot.append(room.air.put(BarrowAir.Kind.GLOW, at + Vector3.UP * 0.05, Vector2(1.9, 1.9), BarrowAir.TRAP, 0.0))
	room.add_torch(room.to_local(vents[vents.size() / 2]) + Vector3.UP * 0.5, 0.0, Vector2(0.01, 0.01), BarrowAir.TRAP)
	_light = room.powers.size() - 1
	_roar.stream = BarrowKit.BLAZE
	_roar.bus = &"SFX"
	_roar.unit_size = 7.0
	add_child(_roar)
	_roar.global_position = vents[vents.size() / 2]


func _physics_process(delta: float) -> void:
	_time += delta
	var t := fmod(_time, QUIET + WARN + BURN)
	var heat := clampf((t - QUIET) / WARN, 0.0, 1.0)
	var burn := 0.0
	if t > QUIET + WARN:
		var left := QUIET + WARN + BURN - t
		burn = minf(minf((t - QUIET - WARN) / 0.12, left / 0.25), 1.0)
	for flame in _flames:
		room.air.set_level(flame, burn * 0.75 if burn > 0.01 else 0.0)
	for hot in _hot:
		room.air.set_level(hot, maxf(heat, burn * 0.7))
	room.powers[_light] = burn * 3.2 + heat * 0.5
	if burn > 0.4 and not _burnt:
		_burnt = true
		var nearest := -INF
		for vent in vents:
			nearest = maxf(nearest, hush(vent))
		if nearest > -INF:
			_roar.volume_db = nearest - 4.0
			_roar.play()
		strike(_inside, global_position)
	elif burn > 0.4 and player and _inside(player) and fmod(t, 0.6) < delta:
		hurt(player, global_position)   # chi ci resta dentro continua a bruciare
	elif burn == 0.0 and _burnt:
		_burnt = false


func _inside(body: Node3D) -> bool:
	for vent in vents:
		if absf(body.global_position.x - vent.x) < HALF + 0.2 and absf(body.global_position.z - vent.z) < HALF:
			return true
	return false
