class_name Deposit
extends ResourceNode
## Giacimento (rock.tscn e varianti): la stessa roccia per ogni minerale, cosa contiene lo dice `deposit` (data/deposits/).
## Quando compare ogni roccia diventa diversa (rotazione, scala, tinta, punti occupati), sempre uguale
## nello stesso posto (il caso parte dalla posizione). Su ogni punto `Ore` occupato spunta un gruppo di cristalli
## (`deposit.ore_model`, un MultiMesh figlio della mesh), affondato nella pietra, con attorno 2–3 gruppetti piccoli
## (`ore_small_model`, secondo MultiMesh) e un alone dipinto dallo shader della pietra. A ogni colpo sparisce un gruppo
## con i suoi gruppetti. docs/gameplay.md → "Rocce = giacimenti".

const CLUSTER_SCALE := 1.0                  ## gruppo (lato lungo 0,5 m nel .glb) rispetto alla roccia
const CLUSTER_SINK := 0.09                  ## quanto scende nella pietra, in metri del .glb (la base di pietra sparisce)
const SMALL_SCALE := Vector2(0.3, 0.45)     ## gruppetti attorno ai grandi (punti Ore_NN_a/b/c), rispetto al gruppo grande

@export var deposit: DepositData

var land_tint := Color.WHITE                ## roccia della terra in cui sta (ZoneProps.rock_tint)
var _points: Array[Node3D] = []             ## Ore_01…04
var _smalls := {}                           ## punto grande → i suoi Ore_NN_a/b/c
var _run: Array[int] = []                   ## indici dei punti con il gruppo, consecutivi
var _clusters: MultiMeshInstance3D
var _small_clusters: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()
var _tint := Vector3.ONE


func _ready() -> void:
	drop = deposit.drop
	drop_per_hit = deposit.drop_per_hit
	extra_drop = deposit.extra_drop
	extra_per_hit = deposit.extra_per_hit
	hits = deposit.hits
	tier = deposit.tier
	if deposit.map_icon:
		($MapMarker as MapMarker).icon = deposit.map_icon
	_rng.seed = hash(global_position.snapped(Vector3(0.01, 0.01, 0.01)))

	var model := $Model as Node3D           # solo il modello: la collisione (cilindro) resta com'è
	model.rotate_y(_rng.randf() * TAU)
	model.scale *= _rng.randf_range(0.97, 1.03)  # misure omogenee: la variazione vera è quella della mappa (0,9–1,1)
	var boulder := model.get_node("Boulder") as MeshInstance3D
	for c in boulder.get_children():
		if c.name.begins_with("Ore_") and c.name.length() == 6:
			_points.append(c)
	_points.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.name < b.name)
	for p in _points:
		_smalls[p] = boulder.get_children().filter(func(c: Node) -> bool: return c.name.begins_with(p.name + "_"))

	var mat := deposit.rock_material
	mat.set_shader_parameter("ore_points", PackedVector3Array(_points.map(func(p: Node3D) -> Vector3: return p.position)))
	boulder.material_override = mat
	var shade := _rng.randf_range(0.88, 1.08)
	var warm := _rng.randf_range(-0.03, 0.03)
	_tint = Vector3(shade * (1.0 + warm) * land_tint.r, shade * land_tint.g, shade * (1.0 - warm) * land_tint.b)
	boulder.set_instance_shader_parameter("tint", _tint)

	if deposit.ore_model == null or _points.is_empty():
		return
	var n := mini(_rng.randi_range(deposit.ore_min, deposit.ore_max), _points.size())
	var start := _rng.randi_range(0, _points.size() - n)
	var mask := 0
	for i in range(start, start + n):
		_run.append(i)
		mask |= 1 << i
	boulder.set_instance_shader_parameter("halo_mask", mask)  # la pietra resta macchiata anche dopo i colpi
	_clusters = _multimesh(boulder, _cluster_mesh(deposit.ore_model))
	if deposit.ore_small_model:
		_small_clusters = _multimesh(boulder, _cluster_mesh(deposit.ore_small_model))
		_small_clusters.material_override = _clusters.multimesh.mesh.surface_get_material(0)  # stessa texture del grande
	if deposit.ore_material:
		_clusters.material_override = deposit.ore_material
		if _small_clusters:
			_small_clusters.material_override = deposit.ore_material
	_build()


