class_name BarrowKit
## I pezzi dell'interno dei tumuli (docs/dungeon.md → «Il kit»): mesh per nome dal modello unico, i materiali che leggono
## le torce, fiamme, incisioni e suoni. Solo funzioni statiche: le usano stanze, porte e trappole.

## Il kit, poi i pezzi che hanno un modello loro: a pari nome vale l'ultimo.
const MODELS: Array[PackedScene] = [
	preload("res://assets/environment/barrow/barrow_kit_model_v05.glb"),
	preload("res://assets/environment/barrow/barrow_lights_kit_model_v01.glb"),      ## torce, cesta, lampade e candele a misura d'uomo
	preload("res://assets/environment/barrow/barrow_smith_kit_model_v01.glb"),       ## la fonderia, e le scorie rifatte
	preload("res://assets/environment/barrow/barrow_tale_kit_model_v01.glb"),        ## i morti e la roba delle scene (BarrowTale)
	preload("res://assets/environment/barrow/barrow_ways_kit_model_v01.glb"),        ## le due porte sul mondo di fuori (BarrowDay)
	preload("res://assets/environment/barrow/barrow_litter_kit_model_v01.glb"),      ## terra e detriti ammucchiati (BarrowDecor)
	preload("res://assets/environment/barrow/barrow_containers_model_v01.glb"),      ## quello che si apre (BarrowContainer)
]
const PROP := preload("res://game/world/barrow/barrow_prop_material.tres")      ## arredi e porte: atlante di legno, ferro, osso…
const STONE := preload("res://game/world/barrow/barrow_stone_material.tres")    ## muri, pilastri, massi
const GROUND := preload("res://game/world/barrow/barrow_ground_material.tres")  ## il pavimento: riempie lo schermo, quindi è il più leggero
const POOL := preload("res://game/world/barrow/barrow_pool_material.tres")      ## acqua ferma e ghiaccio
const VEIL := preload("res://game/world/barrow/barrow_veil_material.tres")      ## la nebbia oltre una porta chiusa
const IRON := preload("res://game/world/barrow/barrow_iron_material.tres")
const CHEST := preload("res://game/world/barrow/barrow_chest_material.tres")    ## il baule del gioco, letto dalle stesse torce
const CLAY := preload("res://game/world/barrow/barrow_clay_material.tres")
const SIGN_SHADER := preload("res://game/world/barrow/barrow_sign.gdshader")
const SIGN_READS: Array[StringName] = [&"light_map", &"map_rect", &"torch_color", &"king_color", &"ambient_color", &"king_from", &"stir", &"aside", &"wake", &"wake_box"]
const BAND := preload("res://assets/environment/barrow/barrow_band_v01.png")
const CIRCLE := preload("res://assets/environment/barrow/barrow_ring_v01.png")
## I tre segni dei tumuli: lupo, corvo, serpente (l'ordine è quello in cui girano pilastri e anelli).
const SIGNS: Array[Texture2D] = [
	preload("res://assets/environment/barrow/barrow_sign_wolf_v01.png"),
	preload("res://assets/environment/barrow/barrow_sign_raven_v01.png"),
	preload("res://assets/environment/barrow/barrow_sign_serpent_v01.png"),
]
const MIST := preload("res://assets/environment/barrow/barrow_mist_v01.png")

