class_name Telegraph
extends MeshInstance3D
## Avviso a terra di un colpo pericoloso: la terra si crepa in un cerchio, una linea o un cono, e le crepe si aprono e si accendono dal
## punto del colpo fino al bordo, dove arrivano nell'istante del colpo.
## Regola (docs/dungeon.md → «I re»): ogni colpo che si può evitare solo muovendosi si annuncia almeno 0,7 s prima.
##   var warning := Telegraph.circle(map, at, 3.0, 0.9)                 # attorno a un punto
##   var warning := Telegraph.line(map, from, direction, 9.0, 1.6, 0.8)  # striscia: carica, ghiaccio
##   var warning := Telegraph.cone(map, from, direction, 5.0, 70.0, 0.9) # ventaglio: fiammata
##   await warning.landed ; if warning.covers(player.global_position): …
## Si piega sul terreno (Terrain3D) quando c'è; al chiuso è piatto. Se chi colpisce muore prima: `cancel()`.
## Un colpo che lascia il segno (braci, ghiaccio): `keep(secondi)` all'istante del colpo, la forma resta e si vede che brucia.

signal landed                          ## l'istante del colpo

static var _warned_at := -1000

enum Shape { CIRCLE, LINE, CONE }

const LIFT := 0.05
const STEP := 0.75                     ## metri fra un vertice e l'altro della griglia piegata sul terreno
const FADE := 0.18                     ## secondi per sparire dopo il colpo, quasi tutto nei primi 0,05: sotto c'è quello che ha fatto il colpo
const DANGER := Color(0.95, 0.42, 0.28)
const FIRE := Color(1.0, 0.8, 0.52)    ## le crepe che si stanno aprendo: brace…
const ICE := Color(0.9, 0.98, 1.0)     ## …o ghiaccio, per chi ha il gelo
const CRACKS := preload("res://assets/environment/ground/ground_cracks_v01.png")
const MARGIN := 0.14                   ## metri di disegno in più attorno: il bordo rotto sta appena fuori da quello vero (shader: RAGGED)
const WARNING := preload("res://assets/third_party/freesound/fight/warning.ogg")
const WARNING_PAUSE := 350             ## millisecondi: avvisi che partono insieme fanno un suono solo
const FROST := Color(0.56, 0.84, 0.96)

var _shape := Shape.CIRCLE
var _size := Vector2.ONE               ## larghezza e lunghezza
var _half_arc := PI
var _seconds := 1.0
var _time := 0.0
var _keep := 0.0                       ## secondi in cui resta dopo il colpo
var _fading: Tween
var _material := ShaderMaterial.new()


static func circle(parent: Node, at: Vector3, radius: float, seconds: float, color := DANGER) -> Telegraph:
	return _make(parent, Shape.CIRCLE, at, Vector3.BACK, Vector2.ONE * radius * 2.0, TAU, seconds, color)


## Striscia larga `width` che parte da `from` e arriva a `length` metri lungo `direction`. `silent`: ad avvisare è già il
## suono della mossa (l'arco che si tende).
static func line(parent: Node, from: Vector3, direction: Vector3, length: float, width: float, seconds: float, color := DANGER, silent := false) -> Telegraph:
	return _make(parent, Shape.LINE, from, direction, Vector2(width, length), 0.0, seconds, color, silent)


static func cone(parent: Node, from: Vector3, direction: Vector3, reach: float, arc_deg: float, seconds: float, color := DANGER) -> Telegraph:
	return _make(parent, Shape.CONE, from, direction, Vector2.ONE * reach * 2.0, deg_to_rad(arc_deg), seconds, color)