func hit(from := Vector3.ZERO) -> int:
	var got := super.hit(from)
	if got > 0 and not _run.is_empty():  # anche all'ultimo colpo: la roccia sparisce, le schegge dei gruppi rimasti partono
		for i in _lose_clusters():
			_ore_fx(_points[i])
		_build()
	return got


## Già colpita: senza i gruppi che quei colpi avevano tolto.
func restore_hits(left: int) -> void:
	for i in hits - clampi(left, 1, hits):   # uno alla volta, come quando li ha presi
		hits -= 1
		_lose_clusters()
	if _clusters:
		_build()


## Toglie i gruppi che se ne vanno col colpo appena contato (una parte; l'ultimo colpo il resto): restituisce i loro punti.
func _lose_clusters() -> Array[int]:
	var keep := _run.size() - ceili(float(_run.size()) / float(hits + 1))
	var lost := _run.slice(keep)
	_run.resize(keep)
	return lost


## Schegge del minerale dal punto del gruppo che sparisce, verso fuori dalla roccia (-z della scena = asse del punto).
## Va nel genitore come hit_fx: resta anche quando la roccia sparisce all'ultimo colpo.
func _ore_fx(p: Node3D) -> void:
	if deposit.ore_fx == null:
		return
	var fx := deposit.ore_fx.instantiate() as Node3D
	if deposit.ore_fx_colors:
		var shards := fx.get_node("Shards") as CPUParticles3D
		shards.color_initial_ramp = deposit.ore_fx_colors
		(fx.get_node("Glints") as CPUParticles3D).color = deposit.ore_fx_colors.sample(1.0)
	var out := p.global_basis.y.normalized()
	var up := Vector3.UP if absf(out.y) < 0.99 else Vector3.BACK
	var parent := get_parent() as Node3D
	fx.transform = parent.global_transform.affine_inverse() * Transform3D(Basis.looking_at(out, up), p.global_position)
	parent.add_child(fx)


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
	parent.add_child(inst)
	return inst


func _cluster_mesh(scene: PackedScene) -> Mesh:
	var root := scene.instantiate()
	var mesh := (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	root.free()
	return mesh


## Ricostruisce i gruppi dei punti in `_run` (stesso seme: quelli rimasti non cambiano).
## L'ore_mask dello shader resta 0: niente minerale dipinto nelle cavità (la roccia v03 non ne ha), solo l'alone.
func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _rng.seed
	var big: Array[Transform3D] = []
	var small: Array[Transform3D] = []
	for i in _run:
		var p := _points[i]
		big.append(_place(p, CLUSTER_SCALE * rng.randf_range(0.85, 1.15), rng))
		for s: Node3D in _smalls[p]:
			small.append(_place(s, CLUSTER_SCALE * rng.randf_range(SMALL_SCALE.x, SMALL_SCALE.y), rng))
	_fill(_clusters.multimesh, big)
	if _small_clusters:
		_fill(_small_clusters.multimesh, small)


## Gruppo sul punto: girato a caso attorno al suo asse, affondato nella pietra.
func _place(p: Node3D, size: float, rng: RandomNumberGenerator) -> Transform3D:
	var up := p.transform.basis.y.normalized()
	var b := p.transform.basis.orthonormalized().rotated(up, rng.randf() * TAU).scaled(Vector3.ONE * size)
	return Transform3D(b, p.position - up * CLUSTER_SINK * size)


func _fill(mm: MultiMesh, xforms: Array[Transform3D]) -> void:
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
