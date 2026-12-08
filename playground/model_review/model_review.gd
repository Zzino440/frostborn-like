extends Node3D
## Revisione di un modello 3D candidato, nelle condizioni del gioco (renderer Mobile, luce, scala).
## Il candidato è sempre res://playground/model_review/candidate.glb (fuori da git): lo copia la skill del 3D.
## Tasti: Tab = camera libera / camera di gioco · F = wireframe · trascina = ruota · rotella = zoom.

const CANDIDATE := "res://playground/model_review/candidate.glb"

@onready var _orbit: Camera3D = $OrbitCamera
@onready var _game: Camera3D = $GameCamera
@onready var _info: Label = $Info/Label

var _center := Vector3.ZERO
var _yaw := 0.6
var _pitch := 0.35
var _dist := 2.5
var _stats := ""


func _ready() -> void:
	RenderingServer.set_debug_generate_wireframes(true)
	if not ResourceLoader.exists(CANDIDATE):
		_stats = "Manca candidate.glb in playground/model_review/"
		_update_info()
		return
	var model: Node3D = load(CANDIDATE).instantiate()
	add_child(model)
	var box := _bounds(model)
	# Appoggia il modello a terra, centrato nell'origine.
	model.position += Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	_center = Vector3(0.0, box.size.y / 2.0, 0.0)
	_dist = maxf(box.size.length() * 1.6, 1.0)
	_stats = _describe(model, box)
	print("MODEL_REVIEW ", _stats.replace("\n", " | "))
	_game.focus = Vector3.ZERO
	_game.distance = 14.0
	_update_info()


func _process(_delta: float) -> void:
	var dir := Vector3(cos(_pitch) * sin(_yaw), sin(_pitch), cos(_pitch) * cos(_yaw))
	_orbit.global_position = _center + dir * _dist
	_orbit.look_at(_center)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			(_game if _orbit.current else _orbit).make_current()
			_update_info()
		elif event.keycode == KEY_F:
			var vp := get_viewport()
			vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED if vp.debug_draw == Viewport.DEBUG_DRAW_WIREFRAME \
				else Viewport.DEBUG_DRAW_WIREFRAME
	if not _orbit.current:
		return  # la camera di gioco gestisce da sola trascinamento e zoom
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw -= event.relative.x * 0.01
		_pitch = clampf(_pitch + event.relative.y * 0.01, -1.4, 1.4)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist *= 0.9
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist *= 1.1


func _bounds(root: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _describe(root: Node, box: AABB) -> String:
	var tris := 0
	var texs := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh
		for s in mesh.get_surface_count():
			var idx: PackedInt32Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3 if idx.size() > 0 else mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size() / 3
			var mat := mi.get_active_material(s)
			if mat is BaseMaterial3D:
				for t: Texture2D in [mat.albedo_texture, mat.normal_texture, mat.roughness_texture, mat.metallic_texture, mat.ao_texture]:
					if t:
						texs["%dx%d" % [t.get_width(), t.get_height()]] = true
	var mb := FileAccess.open(CANDIDATE, FileAccess.READ).get_length() / 1048576.0
	return "Triangoli: %d\nDimensioni: %.2f x %.2f x %.2f m (L x A x P)\nTexture: %s\nFile: %.1f MB" % [
		tris, box.size.x, box.size.y, box.size.z, ", ".join(texs.keys()), mb]


func _update_info() -> void:
	var cam := "camera di gioco (55°, come in game)" if _game.current else "camera libera"
	_info.text = "%s\n\nVista: %s\nTab = cambia camera · F = wireframe · F3 = prestazioni" % [_stats, cam]
