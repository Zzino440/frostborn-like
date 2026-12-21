extends Node3D
## Revisione di un modello 3D candidato, nelle condizioni del gioco (renderer Mobile, luce, scala).
## Il candidato è sempre res://playground/model_review/candidate.glb (fuori da git): lo copia la skill del 3D.
## Tasti: Tab = camera libera / camera di gioco · F = wireframe · trascina = ruota · rotella = zoom.
## Modelli animati: N / P = clip successiva / precedente (in loop), Spazio = pausa. Le clip cotte a parte
## (`candidate_*.tres` accanto al candidato, es. il morso del lupo) si aggiungono alla lista.
## Screenshot da riga di comando (poi esce): `-- --shot=<png> [--clip=<nome>] [--time=<s>]`.

const CANDIDATE := "res://playground/model_review/candidate.glb"

@onready var _orbit: Camera3D = $OrbitCamera
@onready var _game: Camera3D = $GameCamera
@onready var _info: Label = $Info/Label

var _center := Vector3.ZERO
var _yaw := 0.6
var _pitch := 0.35
var _dist := 2.5
var _stats := ""
var _player: AnimationPlayer
var _clips: PackedStringArray = []
var _clip := 0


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
	_setup_clips(model)
	_update_info()
	var shot := _arg("shot")
	if shot != "":
		_shot(shot)


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


func _setup_clips(model: Node) -> void:
	var extra := AnimationLibrary.new()
	for f in DirAccess.get_files_at("res://playground/model_review/"):
		if f.begins_with("candidate_") and f.ends_with(".tres"):
			extra.add_animation(f.get_basename().trim_prefix("candidate_"), load("res://playground/model_review/" + f))
	var found := model.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		if extra.get_animation_list().is_empty():
			return
		# Modello riggato senza clip (es. retarget sul profilo umanoide): le clip `candidate_*.tres` dei pacchetti
		# girano su `%GeneralSkeleton` dal nodo radice del modello.
		_player = AnimationPlayer.new()
		model.add_child(_player)
		_player.root_node = _player.get_path_to(model)
	else:
		_player = found[0]
	_player.add_animation_library("extra", extra)
	for n in _player.get_animation_list():
		_player.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_clips.append(n)
	_play(0)


func _play(i: int) -> void:
	if _clips.is_empty():
		return
	_clip = wrapi(i, 0, _clips.size())
	_player.play(_clips[_clip])
	_update_info()


func _shot(path: String) -> void:
	if _player:
		var name := _arg("clip")
		if name != "":
			_player.play(name)
		_player.seek(float(_arg("time")) if _arg("time") != "" else 0.0, true)
		_player.pause()
	_orbit.make_current()
	_yaw = -PI / 2.0  # di fianco, dal lato opposto alla capsula di 1,8 m
	_pitch = 0.15
	_dist *= 1.3
	_process(0.0)
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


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
		elif _player and event.keycode in [KEY_N, KEY_P]:
			_play(_clip + (1 if event.keycode == KEY_N else -1))
		elif _player and event.keycode == KEY_SPACE:
			if _player.is_playing():
				_player.pause()
			else:
				_player.play()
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
		var xf := mi.global_transform
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if mi.skin and sk:
			# mesh con scheletro: i vertici a riposo vanno dove li porta la prima osso dello skin, non dove sta il nodo
			var bone := sk.find_bone(mi.skin.get_bind_name(0)) if mi.skin.get_bind_name(0) != "" \
				else mi.skin.get_bind_bone(0)
			xf = sk.global_transform * sk.get_bone_global_rest(bone) * mi.skin.get_bind_pose(0)
		var b := xf * mi.get_aabb()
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
	var anim := ("\nClip %d/%d: %s · N / P = cambia, Spazio = pausa" % [_clip + 1, _clips.size(), _clips[_clip]]) \
		if not _clips.is_empty() else ""
	_info.text = "%s%s\n\nVista: %s\nTab = cambia camera · F = wireframe · F3 = prestazioni" % [_stats, anim, cam]
