class_name CloudShadows
extends Node
## Ombre di nuvole che scorrono sul terreno nella direzione del vento (nodo Wind).
## Le disegna lo shader del terreno (terrain_light.gdshader, uniform `cloud_*`) da un rumore che si ripete senza
## cuciture: un Decal costava ~4 ms sul telefono (docs/optimization.md). Solo sul terreno, non su alberi e PG:
## rinuncia da ricontrollare (docs/optimization.md → «Da decidere»; versione Decal nel commit 7ba017f).
## Quanto sono scure lo decide la versione di luce (ambience.gd → "clouds"; 0 = niente nuvole, es. cielo coperto).

## Lato di una ripetizione delle nuvole, in metri: deve superare la larghezza inquadrata.
@export var period := 64.0
## Velocità delle nuvole (m/s) con vento calmo; con la raffica fino a una volta e mezza.
@export var speed := 0.6
## Pixel per ripetizione: le ombre sono morbide, ne bastano pochi.
@export var resolution := 128
@export var shadow_color := Color(0.16, 0.19, 0.25)
## Spente dal 2026-12-17 (scelta dell'utente: stanno solo sul terreno, non su alberi e PG). Per riaccenderle: true.
@export var enabled := false

## Opacità delle ombre (0 = spente), da ambience.gd.
var strength := 0.0

var _scroll := Vector2.ZERO
var _mat: Resource   # Terrain3DMaterial della mappa (Ambience e Terrain3D sono fratelli)

@onready var _wind: Node = $"../Wind"


func _ready() -> void:
	if not enabled:   # ogni parametro scritto fa ricaricare tutto il materiale del terreno: da spente non scrivono niente
		set_process(false)
		return
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.03
	noise.fractal_octaves = 3
	var tile := noise.get_seamless_image(resolution, resolution)
	var img := Image.create(resolution, resolution, false, Image.FORMAT_R8)
	for y in resolution:
		for x in resolution:
			img.set_pixel(x, y, Color(smoothstep(0.48, 0.68, tile.get_pixel(x, y).r), 0, 0))
	img.generate_mipmaps()
	var terrain := get_node_or_null("../../Terrain3D")
	if terrain:
		_mat = terrain.material
		_setup.call_deferred(ImageTexture.create_from_image(img))   # dopo GameMap._ready, che mette lo shader


func _setup(tex: Texture2D) -> void:
	_mat.set_shader_param("cloud_map", tex)
	_mat.set_shader_param("cloud_period", period)
	_mat.set_shader_param("cloud_color", shadow_color)


func _process(delta: float) -> void:
	if not _mat:
		return
	var dir := Vector2.from_angle(deg_to_rad(_wind.direction_deg))
	_scroll = (_scroll + dir * speed * (1.0 + 0.5 * _wind.gust) * delta).posmod(period)
	_mat.set_shader_param("cloud_offset", _scroll)
	_mat.set_shader_param("cloud_strength", strength)
