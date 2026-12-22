class_name BarrowKit
## I pezzi dell'interno dei tumuli (docs/dungeon.md → «Il kit»): mesh per nome dal modello unico, i tre materiali che leggono
## le torce, fiamme, incisioni e suoni. Solo funzioni statiche: le usano stanze, porte e trappole.

const MODEL := preload("res://assets/environment/barrow/barrow_kit_model_v02.glb")
const STONE := preload("res://game/world/barrow/barrow_stone_material.tres")
const IRON := preload("res://game/world/barrow/barrow_iron_material.tres")
const CLAY := preload("res://game/world/barrow/barrow_clay_material.tres")
const PROP := preload("res://game/world/barrow/barrow_prop_material.tres")        ## arredi e porte: atlante di legno, ferro, osso…
const FLAME := preload("res://game/systems/crafting/forge_flame.gdshader")
const SIGN_SHADER := preload("res://game/world/barrow/barrow_sign.gdshader")
const BAND := preload("res://assets/environment/barrow/barrow_band_v01.png")
const CIRCLE := preload("res://assets/environment/barrow/barrow_ring_v01.png")
## I tre segni dei tumuli: lupo, corvo, serpente (l'ordine è quello in cui girano pilastri e anelli).
const SIGNS: Array[Texture2D] = [
	preload("res://assets/environment/barrow/barrow_sign_wolf_v01.png"),
	preload("res://assets/environment/barrow/barrow_sign_raven_v01.png"),
	preload("res://assets/environment/barrow/barrow_sign_serpent_v01.png"),
]
const MAX_TORCHES := 8
## Di che cosa sono i pezzi: qui quelli di ferro e di coccio. Chi ha le UV pesca dall'atlante, il resto è pietra (`material_for`).
const IRON_PIECES: Array[String] = ["floor_bars", "grate", "torch_iron", "chain", "axe_shaft", "axe_blade"]
const CLAY_PIECES: Array[String] = ["urn_0", "urn_1", "urn_2", "shard"]

const RING := preload("res://game/world/barrow/sounds/ring_turn.tres")          ## pietra che gira, incastro a 0,9 s
const RING_DOOR := preload("res://assets/third_party/freesound/barrow/ring_door_open.ogg")                     ## macina 4 s, si ferma a 4,05
const GATE_OPEN := preload("res://assets/third_party/freesound/barrow/grate_open.ogg")                         ## ferma a 1,5 s
const GATE_CLOSE := preload("res://assets/third_party/freesound/barrow/grate_close.ogg")                       ## colpo a 0,4 s
const SLIDE := preload("res://assets/third_party/freesound/barrow/lid_slide.ogg")                              ## lastra che scivola, 1,38 s
const SLAB := preload("res://assets/third_party/freesound/barrow/lid_fall.ogg")                                ## lastra che cade: colpo subito
const WALL := preload("res://assets/third_party/freesound/barrow/secret_wall.ogg")                             ## muro che rientra, 2,5 s
const CLICK := preload("res://assets/third_party/freesound/barrow/trap_click.ogg")
const DARTS := preload("res://game/world/barrow/sounds/trap_darts.tres")
const WHOOSH := preload("res://game/world/barrow/sounds/trap_axe.tres")         ## culmina a 0,2 s
const IGNITE := preload("res://assets/third_party/freesound/barrow/brazier_light.ogg")
const URN := preload("res://game/world/barrow/sounds/urn_break.tres")
const WAKE := preload("res://game/world/barrow/sounds/niche_wake.tres")         ## un morto che si alza
const KING_RISE := preload("res://assets/third_party/freesound/king/king_rise.ogg")                            ## 3,9 s, tamburo a 2,45
const STONE_HIT := preload("res://assets/third_party/freesound/hit_pickaxe_stone_rec_01.ogg")
const BONES := preload("res://assets/environment/ruins/bones/ruin_bones_base_model_v01.glb")
const STAIRS := preload("res://assets/third_party/freesound/barrow/stairs.ogg")                           ## quattro secondi di gradini
const BLAZE := preload("res://assets/third_party/freesound/barrow/trap_fire.ogg")                              ## 1,2 s pieni e si spegne

static var fire := Color(1.0, 0.62, 0.25)      ## colore dei fuochi e dei segni accesi in questo tumulo (`dress`)
static var _meshes: Dictionary[String, Mesh] = {}
static var _sign_mats: Dictionary[Texture2D, ShaderMaterial] = {}
static var _bones: Mesh
static var _flame_mat: ShaderMaterial          ## torce e bracieri, del colore del tumulo
static var _trap_flame_mat: ShaderMaterial     ## fiamme delle trappole: sempre arancioni, si riconoscono
static var _day_mat: ShaderMaterial


static func mesh(piece: String) -> Mesh:
	if _meshes.is_empty():
		var root := MODEL.instantiate()
		for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(node.name)] = node.mesh
		root.free()
	return _meshes[piece]


static func has_piece(name: String) -> bool:
	if _meshes.is_empty():
		mesh("wall_0")
	return _meshes.has(name)


## Il materiale giusto per un pezzo, dal nome.
static func material_for(name: String) -> Material:
	if mesh(name).surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV:
		return PROP
	return IRON if name in IRON_PIECES else CLAY if name in CLAY_PIECES else STONE


