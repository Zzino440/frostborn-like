extends GaldrEffect
## Pelle di pietra: schegge di roccia si staccano da terra e girano attorno a chi canta finché dura. La riduzione del danno la
## legge BattleRunes.guard dall'effetto a tempo `galdr_stoneskin`; per un nemico che canta vale sulla sua vita.

const SPIN := 1.7                      ## radianti al secondo
const RISE := 0.35
const CRUMBLE := 0.4

static var _shards: ArrayMesh

var _time := 0.0
var _stones: MeshInstance3D


func _begin() -> void:
	if caster.is_in_group(&"player"):
		caster.stats.add_buff(song.id, song.title, song.icon, [] as Array[StatModifier], song.seconds, "", "−%d%% danno subito" % roundi(song.power * 100.0))
	else:
		var health := Health.of(caster)
		health.guard = func(amount: float) -> float: return amount * (1.0 - song.power)
	_stones = add_mesh(_mesh(), global_position)
	_stones.scale = Vector3(1.8, 0.1, 1.8)
	create_tween().tween_property(_stones, ^"scale", Vector3.ONE * BULK[words - 1], RISE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var ring := wave(global_position, 2.4 * REACH[words - 1], {color = Color(0.52, 0.54, 0.55, 0.8), hot = Color(0.86, 0.89, 0.9), rough = 0.5, width = 0.25, trail = 1.0})
	var tween := create_tween()
	glide(tween, ring, &"front", 0.2, 2.0 * REACH[words - 1], 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	glide(tween.parallel(), ring, &"fade", 1.0, 0.0, 0.5)
	_dust()
	shake(Vector3.BACK, 0.35)


func _process(delta: float) -> void:
	_time += delta
	var over := not is_instance_valid(caster) or not Health.of(caster).is_alive()
	if _time >= song.seconds or over:
		set_process(false)
		if not over and not caster.is_in_group(&"player"):
			Health.of(caster).guard = Callable()
		_dust()
		var tween := create_tween().set_parallel()
		tween.tween_property(_stones, ^"scale", Vector3(1.5, 0.05, 1.5), CRUMBLE).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.chain().tween_callback(queue_free)
		return
	global_position = caster.global_position
	_stones.rotation.y += SPIN * delta
	_stones.position.y = sin(_time * 2.2) * 0.05
	if song.seconds - _time < 1.0:         # sta per finire: tremano
		_stones.position.y += sin(_time * 55.0) * 0.02


func _dust() -> void:
	Burst.spawn(get_parent(), global_position + Vector3.UP * 0.3, {count = 14, color = Color(0.6, 0.6, 0.58, 0.5), size = 0.55,
			speed = 2.4, seconds = 0.6, fall = -1.0, radius = 0.7, lift = 0.5})


## Tredici schegge a due altezze, un disegno solo.
static func _mesh() -> ArrayMesh:
	if _shards:
		return _shards
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)              # facce piatte: roccia, non vetro
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 13:
		var low := k < 7
		var turn := TAU * (k / 7.0 if low else (k - 7) / 6.0 + 0.08)
		var at := Vector3(cos(turn), 0.0, sin(turn)) * rng.randf_range(0.78, 0.92) + Vector3.UP * (rng.randf_range(0.45, 0.7) if low else rng.randf_range(1.15, 1.45))
		var size := Vector3(rng.randf_range(0.13, 0.2), rng.randf_range(0.2, 0.34), rng.randf_range(0.07, 0.11))
		var basis := Basis(Vector3.UP, -turn + PI * 0.5) * Basis(Vector3.FORWARD, rng.randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		var gray := rng.randf_range(0.36, 0.5)
		tool.set_color(Color(gray, gray * 1.01, gray * 1.02))
		# otto spigoli: un cristallo a due punte, più pieno di una scatola
		var tips: Array[Vector3] = [Vector3(0, size.y, 0), Vector3(0, -size.y, 0)]
		var belt: Array[Vector3] = []
		for j in 5:
			var a := TAU * j / 5.0
			belt.append(Vector3(cos(a) * size.x, rng.randf_range(-0.05, 0.05), sin(a) * size.z))
		for j in 5:
			for point: Vector3 in [tips[0], belt[(j + 1) % 5], belt[j], tips[1], belt[j], belt[(j + 1) % 5]]:
				tool.add_vertex(at + basis * point)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.85
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM      # come i materiali del PG: passandogli davanti non accendono la sua sagoma
	material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	material.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	material.stencil_reference = 1
	tool.set_material(material)
	_shards = tool.commit()
	return _shards
