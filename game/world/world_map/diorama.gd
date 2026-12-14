extends MeshInstance3D
## Plastico della mappa del mondo (segnaposto, finché non c'è un modello vero): una tavola di terreno costruita dal
## rumore, ad anelli attorno alla base (al centro): prati vicino, terra e roccia a metà (zone impegnative), neve e
## roccia scura con colline più alte ai bordi (zone pericolose); piatta dove stanno i luoghi; bordo di legno scuro tutto
## attorno come un plastico. Colori nei vertici, un solo materiale, nessuna texture. Sopra, pini e rocce sparsi a caso
## (`decor`), che cambiano con l'anello, perché tra un luogo e l'altro non resti una tavola spoglia.

@export var size := Vector2(80, 64)
@export var step := 0.8
@export var height := 1.6
@export var flat_spots: Array[Vector3] = []   ## dove stanno i luoghi (XZ; la Y non conta): terreno piatto attorno
@export var flat_radius := 4.0
@export var noise_seed := 7
@export var decor_count := 90
@export var pine: PackedScene
@export var dead_pine: PackedScene
@export var rock: PackedScene

const SNOW := Color(0.9, 0.92, 0.95)
const DARK_ROCK := Color(0.26, 0.26, 0.28)
const GRASS := Color(0.4, 0.5, 0.29)
const DIRT := Color(0.47, 0.4, 0.3)
const ROCK := Color(0.42, 0.43, 0.45)
const WOOD := Color(0.2, 0.14, 0.1)
const SKIRT := 1.2   ## spessore della tavola sotto lo zero

var _hills := FastNoiseLite.new()
var _patch := FastNoiseLite.new()


func _ready() -> void:
	_build()
	_decorate()


func _build() -> void:
	_hills.seed = noise_seed
	_hills.frequency = 0.07
	_hills.fractal_octaves = 4
	_patch.seed = noise_seed + 1
	_patch.frequency = 0.12
	var nx := int(size.x / step)
	var nz := int(size.y / step)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	var cols: Array[Color] = []
	for iz in nz + 1:
		for ix in nx + 1:
			var x := -size.x * 0.5 + ix * step
			var z := -size.y * 0.5 + iz * step
			var h := height_at(x, z)
			pts.append(Vector3(x, h, z))
			cols.append(_color(x, z, h))
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			for i in [a, b, c, b, d, c]:
				st.set_color(cols[i])
				st.add_vertex(pts[i])
	# Bordo di legno: una fascia verticale da ogni lato, dal terreno fin sotto la tavola.
	var sides := [[0, 1, nx + 1], [nz * (nx + 1), 1, nx + 1], [0, nx + 1, nz + 1], [nx, nx + 1, nz + 1]]
	for side in sides:
		for k in side[2] - 1:
			var p0: Vector3 = pts[side[0] + k * side[1]]
			var p1: Vector3 = pts[side[0] + (k + 1) * side[1]]
			var q0 := Vector3(p0.x, -SKIRT, p0.z)
			var q1 := Vector3(p1.x, -SKIRT, p1.z)
			for v in [p0, q0, p1, p1, q0, q1]:
				st.set_color(WOOD)
				st.add_vertex(v)
	st.generate_normals()
	var mesh_out := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true   # i colori qui sopra sono scritti come si vedono
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # le fasce del bordo hanno versi diversi
	mesh_out.surface_set_material(0, mat)
	mesh = mesh_out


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


func _color(x: float, z: float, h: float) -> Color:
	var p := _patch.get_noise_2d(x, z)
	var r := ring(x, z) + p * 0.12
	var ground := GRASS.lerp(DIRT, smoothstep(0.15, 0.45, p))
	ground = ground.lerp(DIRT.lerp(ROCK, 0.4), smoothstep(0.45, 0.72, r) * 0.85)  # anello arancione: terra e roccia
	ground = ground.lerp(DARK_ROCK, smoothstep(0.85, 1.05, r))                     # anello rosso: roccia scura
	var snow := smoothstep(1.02, 1.3, r) * smoothstep(0.8, 1.6, h + p * 0.6)      # neve solo sulle creste oltre le rosse
	return ground.lerp(SNOW, snow)


## Pini e rocce sparsi fuori dai luoghi: pini vivi vicino alla base, più secchi e rocce verso i bordi.
func _decorate() -> void:
	if not (pine and dead_pine and rock):
		return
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
		var r := ring(x, z)
		var roll := rng.randf()
		var scene: PackedScene
		var scale := 0.0
		if roll < 0.25 + 0.35 * smoothstep(0.4, 1.1, r):   # più rocce verso i bordi
			scene = rock
			scale = rng.randf_range(0.35, 0.55) * (1.0 + 0.6 * smoothstep(0.8, 1.1, r))
		elif rng.randf() < smoothstep(0.55, 1.05, r):        # più pini secchi verso i bordi
			scene = dead_pine
			scale = rng.randf_range(0.22, 0.3)
		else:
			scene = pine
			scale = rng.randf_range(0.22, 0.32)
		var node: Node3D = scene.instantiate()
		node.position = Vector3(x, height_at(x, z) - 0.05, z)
		node.rotation.y = rng.randf() * TAU
		node.scale = Vector3.ONE * scale
		add_child(node)
		placed += 1