static func _make(parent: Node, shape: Shape, at: Vector3, direction: Vector3, size: Vector2, arc: float, seconds: float, color: Color, silent := false) -> Telegraph:
	var me := Telegraph.new()
	me._shape = shape
	me._size = size
	me._half_arc = arc * 0.5
	me._seconds = maxf(seconds, 0.05)
	me._material.shader = preload("res://game/systems/combat/telegraph.gdshader")
	me._material.set_shader_parameter(&"shape", shape)
	me._material.set_shader_parameter(&"size", size)
	me._material.set_shader_parameter(&"half_arc", me._half_arc)
	me._material.set_shader_parameter(&"color", color)
	me._material.set_shader_parameter(&"hot", ICE if color.b > color.r else FIRE)
	me._material.set_shader_parameter(&"cracks", CRACKS)
	me._material.set_shader_parameter(&"patch", Vector2(randf(), randf()))
	me._material.set_shader_parameter(&"fade", 1.0)   # dato qui: il tween di `_vanish` parte da un valore che c'è
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(me)
	direction.y = 0.0
	me.global_transform = Transform3D(Basis(Vector3.UP, atan2(direction.x, direction.z)), at)
	me._lay()
	if not silent and Time.get_ticks_msec() - _warned_at >= WARNING_PAUSE:
		_warned_at = Time.get_ticks_msec()
		var sound := AudioStreamPlayer3D.new()
		sound.stream = WARNING
		sound.bus = &"SFX"
		sound.volume_db = -4.0
		sound.unit_size = 8.0
		me.add_child(sound)
		sound.play()
	return me


## Il corpo in `point` sta dentro la forma? (Stessa forma del disegno: chi si vede fuori è fuori.)
func covers(point: Vector3) -> bool:
	var p := global_transform.affine_inverse() * point
	if _shape == Shape.LINE:
		return absf(p.x) <= _size.x * 0.5 and p.z >= 0.0 and p.z <= _size.y
	if Vector2(p.x, p.z).length() > _size.x * 0.5:
		return false
	return _shape == Shape.CIRCLE or absf(atan2(p.x, p.z)) <= _half_arc


## La forma resta a terra altri `seconds` dopo il colpo, poi sfuma: chi ci sta dentro lo dice sempre `covers`.
func keep(seconds: float) -> void:
	if _fading:
		_fading.kill()                     # il colpo è già arrivato in questo passo: stava sfumando
		_material.set_shader_parameter(&"fade", 1.0)
	_keep = seconds
	_time = 0.0
	_material.set_shader_parameter(&"stays", 1.0)
	_material.set_shader_parameter(&"progress", 1.0)
	set_process(true)


## Chi stava per colpire è morto o fermo: l'avviso sparisce senza colpo.
func cancel() -> void:
	set_process(false)
	_vanish()


func _process(delta: float) -> void:
	_time += delta
	if _keep > 0.0:
		if _time >= _keep:
			set_process(false)
			_vanish()
		return
	_material.set_shader_parameter(&"progress", minf(_time / _seconds, 1.0))
	if _time >= _seconds:
		set_process(false)
		landed.emit()
		_vanish()


func _vanish() -> void:
	_fading = create_tween()
	_fading.tween_property(_material, ^"shader_parameter/fade", 0.0, FADE).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_fading.tween_callback(queue_free)


## Griglia piegata sul terreno: ogni vertice prende l'altezza che ha sotto.
func _lay() -> void:
	var plane := PlaneMesh.new()
	var area := _size
	if _shape == Shape.CONE and _half_arc < PI * 0.5:      # solo dove si apre: dietro non c'è niente da disegnare
		area = Vector2(_size.x * sin(_half_arc), _size.y * 0.5)
		plane.center_offset.z = area.y * 0.5
	elif _shape == Shape.LINE:
		plane.center_offset.z = area.y * 0.5
	plane.size = area + Vector2.ONE * MARGIN * 2.0
	plane.subdivide_width = ceili(area.x / STEP) - 1
	plane.subdivide_depth = ceili(area.y / STEP) - 1
	var arrays := plane.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var map := get_tree().get_first_node_in_group(&"game_map")
	var terrain: Terrain3D = map.terrain if map else null
	for i in points.size():
		var y := LIFT
		if terrain:
			var world := global_transform * points[i]
			var ground := Ground.height(terrain.data, world)
			if not is_nan(ground):
				y += ground - global_position.y
		points[i].y = y
	arrays[Mesh.ARRAY_VERTEX] = points
	var laid := ArrayMesh.new()
	laid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	laid.surface_set_material(0, _material)
	mesh = laid
