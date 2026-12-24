extends GaldrEffect
## Radici: escono da terra attorno al bersaglio e a chi gli sta vicino, li stringono per `seconds` e fanno `power` danni al
## secondo. Tengono anche chi carica; un re solo a metà (`hold` del nemico decide).

const GROW := 0.28
const SINK := 0.45
const BARK := Color(0.37, 0.26, 0.17)
const MOSS := Color(0.33, 0.42, 0.18)

static var _claws: ArrayMesh           ## una stretta di sei radici, uguale per tutti: girata e scalata a caso

var _held: Array[Health] = []
var _roots: Array[MeshInstance3D] = []
var _ring: ShaderMaterial


func _begin() -> void:
	var center := body_of(target).global_position if target else global_position
	_held = foes(center, song.reach)
	_ring = wave(center, song.reach + 0.4, {color = Color(0.27, 0.35, 0.14, 0.85), hot = Color(0.6, 0.66, 0.36), rough = 1.3, width = 0.3, trail = 3.0})
	glide(create_tween(), _ring, &"front", 0.2, song.reach, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	flash(center + Vector3.UP, Color(0.62, 0.8, 0.35), 1.6, song.reach * 1.6, 0.8)
	shake(center - global_position, 0.45)
	for foe in _held:
		_grab(foe)
	if only_look:                          # nessuno da stringere: riempiono il cerchio
		for i in 6:
			_grow(center + Vector3(song.reach * 0.66, 0.0, 0.0).rotated(Vector3.UP, TAU * i / 5.0 + 0.4) * signf(i), randf_range(0.75, 1.15))
	_squeeze()


func _grab(foe: Health) -> void:
	var body := body_of(foe)
	if body.has_method(&"hold"):
		body.hold(song.seconds)
	HoldMark.put(body, song.seconds, Color(0.7, 0.76, 0.46))
	_grow(body.global_position, clampf(foe.bar_height * 0.62, 0.8, 1.5))


## Una stretta alta `tall` metri che esce da terra in `at`.
func _grow(at: Vector3, tall: float) -> void:
	var node := add_mesh(_mesh(), Vector3(at.x, ground(at) - 0.1, at.z))
	node.rotation.y = randf() * TAU
	node.scale = Vector3(1.15, 0.02, 1.15)
	node.create_tween().tween_property(node, ^"scale", Vector3(1.0, tall, 1.0), GROW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_roots.append(node)
	Burst.spawn(get_parent(), node.global_position + Vector3.UP * 0.2, {count = 10, color = Color(0.36, 0.29, 0.2, 0.9), size = 0.2,
			speed = 3.0, seconds = 0.6, fall = -7.0, lift = 1.0, spread = 60.0})


## Una stretta ogni secondo intero, poi rientrano quando lasciano la presa (con due parole non è un secondo tondo).
func _squeeze() -> void:
	for i in floori(song.seconds):
		await get_tree().create_timer(1.0, false).timeout
		for k in _held.size():
			if not is_instance_valid(_held[k]) or not _held[k].is_alive():
				continue
			strike(_held[k], song.power)
			var tight := _roots[k].create_tween()
			tight.tween_property(_roots[k], ^"scale:x", 0.84, 0.08)
			tight.parallel().tween_property(_roots[k], ^"scale:z", 0.84, 0.08)
			tight.tween_property(_roots[k], ^"scale:x", 1.0, 0.25)
			tight.parallel().tween_property(_roots[k], ^"scale:z", 1.0, 0.25)
	if fmod(song.seconds, 1.0) > 0.0:
		await get_tree().create_timer(fmod(song.seconds, 1.0), false).timeout
	var tween := create_tween().set_parallel()
	glide(tween, _ring, &"fade", 1.0, 0.0, SINK)
	for node in _roots:
		tween.tween_property(node, ^"position:y", node.position.y - 1.6, SINK).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(queue_free)


## Sei radici che escono da terra, si piegano verso il centro e finiscono a punta: tubi a cinque lati, 1 m d'altezza.
static func _mesh() -> ArrayMesh:
	if _claws:
		return _claws
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 7:
		var turn := TAU * k / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := rng.randf_range(0.62, 0.95)
		var tall := rng.randf_range(0.65, 1.1)
		var twist := rng.randf_range(0.5, 1.2) * (1.0 if k % 2 else -1.0)
		var thick := rng.randf_range(0.12, 0.17)
		var rings: Array[PackedVector3Array] = []
		for i in 8:
			var t := i / 7.0
			var away := out * (1.0 - t * t * 0.72) + sin(t * 9.0 + k) * 0.05
			var around := turn + twist * t
			var at := Vector3(cos(around) * away, sin(t * PI * 0.56) * tall, sin(around) * away)
			var ring := PackedVector3Array()
			var side := Vector3(cos(around), 0.0, sin(around))
			var up := Vector3(-sin(around), 0.35, cos(around)).normalized()
			for j in 5:
				var a := TAU * j / 5.0
				ring.append(at + (side * cos(a) + up * sin(a)) * thick * (1.0 - t * 0.93))
			rings.append(ring)
		for i in 7:
			var tint := BARK.lerp(MOSS, clampf(0.15 + i / 7.0 * 0.6 + rng.randf_range(-0.2, 0.2), 0.0, 1.0))
			for j in 5:
				var n := (j + 1) % 5
				for point: Vector3 in [rings[i][j], rings[i + 1][j], rings[i + 1][n], rings[i][j], rings[i + 1][n], rings[i][n]]:
					tool.set_color(tint)
					tool.add_vertex(point)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.9
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(material)
	_claws = tool.commit()
	return _claws
