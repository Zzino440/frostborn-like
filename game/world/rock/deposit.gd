class_name Deposit
extends ResourceNode
## Giacimento (rock.tscn e varianti): la stessa roccia per ogni minerale, cosa contiene lo dice `deposit` (data/deposits/).
## Quando compare ogni roccia diventa diversa (rotazione, scala ±15 %, tinta, punti occupati), sempre uguale
## nello stesso posto (il caso parte dalla posizione). La vena è dipinta dallo shader della pietra
## nelle cavità e nel solco; i cristalli stanno in due MultiMesh figli della mesh: un gruppetto in ogni punto `Ore` occupato
## e schegge nel solco tra due punti occupati vicini. A ogni colpo sparisce il minerale in fondo alla fila. docs/gameplay.md → "Rocce = giacimenti".

const LUMP_MESH := preload("res://assets/environment/rocks/ore/rock_ore_lump_base_model_v02.obj")
const VEIN_MESH := preload("res://assets/environment/rocks/ore/rock_ore_vein_base_model_v02.obj")
const VEIN_STEP := 0.07                     ## un pezzetto ogni 7 cm di solco

@export var deposit: DepositData

var _points: Array[Node3D] = []             ## Ore_01…08 in ordine lungo la vena
var _run: Array[int] = []                   ## indici dei punti con il grumo, consecutivi
var _lumps: MultiMeshInstance3D
var _veins: MultiMeshInstance3D
var _boulder: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _tint := Vector3.ONE


func _ready() -> void:
	drop = deposit.drop
	drop_per_hit = deposit.drop_per_hit
	extra_drop = deposit.extra_drop
	extra_per_hit = deposit.extra_per_hit
	hits = deposit.hits
	if deposit.map_icon:
		($MapMarker as MapMarker).icon = deposit.map_icon
	_rng.seed = hash(global_position.snapped(Vector3(0.01, 0.01, 0.01)))

	var model := $Model as Node3D           # solo il modello: la collisione (cilindro) resta com'è
	model.rotate_y(_rng.randf() * TAU)
	model.scale *= _rng.randf_range(0.97, 1.03)  # misure omogenee: la variazione vera è quella della mappa (0,9–1,1)
	var boulder := model.get_node("Boulder") as MeshInstance3D
	for c in boulder.get_children():
		if c.name.begins_with("Ore_"):
			_points.append(c)
	_points.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.name < b.name)

	var mat := deposit.rock_material
	mat.set_shader_parameter("ore_points", PackedVector3Array(_points.map(func(p: Node3D) -> Vector3: return p.position)))
	boulder.material_override = mat
	var shade := _rng.randf_range(0.88, 1.08)
	var warm := _rng.randf_range(-0.03, 0.03)
	_tint = Vector3(shade * (1.0 + warm), shade, shade * (1.0 - warm))
	boulder.set_instance_shader_parameter("tint", _tint)

	if deposit.ore_material == null or _points.is_empty():
		return
	var n := mini(_rng.randi_range(deposit.ore_min, deposit.ore_max), _points.size())
	var start := _rng.randi_range(0, _points.size() - n)
	var mask := 0
	for i in range(start, start + n):
		_run.append(i)
		mask |= 1 << i
	boulder.set_instance_shader_parameter("halo_mask", mask)  # la pietra resta macchiata anche dopo i colpi
	_boulder = boulder
	_lumps = _multimesh(boulder, LUMP_MESH)
	_veins = _multimesh(boulder, VEIN_MESH)
	_build()


func hit(from := Vector3.ZERO) -> int:
	var got := super.hit(from)
	if got > 0 and hits > 0 and not _run.is_empty():
		var take := ceili(float(_run.size()) / float(hits + 1))  # sparisce una parte, l'ultimo colpo toglie il resto
		_run.resize(_run.size() - take)
		_build()
	return got


## Il moncone (rock_stump.tscn) prende rotazione, scala, pietra e tinta di questa roccia; niente minerale né alone.
func _place_stump(s: Node3D) -> void:
	super._place_stump(s)
	var model := s.get_node("Model") as Node3D
	model.transform = ($Model as Node3D).transform
	var mesh := model.get_node("Boulder") as MeshInstance3D
	mesh.material_override = deposit.rock_material
	mesh.set_instance_shader_parameter("tint", _tint)


func _multimesh(parent: Node3D, mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = deposit.ore_material
	parent.add_child(inst)
	return inst


## Ricostruisce i cristalli dei punti in `_run` (stesso seme: quelli rimasti non cambiano forma)
## e il minerale dipinto nelle cavità (ore_mask dello shader della pietra).
func _build() -> void:
	var mask := 0
	for i in _run:
		mask |= 1 << i
	_boulder.set_instance_shader_parameter("ore_mask", mask)
	var rng := RandomNumberGenerator.new()
	rng.seed = _rng.seed
	var lumps: Array[Transform3D] = []
	var veins: Array[Transform3D] = []
	for k in _run.size():
		var p := _points[_run[k]]
		var b := p.transform.basis.rotated(p.transform.basis.y.normalized(), rng.randf_range(-0.2, 0.2))
		lumps.append(Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.9, 1.1)), p.position))
		if k + 1 < _run.size():
			var q := _points[_run[k + 1]]
			var steps := maxi(1, int(p.position.distance_to(q.position) / VEIN_STEP))
			for s in range(1, steps):
				var t := float(s) / steps
				var x := (q.position - p.position).normalized()
				var up := p.transform.basis.y.normalized().lerp(q.transform.basis.y.normalized(), t)
				var z := x.cross(up).normalized()
				var vb := Basis(x, z.cross(x), z).scaled(Vector3.ONE * rng.randf_range(0.85, 1.15))
				veins.append(Transform3D(vb, p.position.lerp(q.position, t)))
	_fill(_lumps.multimesh, lumps)
	_fill(_veins.multimesh, veins)


func _fill(mm: MultiMesh, xforms: Array[Transform3D]) -> void:
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
