class_name BarrowMelt
extends MeshInstance3D
## Metallo fuso di una stanza dei tumuli (docs/dungeon.md → «Il metallo fuso»): nastri e pozze in una mesh sola, opaca. Le vene del
## pavimento (`run_veins`) sono poche, lunghe e mai uguali: nascono al piede di un muro e corrono verso il fondo, dove sta il re; più ci
## si avvicina a lui, più sono. Dal Fabbro sono crepe col metallo; ghiaccio, acqua nera e radici degli altri le disegna la stanza.

const SHADER := preload("res://game/world/barrow/barrow_melt.gdshader")
const SKIN := preload("res://assets/environment/barrow/barrow_melt_v02.png")
const LOW := 0.02                      ## metri dal pavimento: appena sopra le lastre
const APART := 4.5                     ## metri fra l'inizio di una crepa e quello di un'altra

static var material: ShaderMaterial

var _tool := SurfaceTool.new()
var _count := 0


static func dress() -> ShaderMaterial:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"melt_tex", SKIN)
	return material


func _init() -> void:
	name = "Melt"
	material_override = dress()
	layers = 2
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## Un punto: `edge` 0 in mezzo e 1 alla sponda, `along` metri dalla sorgente, `flow` corrente (m/s), `heat` 0–1, `falls` 1 = cola a
## piombo; `pin` = il perno (XZ) del pezzo appeso su cui sta, che si toglie quando copre il PG.
func dot(where: Vector3, edge: float, along: float, flow: Vector2, heat: float, falls := 0.0, wakes := false, pin := Vector2.INF) -> int:
	_tool.set_normal(Vector3.UP)
	_tool.set_color(Color(heat, falls, 1.0 if wakes else 0.0, 1.0 if pin == Vector2.INF else 0.0))
	_tool.set_uv(Vector2(edge, along))
	_tool.set_uv2(flow if pin == Vector2.INF else pin)
	_tool.add_vertex(where)
	_count += 1
	return _count - 1


func tri(a: int, b: int, c: int) -> void:
	for i: int in [a, b, c]:
		_tool.add_index(i)


func face(a: int, b: int, c: int, d: int) -> void:
	tri(a, b, c)
	tri(a, c, d)


## Metallo in una forma convessa (un occhio, la siviera): `rim` in senso orario visto da davanti.
func plate(rim: PackedVector3Array, along: float, heat: float, falls := 0.0, pin := Vector2.INF) -> void:
	var middle := Vector3.ZERO
	for p in rim:
		middle += p / rim.size()
	var heart := dot(middle, 0.0, along, Vector2.ZERO, heat, falls, false, pin)
	for p in rim:
		dot(p, 0.42, along, Vector2.ZERO, heat, falls, false, pin)
	for i in rim.size():
		tri(heart, heart + 1 + i, heart + 1 + (i + 1) % rim.size())


## Nastro steso lungo `path`: `half` = metà larghezza in ogni punto, `heat` quanto è caldo, `speed` corrente lungo il nastro.
func ribbon(path: PackedVector3Array, half: PackedFloat32Array, heat: PackedFloat32Array, speed := 0.0, from := 0.0, wakes := false) -> void:
	var along := from
	var before: Array[int] = []
	for i in path.size():
		var way := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)])
		way.y = 0.0
		way = way.normalized()
		var side := way.cross(Vector3.UP)
		along += path[i].distance_to(path[i - 1]) if i else 0.0
		var row: Array[int] = []
		for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			row.append(dot(path[i] + side * half[i] * k, absf(k), along, Vector2(way.x, way.z) * speed, heat[i], 0.0, wakes))
		for k in 4 if i else 0:
			face(before[k], row[k], row[k + 1], before[k + 1])      # orario visto da sopra
		before = row


## Chiude la mesh; se non c'era niente da versare si toglie.
func finish() -> void:
	if _count == 0:
		queue_free()
	else:
		mesh = _tool.commit()


# --- vene a terra ------------------------------------------------------------------------------------------------------------------------

