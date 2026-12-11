extends Decal
## Ombre di nuvole che scorrono sul terreno nella direzione del vento (nodo Wind).
## Un solo Decal grande (il renderer Mobile disegna al massimo 8 decal per mesh e il terreno è una mesh sola):
## la texture contiene 2×2 ripetizioni di un rumore che si ripete senza cuciture, così il decal resta
## fermo nel mondo mentre le nuvole scorrono e, quando la camera si allontana, salta di una ripetizione senza che si veda.
## Quanto sono scure lo decide la versione di luce (ambience.gd → "clouds"; 0 = niente nuvole, es. cielo coperto).

## Lato di una ripetizione delle nuvole, in metri: deve superare la larghezza inquadrata.
@export var period := 64.0
## Velocità delle nuvole (m/s) con vento calmo; con la raffica fino a una volta e mezza.
@export var speed := 0.6
## Pixel per ripetizione: le ombre sono morbide, ne bastano pochi.
@export var resolution := 128
@export var shadow_color := Color(0.16, 0.19, 0.25)

var _scroll := Vector2.ZERO

@onready var _wind: Node = $"../Wind"


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.03
	noise.fractal_octaves = 3
	var tile := noise.get_seamless_image(resolution, resolution)
	var img := Image.create(resolution * 2, resolution * 2, false, Image.FORMAT_RGBA8)
	for y in resolution:
		for x in resolution:
			var a := smoothstep(0.48, 0.68, tile.get_pixel(x, y).r)
			var c := Color(shadow_color, a)
			img.set_pixel(x, y, c)
			img.set_pixel(x + resolution, y, c)
			img.set_pixel(x, y + resolution, c)
			img.set_pixel(x + resolution, y + resolution, c)
	img.generate_mipmaps()
	texture_albedo = ImageTexture.create_from_image(img)
	size = Vector3(period * 2.0, 60.0, period * 2.0)
	normal_fade = 0.0
	upper_fade = 0.0
	lower_fade = 0.0


func _process(delta: float) -> void:
	var dir := Vector2.from_angle(deg_to_rad(_wind.direction_deg))
	_scroll = (_scroll + dir * speed * (1.0 + 0.5 * _wind.gust) * delta).posmod(period)
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var cam := Vector2(camera.global_position.x, camera.global_position.z)
	var center := _scroll + ((cam - _scroll) / period).round() * period
	global_position = Vector3(center.x, camera.global_position.y - 20.0, center.y)
