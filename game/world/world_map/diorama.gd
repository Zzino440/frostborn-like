extends MeshInstance3D
## Plastico della mappa del mondo: suolo pulito (`ground`, colori semplici × grana delle texture del terreno, mappe da
## tools/world_map_ground.py) su colline dal rumore che crescono verso i bordi, piatte dove stanno i luoghi. Sopra, pini e
## rocce 3D radi dove la maschera li suggerisce: pini sul sottobosco, pini secchi sulla brina, rocce sulla roccia.

@export var size := Vector2(80, 64)   ## parte coperta dall'immagine (e dai luoghi)
@export var margin := 30.0   ## neve e colline tutto attorno, oltre l'immagine, perché il bordo della tavola non si veda
@export var step := 1.0
@export var height := 1.6
@export var flat_spots: Array[Vector3] = []   ## dove stanno i luoghi (XZ; la Y non conta): terreno piatto attorno
@export var flat_radius := 4.0
@export var noise_seed := 7
@export var decor_count := 90
@export var pine: PackedScene
@export var dead_pine: PackedScene
@export var rock: PackedScene
@export var ground: ShaderMaterial   ## diorama_terrain.tres: le sue mappe coprono `size`, in alto il nord (-Z)

const SKIRT := 1.2   ## spessore della tavola sotto lo zero

static var _built: Mesh   ## il suolo già fatto: è sempre lo stesso, e montarlo a ogni apertura fermava il gioco

var _hills := FastNoiseLite.new()
var _image: Image


func _ready() -> void:
	_hills.seed = noise_seed
	_hills.frequency = 0.07
	_hills.fractal_octaves = 4
	if _built:
		mesh = _built
	else:
		_build()
		_built = mesh
	_decorate()


func _build() -> void:
	var nx := int((size.x + margin * 2) / step)
	var nz := int((size.y + margin * 2) / step)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for iz in nz + 1:
		for ix in nx + 1:
			var x := -size.x * 0.5 - margin + ix * step
			var z := -size.y * 0.5 - margin + iz * step
			var h := height_at(x, z)
			pts.append(Vector3(x, h, z))
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			for i in [a, b, c, b, d, c]:
				st.set_uv(_uv(pts[i]))
				st.add_vertex(pts[i])
	# Fianchi: una fascia verticale da ogni lato, dal terreno fin sotto la tavola, col colore del bordo dell'immagine.
	var sides := [[0, 1, nx + 1], [nz * (nx + 1), 1, nx + 1], [0, nx + 1, nz + 1], [nx, nx + 1, nz + 1]]
	for side in sides:
		for k in side[2] - 1:
			var p0: Vector3 = pts[side[0] + k * side[1]]
			var p1: Vector3 = pts[side[0] + (k + 1) * side[1]]
			var q0 := Vector3(p0.x, -SKIRT, p0.z)
			var q1 := Vector3(p1.x, -SKIRT, p1.z)
			for v in [p0, q0, p1, p1, q0, q1]:
				st.set_uv(_uv(v))
				st.add_vertex(v)
	st.generate_normals()
	var mesh_out := st.commit()
	mesh_out.surface_set_material(0, ground)   # oltre le mappe resta il bianco del loro bordo
	mesh = mesh_out


func _uv(p: Vector3) -> Vector2:
	return Vector2(p.x / size.x + 0.5, p.z / size.y + 0.5)


## 0 al centro (base), ~1 sull'anello delle zone pericolose, oltre verso gli angoli.
func ring(x: float, z: float) -> float:
	return Vector2(x / (size.x * 0.5), z / (size.y * 0.5)).length() / 0.85


## Quota del plastico in (x, z): colline che crescono con l'anello, piatte attorno ai luoghi.
func height_at(x: float, z: float) -> float:
	var r := ring(x, z)
	var h := (_hills.get_noise_2d(x, z) * 0.5 + 0.5) * height * (0.25 + 0.9 * smoothstep(0.35, 0.8, r) + 1.6 * smoothstep(0.85, 1.2, r))
	for s in flat_spots:
		h = lerpf(0.2, h, smoothstep(flat_radius * 0.6, flat_radius, Vector2(x - s.x, z - s.z).length()))
	return h


## Pini e rocce fuori dai luoghi, dove la maschera del suolo li suggerisce; altrove niente.
func _decorate() -> void:
	if not (pine and dead_pine and rock and ground):
		return
	_image = (ground.get_shader_parameter(&"mask_map") as Texture2D).get_image()
	if _image.is_compressed():
		_image.decompress()
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	var placed := 0
	var tries := 0
	while placed < decor_count and tries < decor_count * 20:
		tries += 1
		var x := rng.randf_range(-size.x * 0.47, size.x * 0.47)
		var z := rng.randf_range(-size.y * 0.47, size.y * 0.47)
		var clear := true
		for s in flat_spots:
			if Vector2(x - s.x, z - s.z).length() < flat_radius + 1.5:
				clear = false
		if not clear:
			continue
		var scene := _decor_at(x, z, rng)
		if not scene:
			continue
		var scale := rng.randf_range(0.3, 0.42)
		if scene == rock:
			scale = rng.randf_range(0.4, 0.7)
		var node: Node3D = scene.instantiate()
		node.position = Vector3(x, height_at(x, z) - 0.05, z)
		node.rotation.y = rng.randf() * TAU
		node.scale = Vector3.ONE * scale
		add_child(node)
		placed += 1


## Cosa mettere in (x, z) secondo la maschera (R terra, G sottobosco, B roccia, A neve): sottobosco → pino, brina →
## pino secco, roccia → masso; sul prato qua e là un pino o un sasso, radi.
func _decor_at(x: float, z: float, rng: RandomNumberGenerator) -> PackedScene:
	var uv := _uv(Vector3(x, 0, z))
	var m := _image.get_pixel(int(uv.x * (_image.get_width() - 1)), int(uv.y * (_image.get_height() - 1)))
	if m.g > 0.5:
		return pine if rng.randf() < 0.7 else null
	if m.a > 0.3 and m.a < 0.9 and ring(x, z) < 1.05:
		return dead_pine if rng.randf() < 0.25 else null
	if m.b > 0.4:
		return rock if rng.randf() < 0.5 else null
	if m.a < 0.1 and rng.randf() < 0.04:
		return pine if rng.randf() < 0.6 else rock
	return null