func run_veins(room: BarrowRoom, seed_value: int) -> void:
	if BarrowKit.look.vein == BarrowData.Vein.STEPS:        # le orme seguono la strada: le mette BarrowDecor
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "crepe"])
	var want := room.grown(BarrowKit.look.veins)
	var feet: Array = []                   # [punto al piede di un muro, verso cui si apre]
	for cell in room.cells:
		if not _bare(room, cell):
			continue
		for side: Vector2i in [BarrowRoom.NORTH, BarrowRoom.EAST, BarrowRoom.WEST]:
			if room.is_solid(cell + side):
				var wall := room.wall_at(cell, side)
				feet.append([wall * Vector3(0.0, 0.0, 0.04), atan2(-wall.basis.z.x, -wall.basis.z.z)])
	var begun: Array[Vector3] = []
	for i in int(want) + int(rng.randf() < fmod(want, 1.0)):
		for attempt in 12:
			if feet.is_empty():
				return
			var foot: Array = feet[rng.randi_range(0, feet.size() - 1)]
			if begun.all(func(other: Vector3) -> bool: return other.distance_to(foot[0]) > APART) \
					and _crack(room, foot[0], foot[1] + rng.randf_range(-0.5, 0.5), rng.randf_range(4.5, 8.0), rng.randf_range(0.12, 0.18), rng):
				begun.append(foot[0])
				break


## Una vena da `from` verso `way` (radianti, 0 = nord): si assottiglia e si biforca; spezzata dove la pietra si è rotta, morbida se cresce o cola.
## Falso se non aveva posto.
func _crack(room: BarrowRoom, from: Vector3, way: float, long: float, wide: float, rng: RandomNumberGenerator, branch := false) -> bool:
	var path := PackedVector3Array([from])
	var gone := 0.0
	var forks: Array = []
	var kind := BarrowKit.look.vein
	var bend := 0.7 if kind in [BarrowData.Vein.MELT, BarrowData.Vein.ICE] else 0.3
	while gone < long:
		var step := rng.randf_range(0.16, 0.42)
		var next := Vector3.INF
		for attempt in 5:                  # contro un muro o una colonna si gira
			var turn := way + rng.randf_range(-bend, bend) * (1.0 + attempt * 0.35)
			var there := path[-1] + Vector3(-sin(turn), 0.0, -cos(turn)) * step
			if _bare(room, room.cell_at(there)):
				next = there
				break
		if next == Vector3.INF:
			break
		path.append(next)
		gone += step
		way += rng.randf_range(-0.14, 0.14) - 0.05 * sin(way)      # e piano piano piega verso nord
		if not branch and gone > 0.8 and rng.randf() < 0.17:
			forks.append([next, way + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.6, 1.2), (long - gone) * rng.randf_range(0.25, 0.55), gone / long])
	if path.size() < (3 if branch else 8):
		return false
	var half := PackedFloat32Array()
	var heat := PackedFloat32Array()
	for i in path.size():
		var t := float(i) / (path.size() - 1)
		half.append(maxf(wide * pow(1.0 - t, 0.55) * rng.randf_range(0.75, 1.3), 0.02) * (0.4 if i == 0 and not branch else 1.0))
		heat.append((0.3 + 0.7 * pow(1.0 - t, 0.7)) * (0.8 if branch else 1.0))
		path[i].y = LOW + (0.003 if branch else 0.0)
		if kind == BarrowData.Vein.MELT and not branch and i % 3 == 1:      # quello che ne esce sul pavimento
			room.shafts.append(Vector4(path[i].x, path[i].z, 0.75, -0.6 * (1.0 - 0.7 * t)))
	match kind:
		BarrowData.Vein.MELT:
			ribbon(path, half, heat, 0.0, 0.0, true)
		BarrowData.Vein.ROOT:
			room.add_root(path, half)
		BarrowData.Vein.ICE:
			room.add_ice(path, half)
	for fork: Array in forks:
		_crack(room, fork[0], fork[1], fork[2], wide * (1.0 - fork[3] * 0.6) * 0.62, rng, true)
	return true


## Casella di pavimento nudo: niente muri, cose in piedi, trappole o parti ancora chiuse.
static func _bare(room: BarrowRoom, cell: Vector2i) -> bool:
	return room.cells.get(cell, "#") in ".ogaw" and not cell in room.drains