const WORKS := -9.0                    ## dB in meno a tutto quello che si muove da solo: porte, anelli, leve, grate (`works`)
const RING := preload("res://game/world/barrow/sounds/ring_turn.tres")          ## pietra che gira, incastro a 0,9 s
const RING_DOOR := preload("res://assets/third_party/freesound/barrow/ring_door_open.ogg")                     ## macina 4 s, si ferma a 4,05
const GATE_OPEN := preload("res://assets/third_party/freesound/barrow/grate_open.ogg")                         ## ferma a 1,5 s
const GATE_CLOSE := preload("res://assets/third_party/freesound/barrow/grate_close.ogg")                       ## colpo a 0,4 s
const SLIDE := preload("res://assets/third_party/freesound/barrow/lid_slide.ogg")                              ## lastra che scivola, 1,38 s
const SLAB := preload("res://assets/third_party/freesound/barrow/lid_fall.ogg")                                ## lastra che cade: colpo subito
const WALL := preload("res://assets/third_party/freesound/barrow/secret_wall.ogg")                             ## muro che rientra, 2,5 s
const CLICK := preload("res://assets/third_party/freesound/barrow/trap_click.ogg")
const DARTS := preload("res://game/world/barrow/sounds/trap_darts.tres")
const WHOOSH := preload("res://game/world/barrow/sounds/trap_axe.tres")         ## culmina a 0,25 s
const IGNITE := preload("res://game/world/barrow/sounds/brazier_light.tres")
const URN := preload("res://game/world/barrow/sounds/urn_break.tres")
const WAKE := preload("res://game/world/barrow/sounds/niche_wake.tres")         ## un morto che si alza
const KING_RISE := preload("res://assets/third_party/freesound/king/king_rise.ogg")                            ## 3,9 s, tamburo a 2,45
const STONE_HIT := preload("res://assets/third_party/freesound/hit_pickaxe_stone_rec_01.ogg")
const BONES := preload("res://assets/environment/ruins/bones/ruin_bones_base_model_v01.glb")
const STAIRS := preload("res://assets/third_party/freesound/barrow/stairs.ogg")                           ## quattro secondi di gradini
const POOLS: Array[String] = ["puddle", "ice_sheet"]     ## non stanno nel modello: li disegna la stanza (BarrowRoom.add_puddle)
const DUST := Flurry.STONE
const HAMMER := preload("res://game/world/barrow/sounds/omen_hammer.tres")       ## il maglio del Fabbro, con la coda della sala
const BELLOWS := preload("res://game/systems/crafting/forge_bellows.tres")
const EMBERS := preload("res://assets/third_party/freesound/forge/forge_fire_loop.ogg")                         ## fuoco basso, in giro continuo
const BLAZE := preload("res://game/world/barrow/sounds/trap_fire.tres")          ## vampata di 1,2 s

static var fire := Color(1.0, 0.62, 0.25)      ## il fuoco del re: la sua sala e i segni accesi in questo tumulo (`dress`)
static var torch := Color(1.0, 0.62, 0.25)     ## il fuoco delle torce, dall'ingresso alla sua porta
static var look := BarrowData.new()            ## l'aspetto di questo tumulo: lo leggono le stanze mentre si montano
static var post := _post()                      ## uno stipite, per la mappa delle luci (BarrowBake)
static var _meshes: Dictionary[String, Mesh] = {}
static var _lit: Array[ShaderMaterial] = []
static var _sign_mats: Dictionary[Texture2D, ShaderMaterial] = {}
static var _bones: Mesh


## Il kit ha questo pezzo? (un pezzo che manca si salta: il modello cresce senza toccare chi lo usa)
static func has_piece(name: String) -> bool:
	_load()
	return _meshes.has(name) or name in POOLS


static func _post() -> BoxMesh:
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 2.8, 0.7)
	return box


static func mesh(piece: String) -> Mesh:
	return _meshes[piece] if has_piece(piece) else null


static func _load() -> void:
	if _meshes.is_empty():
		for model in MODELS:
			var root := model.instantiate()
			for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				_meshes[String(node.name)] = node.mesh
			root.free()
		_meshes["door_frame"] = _lintel(_meshes["door_frame"])


