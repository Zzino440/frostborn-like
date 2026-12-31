class_name BarrowSpill
extends BarrowMelt
## Il metallo che scavalca l'orlo della gola e si stende in uno spicchio della sala di Ketill (docs/dungeon.md → «La sala combatte anche
## lei»): una lingua già pronta e nascosta, col centro della sala nell'origine e l'asse verso +Z. `pour` la fa correre fin quasi in mezzo,
## `ebb` la richiama. Quanto prende lo dice l'avviso a terra (Telegraph), non lei: resta sempre un po' più stretta.

const TIP := 1.2                       ## metri dal centro in cui finisce
const FAST := 9.0                      ## m/s a cui corre…
const BACK := 1.5                      ## …e secondi in cui si ritira
const ROWS := 13
const ACROSS := 5                      ## punti per parte, dal mezzo alla sponda
const LIP: Array[Vector2] = [Vector2(0.16, 0.02), Vector2(-0.02, 0.23), Vector2(-0.38, 0.2), Vector2(-0.62, 0.12)]      ## sull'orlo di pietra: metri dalla riva, altezza
const HIDDEN := -0.8                   ## `flood` a cui non se ne vede niente (barrow_melt.gdshader)

var _end := 0.0
var _run: Tween


static func of(shore: float, arc_deg: float, seed_value: int) -> BarrowSpill:
	var me := BarrowSpill.new()
	me.name = "Spill"
	me.visible = false
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var before: Array[int] = []
	var rows: Array[Vector2] = LIP.duplicate()
	for i in ROWS:
		var far := (i + 1.0) / ROWS
		rows.append(Vector2(lerpf(LIP[-1].x, TIP - shore, far), lerpf(LIP[-1].y, 0.05, minf(far * 2.0, 1.0))))
	for i in rows.size():
		var last := i == rows.size() - 1
		var out := shore + rows[i].x
		var row: Array[int] = []
		for k in range(-ACROSS, ACROSS + 1):
			var edge := absf(k) / ACROSS
			var angle := deg_to_rad(arc_deg * 0.5) * k / ACROSS
			var shoal := last or edge == 1.0           # la sponda va sotto il pavimento: dove finisce lo decidono le lastre
			var high := -0.07 if shoal else rows[i].y + dice.randf_range(-0.025, 0.025)
			var along := -rows[i].x + dice.randf_range(-0.3, 0.3)
			me._end = maxf(me._end, along)
			row.append(me.dot(Vector3(sin(angle) * out, high, cos(angle) * out), 1.0 if shoal else maxf(edge * edge * 0.7, dice.randf_range(0.0, 0.3)), along,
					Vector2(-sin(angle), -cos(angle)) * 0.5, dice.randf_range(0.85, 1.0)))
		for k in ACROSS * 2 if i else 0:
			me.face(before[k], row[k], row[k + 1], before[k + 1])      # orario visto da sopra
		before = row
	me.finish()
	return me


## Un punto della lingua: finché il metallo non ci arriva sta sotto il pavimento (A = 0,75).
func dot(where: Vector3, edge: float, along: float, flow: Vector2, heat: float, _falls := 0.0, _wakes := false, _pin := Vector2.INF) -> int:
	_tool.set_normal(Vector3.UP)
	_tool.set_color(Color(heat, 0.0, 0.0, 0.75))
	_tool.set_uv(Vector2(edge, along))
	_tool.set_uv2(flow)
	_tool.add_vertex(where)
	_count += 1
	return _count - 1


func pour() -> void:
	visible = true
	_flow(HIDDEN, _end + 0.8, 1.0, 1.0, (_end + 0.8 - HIDDEN) / FAST)


## Torna nella gola raffreddandosi.
func ebb() -> void:
	if visible:
		_flow(_end + 0.8, HIDDEN, 1.0, 0.5, BACK).tween_callback(hide)


func _flow(from: float, to: float, hot: float, cool: float, seconds: float) -> Tween:
	if _run:
		_run.kill()
	_run = create_tween()
	_run.tween_method(func(k: float) -> void:
			set_instance_shader_parameter(&"flood", lerpf(from, to, k))
			set_instance_shader_parameter(&"heat", lerpf(hot, cool, k)), 0.0, 1.0, seconds)
	return _run