## Un pezzo sciolto (cose che si muovono o si rompono): il resto lo cuce la stanza in una mesh sola.
static func piece(name: String, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(name)
	node.material_override = material if material else material_for(name)
	node.name = name.to_pascal_case()
	return node


## Pietra e fuoco di questo tumulo (BarrowData): da chiamare prima di montare le stanze.
static func dress(look: BarrowData) -> void:
	fire = look.fire
	STONE.set_shader_parameter(&"tint_a", look.stone_dark)
	STONE.set_shader_parameter(&"tint_b", look.stone_light)
	for material: ShaderMaterial in [STONE, IRON, CLAY, PROP]:
		material.set_shader_parameter(&"torch_color", fire)
	if _flame_mat == null:
		_flame_mat = _new_flame()
	_flame_mat.set_shader_parameter(&"core_color", fire.lerp(Color.WHITE, 0.45))
	_flame_mat.set_shader_parameter(&"edge_color", Color.from_hsv(fire.h, minf(fire.s * 1.25, 1.0), fire.v))


static func _new_flame() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FLAME
	material.render_priority = 1
	return material


## Le torce che illuminano la pietra adesso (posizione e forza, al massimo otto).
static func light_stone(torches: PackedVector4Array) -> void:
	torches.resize(MAX_TORCHES)
	for material: ShaderMaterial in [STONE, IRON, CLAY, PROP]:
		material.set_shader_parameter(&"torches", torches)


## Luce vera, spenta e senza ombre, per chi cammina e per i bauli: la pietra (livello 2) ha già la sua nello shader.
static func lamp(reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.omni_range = reach
	light.omni_attenuation = 1.1
	light.light_energy = 0.0
	light.light_cull_mask = 1
	light.light_color = fire.lerp(Color.WHITE, 0.4)
	return light


static func bones() -> Mesh:
	if _bones == null:
		var model := BONES.instantiate()
		_bones = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		model.free()
	return _bones


static func flame(size: Vector2, trap := false) -> MeshInstance3D:
	if trap and _trap_flame_mat == null:
		_trap_flame_mat = _new_flame()
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(0.0, size.y * 0.5, 0.0)
	node.mesh = quad
	node.material_override = _trap_flame_mat if trap else _flame_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_instance_shader_parameter(&"seed", randf())
	return node


## Chiazza di luce del giorno (somma di colore, sfumata ai bordi).
static func daylight(size: Vector2) -> MeshInstance3D:
	if _day_mat == null:
		_day_mat = ShaderMaterial.new()
		_day_mat.shader = preload("res://game/systems/crafting/forge_glow.gdshader")
		_day_mat.set_shader_parameter(&"center_color", Color(0.62, 0.78, 1.0))
		_day_mat.set_shader_parameter(&"edge_color", Color(0.2, 0.32, 0.5))
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	node.mesh = quad
	node.material_override = _day_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_instance_shader_parameter(&"intensity", 0.34)
	return node


## Incisione larga `size` metri; guarda +Z.
static func carving(texture: Texture2D, size: Vector2) -> MeshInstance3D:
	if not _sign_mats.has(texture):
		var material := ShaderMaterial.new()
		material.shader = SIGN_SHADER
		material.set_shader_parameter(&"sign_tex", texture)
		_sign_mats[texture] = material
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	node.mesh = quad
	node.material_override = _sign_mats[texture]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Accende (o spegne) un'incisione in `seconds`.
static func glow(node: MeshInstance3D, strength: float, seconds := 0.5, color := fire) -> void:
	var from: Variant = node.get_instance_shader_parameter(&"glow")
	var start: float = (from as Color).a if from is Color else 0.0
	node.create_tween().tween_method(func(a: float) -> void:
			node.set_instance_shader_parameter(&"glow", Color(color, a)), start, strength, seconds)


static func sound(parent: Node3D, stream: AudioStream, at: Vector3, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = 7.0
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = at
	p.play()
	return p


## Sbuffo di polvere: qualche granello che scende e svanisce.
static func dust(parent: Node3D, at: Vector3, extents: Vector3, amount := 18) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = 1.6
	p.explosiveness = 0.75
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0.0, -0.5, 0.0)
	p.damping_min = 0.6
	p.damping_max = 1.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.color_ramp = _dust_ramp()
	p.mesh = _dust_quad()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)


static var _ramp: Gradient
static var _quad: QuadMesh


static func _dust_ramp() -> Gradient:
	if _ramp == null:
		_ramp = Gradient.new()
		_ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		_ramp.colors = PackedColorArray([Color(0.42, 0.37, 0.31, 0.0), Color(0.42, 0.37, 0.31, 0.42), Color(0.4, 0.36, 0.32, 0.0)])
	return _ramp


static func _dust_quad() -> QuadMesh:
	if _quad == null:
		var shape := Gradient.new()
		shape.offsets = PackedFloat32Array([0.0, 1.0])
		shape.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		var puff := GradientTexture2D.new()
		puff.gradient = shape
		puff.width = 32
		puff.height = 32
		puff.fill = GradientTexture2D.FILL_RADIAL
		puff.fill_from = Vector2(0.5, 0.5)
		puff.fill_to = Vector2(1.0, 0.5)
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = puff
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_quad = QuadMesh.new()
		_quad.size = Vector2(0.55, 0.55)
		_quad.material = material
	return _quad
