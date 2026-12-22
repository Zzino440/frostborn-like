class_name BarrowAxe
extends BarrowTrap
## Ascia a pendolo: attraversa il corridoio avanti e indietro sopra una fascia scolpita nel pavimento. Si passa quando è in alto.

const PIVOT := 2.95
const ARM := 1.98                      ## metri dal perno al centro della lama
const SWING := 62.0                    ## gradi per lato
const PERIOD := 2.6
const LEAD := 0.25                     ## secondi d'anticipo del fischio: culmina quando la lama è in basso
const REST := 0.9                      ## secondi prima che possa colpire di nuovo lo stesso passaggio

var phase := 0.0

var _arm := Node3D.new()
var _time := 0.0
var _wait := 0.0
var _side := 0.0
var _coming := 0.0


func _ready() -> void:
	add_child(_arm)
	_arm.position.y = PIVOT
	for part: String in ["axe_shaft", "axe_blade"]:
		var mesh := BarrowKit.piece(part, BarrowKit.IRON)
		mesh.layers = 2
		_arm.add_child(mesh)
	var groove := BarrowKit.carving(BarrowKit.BAND, Vector2(5.2, 0.9))
	add_child(groove)
	groove.position.y = 0.035
	groove.rotation_degrees.x = -90.0


func _physics_process(delta: float) -> void:
	_time += delta
	_wait -= delta
	var angle := deg_to_rad(SWING) * sin(_time * TAU / PERIOD + phase)
	_arm.rotation.z = angle
	var next := signf(sin((_time + LEAD) * TAU / PERIOD + phase))
	if next != _coming:
		_coming = next
		var quiet := hush(global_position)
		if quiet > -INF:
			BarrowKit.sound(self, BarrowKit.WHOOSH, global_position + Vector3.UP, quiet - 4.0)
	if signf(angle) != _side:          # passa dal basso: chi dei nemici sta sulla fascia
		_side = signf(angle)
		strike_foes(func(body: Node3D) -> bool: return absf(body.global_position.z - global_position.z) < 0.45 \
				and absf(body.global_position.x - global_position.x) < ARM, global_position + Vector3.UP)
	if _wait > 0.0 or absf(angle) > deg_to_rad(48.0):
		return
	var blade := _arm.to_global(Vector3(0.0, -ARM, 0.0))
	if player and absf(player.global_position.z - blade.z) < 0.45 and absf(player.global_position.x - blade.x) < 0.8:
		_wait = REST
		hurt(player, blade)
