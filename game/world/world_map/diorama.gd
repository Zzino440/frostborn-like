extends MeshInstance3D
## Plastico della mappa del mondo (docs/world.md → «Mappa del mondo» → *Plastico*). Suolo, boschi e mare di nebbia arrivano già fatti
## da tools/world_map_bake.sh: sole, ombre e colori stanno nelle texture, in gioco si disegnano e basta. Qui si mette quello che cambia:
## la neve di oggi, la nebbia sulle terre ancora chiuse, i fiocchi dove nevica, i corvi.

const CORNER := Vector2(-96.0, -72.0)     ## angolo nord-ovest di `heights`
const CELL := 0.375                       ## m fra due quote
const MISTY: Array[StringName] = [&"place_dark_wood", &"place_dead_forest"]   ## qui un velo ristagna sempre
const VEIL := 0.45                        ## quanta nebbia, dove ristagna (1 = quella di una terra chiusa)
const LIFT_SECONDS := 2.8
const FLAKES := 60                        ## fiocchi sopra una terra in bufera…
const DROPS := 320                        ## …e gocce sotto un temporale
const CROWS := 3                          ## corvi sopra una terra dove hanno chiesto qualcosa

@export var heights: Image
@export var mist: Mesh
@export var flake: Mesh
@export var crow_look: Material

var _mists := {}                          ## WorldPlace → la sua nebbia


func _ready() -> void:
	var winter := float(Seasons.is_winter())
	for look: ShaderMaterial in [get_surface_override_material(0), $Trees.material_override]:
		look.set_shader_parameter(&"winter", winter)
	var land := ImageTexture.create_from_image(heights)
	for look: ShaderMaterial in [$Sea.get_surface_override_material(0), mist.surface_get_material(0)]:
		look.set_shader_parameter(&"land", land)


## Quota del plastico in (x, z).
func height_at(x: float, z: float) -> float:
	var p := ((Vector2(x, z) - CORNER) / CELL).clamp(Vector2.ZERO, Vector2(heights.get_size()) - Vector2(1.001, 1.001))
	var i := Vector2i(p)
	var f := p - Vector2(i)
	var north := lerpf(heights.get_pixelv(i).r, heights.get_pixel(i.x + 1, i.y).r, f.x)
	return lerpf(north, lerpf(heights.get_pixel(i.x, i.y + 1).r, heights.get_pixel(i.x + 1, i.y + 1).r, f.x), f.y)


## I modellini poggiano sul plastico, qualunque quota abbia lì.
func stand(places: Array) -> void:
	for p: Node3D in places:
		p.position.y = height_at(p.position.x, p.position.z)


## Il tempo di oggi sopra le terre: chiuse nella nebbia finché non cade il re che le tiene (la mappa la alza con `lift_mist` la prima
## volta che le mostra), fiocchi dove adesso nevica e gocce dove piove.
func show_today(places: Array) -> void:
	var falling := PackedVector4Array()       # dove, e 1 se è una goccia
	for p: WorldPlace in places:
		if p.place.kind == PlaceData.Kind.BARROW or p.place.kind == PlaceData.Kind.BASE:
			continue
		var seen := p.place.kings_needed == 0 or (Progress.is_open(p.place) and Progress.firsts.has("shown:" + p.place.id))
		if not seen or p.place.id in MISTY:
			_lay_mist(p, VEIL if seen else 1.0)
		var sky := Seasons.atmosphere_at(p.place)
		for i in roundi(sky.snowfall * FLAKES + sky.rainfall * DROPS):
			var at := p.position + Vector3(randf_range(-6.0, 4.0), 0.0, randf_range(-4.5, 4.5))
			falling.append(Vector4(at.x, at.y, at.z, float(sky.rainfall > 0.0)))
	if falling:
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(-52.0))   # di faccia alla camera, che non gira mai
		_scatter(flake, null, falling.size(), func(all: MultiMesh, i: int) -> void:
			all.set_instance_transform(i, Transform3D(tilt.scaled(Vector3.ONE * randf_range(0.7, 1.3)), Vector3(falling[i].x, falling[i].y, falling[i].z)))
			all.set_instance_custom_data(i, Color(randf(), randf(), falling[i].w, 0)))


## La nebbia si alza da una terra appena aperta.
func lift_mist(place: WorldPlace) -> void:
	if _mists.has(place):
		var from: MeshInstance3D = _mists[place]
		from.create_tween().tween_method(func(cover: float) -> void: from.set_instance_shader_parameter(&"cover", cover),
				1.0, VEIL if place.place.id in MISTY else 0.0, LIFT_SECONDS).set_trans(Tween.TRANS_SINE)


## Corvi in cerchio: qualcuno sopra ogni luogo di `asked`, e una coppia sempre in giro attorno all'accampamento.
func send_crows(asked: Array) -> void:
	var flight: Array[Array] = [[Vector3(2.0, 0.0, -7.0), 9.0], [Vector3(2.0, 0.0, -7.0), 7.6]]   # attorno a cosa, raggio
	for p: WorldPlace in asked:
		for i in CROWS:
			flight.append([p.position, 1.6 + 0.9 * i])
	_scatter(_crow(), crow_look, flight.size(), func(all: MultiMesh, i: int) -> void:
		all.set_instance_transform(i, Transform3D(Basis.IDENTITY, flight[i][0]))
		all.set_instance_custom_data(i, Color(flight[i][1], (0.35 / flight[i][1]) * (-1.0 if i % 3 == 2 else 1.0), i * 0.29, 4.6 + 0.6 * (i % 3))))


func _lay_mist(place: WorldPlace, cover: float) -> void:
	var bank := MeshInstance3D.new()
	bank.mesh = mist
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bank.custom_aabb = AABB(Vector3(-100, -5, -80), Vector3(200, 30, 150))   # le quote le mette lo shader
	bank.position = Vector3(place.position.x, 0, place.position.z)
	add_child(bank)
	bank.set_instance_shader_parameter(&"spot", Vector2(place.position.x, place.position.z))
	bank.set_instance_shader_parameter(&"cover", cover)
	_mists[place] = bank


## `count` copie di `what` in una draw call, messe una per una da `put`.
func _scatter(what: Mesh, look: Material, count: int, put: Callable) -> void:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = what
	all.instance_count = count
	for i in count:
		put.call(all, i)
	var node := MultiMeshInstance3D.new()
	node.multimesh = all
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-100, -5, -80), Vector3(200, 30, 150))   # si muovono nello shader
	add_child(node)


## Un corvo visto da lontano: corpo, coda e due ali in due pezzi, becco verso -Z.
func _crow() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in [Vector2(0, -0.13), Vector2(0.03, 0.0), Vector2(-0.03, 0.0), Vector2(0.03, 0.0), Vector2(0.03, 0.15), Vector2(-0.03, 0.15),
			Vector2(0.03, 0.0), Vector2(-0.03, 0.15), Vector2(-0.03, 0.0)]:
		st.add_vertex(Vector3(p.x, 0, p.y))
	for side: float in [-1.0, 1.0]:
		for p: Vector2 in [Vector2(0, -0.05), Vector2(0.15, -0.08), Vector2(0.15, 0.035), Vector2(0, -0.05), Vector2(0.15, 0.035), Vector2(0, 0.05),
				Vector2(0.15, -0.08), Vector2(0.32, 0.02), Vector2(0.15, 0.035)]:
			st.add_vertex(Vector3(p.x * side, 0, p.y))
	return st.commit()