## L'architrave di una porta se ne va col suo muro (A sotto 0,25), ma non è una cima che frana nel vuoto come quella dei muri (A zero, barrow_lit).
static func _lintel(frame: Mesh) -> ArrayMesh:
	var arrays := frame.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		colors[i].a = maxf(colors[i].a, 0.2)
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Un pezzo sciolto (cose che si muovono o si rompono): il resto lo cuce la stanza in una mesh sola.
static func piece(name: String, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(name)
	node.material_override = material if material else material_for(name)
	node.name = name.to_pascal_case()
	return node


## I materiali che leggono la luce del tumulo.
static func lit() -> Array[ShaderMaterial]:
	if _lit.is_empty():
		_lit = [GROUND, STONE, POOL, IRON, CLAY, PROP, CHEST, BarrowMelt.dress(), BarrowRift.dress()]
	return _lit


## Quelli che leggono la mappa dei fuochi: la pietra e gli arredi, e i segni scolpiti.
static func reading() -> Array[ShaderMaterial]:
	return lit() + _sign_mats.values()


## Tutti i materiali che aspettano la luce quando una stanza si apre (`wake` negli shader).
static func waking() -> Array[ShaderMaterial]:
	return reading() + ([BarrowAir.dress()] as Array[ShaderMaterial])


## Il pezzo pesca dall'atlante degli arredi? (la pietra non ha UV: la trama la proietta lo shader)
static func is_prop(name: String) -> bool:
	return mesh(name).surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV


## Il materiale giusto per un pezzo di pietra o di arredo; ferro e coccio li dice chi lo chiede.
static func material_for(name: String) -> ShaderMaterial:
	return PROP if is_prop(name) else STONE


## Pietra, fuoco e aria di questo tumulo (BarrowData → Aspetto): da chiamare prima di montare le stanze.
static func dress(data: BarrowData) -> void:
	look = data
	fire = data.fire
	torch = data.torch if data.torch.a > 0.0 else data.fire
	for material: ShaderMaterial in [GROUND, STONE, POOL]:
		material.set_shader_parameter(&"tint_a", data.stone_dark)
		material.set_shader_parameter(&"tint_b", data.stone_light)
		material.set_shader_parameter(&"earth_color", Vector3(data.earth.r, data.earth.g, data.earth.b))
	VEIL.set_shader_parameter(&"mist_tex", MIST)
	VEIL.set_shader_parameter(&"deep_color", data.deep_color)
	for material in reading():
		material.set_shader_parameter(&"torch_color", torch)
		material.set_shader_parameter(&"king_color", fire)
		material.set_shader_parameter(&"ambient_color", data.ambient)
	for material in lit():
		material.set_shader_parameter(&"mist_tex", MIST)
		material.set_shader_parameter(&"shaft_color", data.shaft_color)
		material.set_shader_parameter(&"glim_color", data.glim)
		material.set_shader_parameter(&"mist_color", data.mist_color)
		material.set_shader_parameter(&"mist", data.mist)
		material.set_shader_parameter(&"damp", data.damp)
		material.set_shader_parameter(&"cover_color", data.cover_color)
		material.set_shader_parameter(&"cover", data.cover)
		material.set_shader_parameter(&"glitter", data.glitter)
		material.set_shader_parameter(&"deep_color", data.deep_color)
	BarrowDay.dress().set_shader_parameter(&"day_color", BarrowDay.color(data))
	BarrowDay.dress().set_shader_parameter(&"ground_color", Vector3(data.earth.r, data.earth.g, data.earth.b))
	for value: StringName in [&"deep_mist", &"deep_glow", &"pool_color", &"pool_deep", &"lights_color", &"lights"]:
		BarrowRift.dress().set_shader_parameter(value, data.get(value))


## Il baule del gioco dentro un tumulo: stesso modello e stesse texture, ma legge le torce cotte come la pietra attorno.
static func dress_chest(chest: Node3D) -> void:
	for node: MeshInstance3D in chest.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		node.set_surface_override_material(0, CHEST)       # l'altra superficie è il fondo buio, resta com'è
		node.layers = 2


## Luce vera, spenta e senza ombre, per chi cammina e per i bauli: la pietra (livello 2) ha già la sua nello shader.
static func lamp(reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.omni_range = reach
	light.omni_attenuation = BarrowLight.LAMP_FADE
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


## Incisione larga `size` metri; guarda +Z.
static func carving(texture: Texture2D, size: Vector2) -> MeshInstance3D:
	if not _sign_mats.has(texture):
		var material := ShaderMaterial.new()
		material.shader = SIGN_SHADER
		material.set_shader_parameter(&"sign_tex", texture)
		for value in SIGN_READS:           # uno nuovo può nascere a tumulo già montato
			material.set_shader_parameter(value, STONE.get_shader_parameter(value))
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


## Porte, anelli, leve, grate, muri che rientrano: si aprono a decine per discesa, e stanno sotto ai colpi e alle voci (WORKS dB in meno).
static func works(parent: Node3D, stream: AudioStream, at: Vector3, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	return sound(parent, stream, at, volume_db + WORKS, pitch)


## Un colpo che si sente sotto i piedi.
static func shake(from: Node3D, strength: float) -> void:
	var camera := from.get_viewport().get_camera_3d()
	if camera and camera.has_method(&"nudge"):
		camera.call(&"nudge", Vector3(0.3, 0.0, 1.0), strength)


## Sbuffo di polvere dalla pietra (Flurry).
static func dust(at: Vector3, extents: Vector3, amount := 18) -> void:
	Flurry.puff(at, amount, {color = DUST, spread = extents, speed = 0.7, lift = 0.5, size = 0.34, life = 1.1, fall = 1.2, bits = 0.35})


## Un colpo di maglio da qualche parte oltre i muri.
static func blow(from: Node3D, at: Vector3, strength: float) -> void:
	sound(from, HAMMER, at + Vector3(0.0, 1.0, -6.0), 3.0 * strength)
	rattle(from, at, strength)


## La stanza trema, e dal soffitto attorno a `at` cadono `many` sbuffi di polvere.
static func rattle(from: Node3D, at: Vector3, strength: float, many := 5, color := DUST) -> void:
	shake(from, strength)
	for i in many:
		Flurry.puff(at + Vector3(randf_range(-6.0, 6.0), 2.9, randf_range(-6.0, 2.0)), 12, {color = color, spread = Vector3(0.4, 0.1, 0.4), speed = 0.12, lift = 0.0, size = 0.2,
				life = 1.4, fall = 2.2, drag = 0.5, bits = 0.7})
