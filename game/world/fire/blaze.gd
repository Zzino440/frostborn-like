class_name Blaze
extends BarrowAir
## Fuoco che corre su un pezzo di terra, divampa e si spegne (docs/world.md → «Il fuoco»): i colpi di fuoco dei re e delle cripte
## (burst_fx_fire.tscn, EnemyMoves), la Vampa. Le fiamme sono quelle di Fire, tutte in una draw call; finito, si toglie da sé.

const STEP := 1.15                     ## metri fra una fiamma e l'altra
const FLAME := Vector2(1.25, 1.3)
const LOW := 0.62                      ## quanto è alto quello che resta a terra: chi ci passa in mezzo si deve vedere
const CATCH := 0.09                    ## secondi perché una fiamma prenda
const HOLD := 0.16                     ## quanto arde quello che non resta
const FADE := 0.36

var _starts: Array[float] = []         ## quando prende ogni fiamma
var _glows: Array[int] = []
var _stays := false
var _time := 0.0
var _out := INF                        ## quando comincia a spegnersi


func _init() -> void:
	super()
	material_override = Fire.open_air()
	set_process(false)


## Prende da qui verso `dir` per `reach` metri, largo `arc` gradi (360 = tutto attorno), e arriva in fondo in `seconds`.
## Con `until` resta acceso, più basso, finché quel nodo sta nella scena.
func spread(dir: Vector3, reach: float, arc: float, seconds := 0.2, until: Node = null) -> void:
	_stays = until != null
	if _stays:
		until.tree_exiting.connect(func() -> void: _out = _time)
	else:
		_out = seconds + HOLD
	var map := get_tree().get_first_node_in_group(&"game_map")
	var terrain: Terrain3D = map.terrain if map else null
	var tint := Color(1.0, 0.57, 0.16) if terrain else TRAP
	var tall := FLAME * Vector2(1.0, LOW if _stays else 1.0)
	var wide := deg_to_rad(arc)
	var rows := maxi(roundi(reach / STEP), 1)
	var spots: Array[Vector3] = []
	for row in rows:
		var far := reach * (row + 0.5) / rows
		var here := maxi(roundi(wide * far / STEP), 1)
		var turn := randf() * TAU if arc >= 360.0 else 0.0
		for i in here:
			spots.append(dir.rotated(Vector3.UP, turn + wide * ((i + 0.5 + randf_range(-0.3, 0.3)) / here - 0.5)) * (far + randf_range(-0.3, 0.2)))
		if terrain == null and row % 2 == 0:                       # sul terreno, che non è piano, la chiazza si taglierebbe
			_glows.append(put(Kind.GLOW, dir * (far if arc < 180.0 else 0.0) + Vector3.UP * 0.07, Vector2.ONE * (far * minf(wide, PI) + 2.0), Color(1.0, 0.27, 0.05), 0.0))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)       # le più vicine alla camera per ultime
	for spot in spots:
		_starts.append(seconds * (1.0 - sqrt(maxf(1.0 - spot.length() / reach, 0.0))))
		if terrain:
			spot.y = Ground.height(terrain.data, global_position + spot) - global_position.y
		put(Kind.PYRE, spot, tall * randf_range(0.75, 1.25), tint, 0.0, 0.07)
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	var first := _glows.size()
	for i in _starts.size():
		var age := _time - _starts[i]
		var out := _out if _stays else _starts[i] + HOLD
		set_level(first + i, smoothstep(0.0, CATCH, age) * (1.0 + 0.3 * exp(-maxf(age, 0.0) * 6.0)) * (1.0 - smoothstep(out, out + FADE, _time)))
	for i in _glows:
		set_level(i, 0.3 * smoothstep(0.0, 0.15, _time) * (1.0 - smoothstep(_out, _out + FADE, _time)))
	if _time > _out + FADE:
		queue_free()
