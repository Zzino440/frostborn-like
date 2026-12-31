extends SceneTree
## Le forme di quello che il vento porta in giro (assets/environment/air/, game/world/ambience/airs/): aghi di pino a coppie, un
## rametto coi suoi aghi, foglia di quercia e di betulla, stecco, filo d'erba secco, fiocco di cenere. Un metro di lunghezza nel verso X, stese sul piano, pochi triangoli: la misura
## vera la dà l'emettitore.
## timeout 60 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/make_air_meshes.gd

const OUT := "res://assets/environment/air/%s.res"

var _made: SurfaceTool


func _initialize() -> void:
	_start()                                       # due aghi nella stessa guaina, appena curvi
	for side in [-1.0, 1.0]:
		_blade(func(t: float) -> Vector3: return Vector3(t, 0.05 * sin(t * PI * 0.6), side * (0.02 + 0.22 * t - 0.08 * t * t)), 0.1, 3)
	_save("air_needles_model_v01")
	_start()                                       # punta di ramo: aghi ai due lati, più corti in cima
	_blade(func(t: float) -> Vector3: return Vector3(t * 0.8, 0.06 * sin(t * PI), 0.03 * t), 0.06, 2)
	for i in 12:
		var from := Vector3(0.06 + 0.062 * i, 0.03, 0.0)
		var side := -1.0 if i % 2 else 1.0
		var out := Vector3(0.2, 0.05 * (i % 3 - 1), side * (0.34 - 0.014 * i))
		var wide := out.cross(Vector3.UP).normalized() * 0.022
		_triangle(from + wide, from + out, from - wide)
	_save("air_sprig_model_v01")
	_start()                                       # filo d'erba secco: nastro piegato
	_blade(func(t: float) -> Vector3: return Vector3(t, 0.32 * t * (1.0 - t), 0.18 * t * t), 0.085, 4)
	_save("air_grass_model_v01")
	_start()                                       # foglia di quercia: lobi ai due lati, a coppa lungo la nervatura
	var lobes: Array[Vector2] = [Vector2(0.12, 0.03), Vector2(0.24, 0.15), Vector2(0.34, 0.09), Vector2(0.47, 0.26), Vector2(0.57, 0.14), Vector2(0.72, 0.27), Vector2(0.8, 0.14), Vector2(0.93, 0.14)]
	for side in [-1.0, 1.0]:
		for i in lobes.size():
			var here := lobes[i]
			var next := lobes[i + 1] if i + 1 < lobes.size() else Vector2(1.0, 0.0)
			_triangle(_rib(here.x), _edge(here, side), _edge(next, side))
			_triangle(_rib(here.x), _edge(next, side), _rib(next.x))
	_triangle(Vector3(-0.12, 0.05, 0.012), _rib(0.12), Vector3(-0.12, 0.05, -0.012))   # picciolo
	_save("air_leaf_oak_model_v01")
	_start()                                       # foglia di betulla: un rombo dentellato
	var teeth: Array[Vector2] = [Vector2(0.14, 0.17), Vector2(0.3, 0.33), Vector2(0.44, 0.3), Vector2(0.62, 0.24), Vector2(0.82, 0.1)]
	_triangle(Vector3.ZERO, _edge(teeth[0], -1.0), _edge(teeth[0], 1.0))
	for side in [-1.0, 1.0]:
		for i in teeth.size():
			var next := teeth[i + 1] if i + 1 < teeth.size() else Vector2(1.0, 0.0)
			_triangle(_rib(teeth[i].x), _edge(teeth[i], side), _edge(next, side))
			_triangle(_rib(teeth[i].x), _edge(next, side), _rib(next.x))
	_triangle(Vector3(-0.3, 0.05, 0.015), Vector3.ZERO, Vector3(-0.3, 0.05, -0.015))   # picciolo
	_save("air_leaf_birch_model_v01")
	_start()                                       # stecco: storto, con due rametti corti
	_blade(func(t: float) -> Vector3: return Vector3(t, 0.05 * sin(t * 5.0), 0.09 * sin(t * 3.4)), 0.055, 3)
	for twig: Vector3 in [Vector3(0.3, 0.08, 0.16), Vector3(0.24, 0.04, -0.17)]:
		var from := Vector3(0.36 if twig.z > 0.0 else 0.62, 0.03, 0.07)
		_blade(func(t: float) -> Vector3: return from + twig * t, 0.03, 1)
	_save("air_twig_model_v01")
	_start()                                       # cenere: scaglia storta, accartocciata
	var rim: Array[Vector3] = [Vector3(-0.5, 0.12, -0.1), Vector3(-0.16, -0.05, -0.42), Vector3(0.3, 0.1, -0.33), Vector3(0.5, 0.2, 0.08), Vector3(0.12, -0.04, 0.36), Vector3(-0.3, 0.16, 0.3)]
	for i in rim.size():
		_triangle(Vector3.ZERO, rim[i], rim[(i + 1) % rim.size()])
	_save("air_ash_model_v01")
	quit()


func _start() -> void:
	_made = SurfaceTool.new()
	_made.begin(Mesh.PRIMITIVE_TRIANGLES)


func _rib(x: float) -> Vector3:
	return Vector3(x, 0.1 * sin(x * PI), 0.0)


func _edge(at: Vector2, side: float) -> Vector3:
	return Vector3(at.x, 0.1 * sin(at.x * PI) + at.y * 0.45, at.y * side)


func _triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	for p in [a, b, c]:
		_made.add_vertex(p)


## Lama a tre facce lungo `way` (0–1), larga `wide` alla base e a punta in fondo.
func _blade(way: Callable, wide: float, parts: int) -> void:
	var rings: Array[Array] = []
	for i in parts + 1:
		var t := float(i) / parts
		var at: Vector3 = way.call(t)
		var along: Vector3 = (way.call(minf(t + 0.01, 1.0)) - way.call(maxf(t - 0.01, 0.0))).normalized()
		var out := along.cross(Vector3.UP).normalized()
		var up := out.cross(along)
		var half := wide * 0.5 * (1.0 - t * t * 0.95)
		rings.append([at + out * half, at - out * half, at + up * half * 0.7])
	for i in parts:
		for k in 3:
			var n := (k + 1) % 3
			_triangle(rings[i][k], rings[i][n], rings[i + 1][n])
			_triangle(rings[i][k], rings[i + 1][n], rings[i + 1][k])


func _save(id: String) -> void:
	_made.generate_normals()
	var mesh := _made.commit()
	mesh.resource_name = id
	ResourceSaver.save(mesh, OUT % id)
	print("%s: %d triangoli" % [id, mesh.surface_get_array_len(0) / 3])
