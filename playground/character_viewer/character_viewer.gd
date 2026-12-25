extends Node3D
## Viewer del personaggio: si guarda il PG da vicino, lo si veste e lo si anima a richiesta, per controllare
## outfit, oggetti in mano e animazioni. Usa il CharacterModel del gioco: quello che si vede qui è quello del gioco.
## Vestiti, oggetti e clip si trovano da soli (cartelle in WEAR_DIRS, HELD_DIRS, CLIP_DIRS): niente da aggiungere a mano.
##
## Camera: trascina = ruota · tasto destro/centrale = sposta · rotella = zoom · pulsanti Vista = inquadrature pronte.
## Tasti: Spazio = play/pausa · ←/→ = un fotogramma · F = wireframe · B = scheletro · H = nasconde il pannello.
##
## Animazione, due modi:
## - "Gioco": l'AnimationTree del CharacterModel (fermo/camminata/corsa con lo slider, pulsante Colpo dell'oggetto in mano).
## - una clip: un AnimationPlayer a parte sullo stesso corpo, con pausa, scorrimento e loop; l'AnimationTree resta spento.
## La velocità vale per entrambi (Engine.time_scale).
##
## Screenshot da riga di comando (per Claude), una striscia di viste in un PNG, poi esce:
##   Godot_console.exe --path <progetto> res://playground/character_viewer/character_viewer.tscn -- \
##     --shot=C:/percorso/out.png [--outfit=runekeeper] [--wear=wear_helmet_runekeeper,wear_coat_runekeeper] [--hold=tool_axe_base] \
##     [--clip=strike_mining] [--time=0.8] [--views=front,right,back,head] [--body=game|visible|hidden|bare] [--studio] [--ui]
## Viste: full, front, back, left, right, threequarter, head, head_front, head_side, head_back, head_game, head_game_back, torso, torso_back, hands, feet, game.

const WEAR_DIRS := ["res://data/items/wear/", "res://playground/model_review/candidate_wear/"]   ## in gioco, poi in prova (fuori da git)
const HELD_DIRS := ["res://data/items/tools/", "res://data/items/weapons/"]
## Clip approvate, poi candidate (fuori da git). I .glb devono essere importati come AnimationLibrary.
const CLIP_DIRS := ["res://assets/third_party/human_pack/", "res://assets/characters/human/body/",
	"res://game/player/", "res://playground/sandbox/anim_candidates/"]
const SLOT_NAMES := {
	ItemData.Slot.HEAD: "Testa", ItemData.Slot.CHEST: "Busto", ItemData.Slot.HANDS: "Mani",
	ItemData.Slot.LEGS: "Gambe", ItemData.Slot.FEET: "Piedi", ItemData.Slot.BACK: "Schiena",
}
## Inquadrature: [yaw, pitch, distanza, punto guardato]. Il punto è un'altezza in metri o le ossa da seguire
## (media delle loro posizioni, così testa e mani restano in quadro anche durante un colpo). Il PG guarda verso -Z: yaw PI = di fronte.
const VIEWS := {
	"full": [PI - 0.5, 0.15, 3.6, 0.95],
	"front": [PI, 0.1, 3.4, 0.95],
	"back": [0.0, 0.1, 3.4, 0.95],
	"left": [-PI / 2, 0.1, 3.4, 0.95],
	"right": [PI / 2, 0.1, 3.4, 0.95],
	"threequarter": [PI - 0.7, 0.2, 3.4, 0.95],
	"head": [PI - 0.4, 0.1, 0.9, "Head"],
	"head_front": [PI, 0.05, 0.75, "Head"],
	"head_side": [PI / 2, 0.05, 0.75, "Head"],
	"head_back": [0.0, 0.15, 0.75, "Head"],
	"head_game": [PI - 0.6, deg_to_rad(50.0), 2.2, "Head"],
	"head_game_back": [0.6, deg_to_rad(50.0), 2.2, "Head"],
	"torso": [PI - 0.4, 0.1, 1.6, "Chest"],
	"torso_back": [0.4, 0.1, 1.6, "Chest"],
	"hands": [PI - 0.6, 0.25, 1.2, "LeftHand,RightHand"],
	"feet": [PI - 0.5, 0.35, 1.2, "LeftFoot,RightFoot"],
	"hand_back": [-0.5, 0.15, 0.55, "LeftHand"],
	"hand_low": [-PI / 2 - 0.4, -0.7, 0.55, "LeftHand"],
	"hand_side": [PI / 2 + 0.4, 0.05, 0.7, "LeftHand"],
	"hand_front": [PI, 0.05, 0.7, "LeftHand"],
	"game": [0.0, deg_to_rad(55.0), 14.5, 1.0],
}
const VIEW_LABELS := {"full": "Intero", "front": "Fronte", "back": "Retro", "left": "Sinistra", "right": "Destra",
	"threequarter": "3/4", "head": "Testa", "head_front": "Testa davanti", "head_side": "Testa di lato", "head_back": "Testa dietro", "head_game": "Testa 50°", "head_game_back": "Testa 50° da dietro", "torso": "Busto", "torso_back": "Busto dietro", "hands": "Mani", "feet": "Piedi", "hand_back": "Mano dietro", "hand_low": "Mano sotto", "hand_side": "Mano di lato", "hand_front": "Mano davanti", "game": "Gioco 55°"}
const FRAME := 1.0 / 30.0

@onready var _model: CharacterModel = $CharacterModel
@onready var _camera: Camera3D = $Camera
@onready var _env: Environment = $Ambience/WorldEnvironment.environment

var _yaw := 0.0
var _pitch := 0.0
var _dist := 3.0
var _center := Vector3(0, 0.95, 0)

var _wear_items: Array[ItemData] = []
var _held_items: Array[ItemData] = []
var _worn: Dictionary[int, ItemData] = {}
var _held: ItemData
var _body_meshes: Array[MeshInstance3D] = []
var _body_mode := 0                     ## 0 = come nel gioco (hides), 1 = sempre visibile, 2 = nascosto, 3 = senza vestiti (da riga di comando)

var _player: AnimationPlayer
var _clips: Array[StringName] = []      ## nomi nella libreria "clips"; indice 0 dell'elenco = modo Gioco
var _scanning_candidates := false
var _candidates := {}                   ## clip prese da playground/ (non approvate): segnate nell'elenco
var _clip := &""                        ## clip in uso; vuota = modo Gioco
var _paused := false
var _speed := 1.0

var _skeleton_lines: MeshInstance3D
var _ui: Control
var _slot_options: Dictionary[int, OptionButton] = {}
var _held_option: OptionButton
var _clip_option: OptionButton
var _play_button: Button
var _loop: CheckBox
var _scrub: HSlider
var _move: HSlider
var _strike_button: Button
var _info: Label


func _ready() -> void:
	RenderingServer.set_debug_generate_wireframes(true)
	for mesh: MeshInstance3D in _model.model.find_children("*", "MeshInstance3D", true, false):
		if not _model._wear.values().any(func(worn: Array) -> bool: return mesh in worn):   # il panno alla vita è un capo: lo accende e spegne set_wear
			_body_meshes.append(mesh)
	_wear_items.assign(_load_items(WEAR_DIRS).filter(func(i: ItemData): return i.can_wear()))
	_held_items.assign(_load_items(HELD_DIRS).filter(func(i: ItemData): return i.can_hold()))
	_setup_player()
	_setup_skeleton_lines()
	_build_ui()
	_set_view("full")
	var args := _user_args()
	if args.has("shot"):
		_shot(args)


# --- Contenuti -------------------------------------------------------------------------------

func _files(dir: String, extensions: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in extensions:
			out.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(sub), extensions))
	return out


func _load_items(dirs: Array) -> Array[ItemData]:
	var items: Array[ItemData] = []
	for dir: String in dirs:
		for path in _files(dir, ["tres"]):
			var item := load(path) as ItemData
			if item:
				items.append(item)
	items.sort_custom(func(a: ItemData, b: ItemData): return String(a.id) < String(b.id))
	return items


## Tutte le clip trovate in una libreria "clips" di un AnimationPlayer sul corpo (stesse tracce dell'AnimationTree).
func _setup_player() -> void:
	var library := AnimationLibrary.new()
	for dir: String in CLIP_DIRS:
		_scanning_candidates = dir.begins_with("res://playground/")
		for path in _files(dir, ["tres", "res", "glb"]):
			var res := load(path)
			if res is Animation:
				_add_clip(library, path.get_file().get_basename(), res)
			elif res is AnimationLibrary:
				var names: PackedStringArray = res.get_animation_list()
				for clip_name in names:   # una clip sola: basta il nome del file
					var full := path.get_file().get_basename() + ("" if names.size() == 1 else "_" + clip_name)
					_add_clip(library, full, res.get_animation(clip_name))
	_player = AnimationPlayer.new()
	_player.active = false
	_model.add_child(_player)
	_player.root_node = _player.get_path_to(_model.model)
	_player.add_animation_library(&"clips", library)
	_player.animation_finished.connect(_on_clip_finished)


func _add_clip(library: AnimationLibrary, clip_name: String, clip: Animation) -> void:
	for bad in ["/", ":", ",", "["]:
		clip_name = clip_name.replace(bad, "_")
	if library.has_animation(clip_name):
		return
	library.add_animation(clip_name, _model.for_body(clip))  # come nel gioco: presa scalata per la mano del corpo
	if _scanning_candidates:
		_candidates[StringName(clip_name)] = true
	_clips.append(StringName(clip_name))


func _wear(slot: int, item: ItemData) -> void:
	if item:
		_worn[slot] = item
	else:
		_worn.erase(slot)
	_model.set_wear(slot, item)
	if _slot_options.has(slot):
		var option := _slot_options[slot]
		option.select(0 if not item else option.get_item_index(_wear_items.find(item) + 1))
	_apply_body_mode()


## Outfit completo: per ogni slot il capo il cui id finisce con "_<set>" (es. wear_tunic_base → set "base").
func _wear_set(set_name: String) -> void:
	for slot in SLOT_NAMES:
		var match_item: ItemData = null
		for item in _wear_items:
			if item.slot == slot and (set_name == "" or String(item.id).ends_with("_" + set_name)):
				match_item = item
				break
		_wear(slot, match_item if set_name != "" else null)


func _wear_sets() -> PackedStringArray:
	var sets := PackedStringArray()
	for item in _wear_items:
		var set_name := String(item.id).get_slice("_", String(item.id).get_slice_count("_") - 1)
		if not set_name in sets:
			sets.append(set_name)
	return sets


func _apply_body_mode() -> void:
	var hidden := {}
	var items := _worn.values()
	var underwear := _model.body.underwear   # sotto, quando lo slot è vuoto (CharacterModel.set_wear)
	if underwear and not _worn.has(underwear.slot):
		items.append(underwear)
	for item: ItemData in items:
		for region in item.hides:
			hidden[region] = true
	if hidden.has("upperarm") and hidden.has("hands"):   # come CharacterModel.set_wear
		hidden["forearm"] = true
	for mesh in _body_meshes:
		match _body_mode:
			0: mesh.visible = not ((mesh.name.begins_with("body_") and hidden.has(mesh.name.trim_prefix("body_")))
					or (mesh in _model.hair_meshes and hidden.has("hair")))
			1, 3: mesh.visible = true
			2: mesh.visible = false
	if _body_mode == 3:
		for meshes: Array in _model._wear.values():
			for mesh: MeshInstance3D in meshes:
				mesh.hide()
	_update_info()


func _hold(item: ItemData) -> void:
	if _model.is_striking():
		return
	_held = item
	_model.equip(item)
	if _held_option:
		_held_option.select(_held_items.find(item) + 1)
		_strike_button.disabled = not (item and item.action)
	_update_info()


# --- Animazione ------------------------------------------------------------------------------

func _tree() -> AnimationTree:
	return _model._tree   # privato del CharacterModel: qui serve solo spegnerlo/accenderlo


## clip vuota = modo Gioco (AnimationTree); altrimenti la clip dall'inizio sull'AnimationPlayer.
func _play(clip: StringName) -> void:
	_clip = clip
	var game := clip.is_empty()
	_tree().active = game
	_player.active = not game
	if game:
		_player.stop()
	else:
		_model.skeleton.reset_bone_poses()
		_player.play(&"clips/" + clip)
		_player.seek(0.0, true)
	if _clip_option:
		_clip_option.select(0 if game else _clips.find(clip) + 1)
		_scrub.editable = not game
		_scrub.max_value = _player.current_animation_length if not game else 1.0
		_move.editable = game
	_update_info()


func _on_clip_finished(_name: StringName) -> void:
	if _loop and _loop.button_pressed and not _clip.is_empty():
		_player.play(&"clips/" + _clip)
		_player.seek(0.0, true)


func _set_paused(paused: bool) -> void:
	_paused = paused
	Engine.time_scale = 0.0 if paused else _speed
	if _play_button:
		_play_button.text = "▶ Play" if paused else "❚❚ Pausa"


func _step(frames: int) -> void:
	if _clip.is_empty():
		return
	_set_paused(true)
	if not _player.is_playing():
		_player.play(&"clips/" + _clip)
	_player.seek(clampf(_player.current_animation_position + frames * FRAME, 0.0, _player.current_animation_length), true)


# --- Camera e input --------------------------------------------------------------------------

func _set_view(view: String) -> void:
	var v: Array = VIEWS[view]
	_yaw = v[0]
	_pitch = v[1]
	_dist = v[2]
	if v[3] is float:
		_center = Vector3(0, v[3], 0)
		return
	var bones := String(v[3]).split(",")
	_center = Vector3.ZERO
	for bone in bones:
		var index := _model.skeleton.find_bone(bone)
		if index >= 0:
			_center += _model.skeleton.global_transform * _model.skeleton.get_bone_global_pose(index).origin / bones.size()


func _process(_delta: float) -> void:
	var dir := Vector3(cos(_pitch) * sin(_yaw), sin(_pitch), cos(_pitch) * cos(_yaw))
	_camera.global_position = _center + dir * _dist
	_camera.look_at(_center)
	if _skeleton_lines.visible:
		_draw_skeleton()
	if _scrub and not _clip.is_empty() and _player.has_animation(&"clips/" + _clip):
		_scrub.set_value_no_signal(_player.current_animation_position if _player.is_playing() else _scrub.value)
		_update_time_label()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_yaw -= event.relative.x * 0.01
			_pitch = clampf(_pitch + event.relative.y * 0.01, -1.4, 1.5)
		elif event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			var k := _dist * 0.0015
			_center += (-_camera.global_basis.x * event.relative.x + _camera.global_basis.y * event.relative.y) * k
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(_dist * 0.9, 0.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(_dist * 1.1, 30.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: _set_paused(not _paused)
			KEY_LEFT: _step(-1)
			KEY_RIGHT: _step(1)
			KEY_F: _toggle_wireframe()
			KEY_B: _skeleton_lines.visible = not _skeleton_lines.visible
			KEY_H: _ui.visible = not _ui.visible


func _toggle_wireframe() -> void:
	var vp := get_viewport()
	vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED if vp.debug_draw == Viewport.DEBUG_DRAW_WIREFRAME \
		else Viewport.DEBUG_DRAW_WIREFRAME


func _set_studio(on: bool) -> void:
	$Studio.visible = on
	$Ambience/Sun.visible = not on
	$Ambience/CloudShadows.visible = false   # in studio niente nuvole; fuori le rimette apply()
	_env.background_mode = Environment.BG_COLOR if on else Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if on else Environment.AMBIENT_SOURCE_SKY
	_env.fog_enabled = not on
	if on:   # studio neutro, senza le tinte della luce di gioco
		_env.background_color = Color(0.32, 0.33, 0.35)
		_env.ambient_light_color = Color(0.55, 0.56, 0.6)
		_env.ambient_light_energy = 1.0
		_env.adjustment_enabled = false
		_env.glow_enabled = false
	else:
		$Ambience.apply($Ambience.preset)


# --- Scheletro -------------------------------------------------------------------------------

func _setup_skeleton_lines() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	material.albedo_color = Color(1.0, 0.85, 0.1)
	material.render_priority = 10
	_skeleton_lines = MeshInstance3D.new()
	_skeleton_lines.mesh = ImmediateMesh.new()
	_skeleton_lines.material_override = material
	_skeleton_lines.visible = false
	add_child(_skeleton_lines)


func _draw_skeleton() -> void:
	var mesh := _skeleton_lines.mesh as ImmediateMesh
	var skeleton := _model.skeleton
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		if parent < 0:
			continue
		mesh.surface_add_vertex(skeleton.global_transform * skeleton.get_bone_global_pose(parent).origin)
		mesh.surface_add_vertex(skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)
	mesh.surface_end()


# --- Pannello --------------------------------------------------------------------------------

func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.custom_minimum_size.x = 300
	$UI.add_child(panel)
	_ui = panel
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)

	# Vestiti
	var wear := _section(root, "Vestiti")
	var sets := _option(wear, "Outfit completo")
	sets.add_item("—")
	sets.add_item("Svesti tutto")
	for set_name in _wear_sets():
		sets.add_item(set_name)
	sets.item_selected.connect(func(i: int):
		if i > 0:
			_wear_set("" if i == 1 else sets.get_item_text(i))
		sets.select(0))
	for slot in SLOT_NAMES:
		var option := _option(wear, SLOT_NAMES[slot])
		option.add_item("Nessuno", 0)
		for i in _wear_items.size():
			if _wear_items[i].slot == slot:
				option.add_item(_wear_items[i].display_name, i + 1)
				option.set_item_tooltip(option.item_count - 1, _wear_items[i].id)
		option.item_selected.connect(func(index: int):
			var id := option.get_item_id(index)
			_wear(slot, _wear_items[id - 1] if id > 0 else null))
		_slot_options[slot] = option
	var body := _option(wear, "Corpo")
	for text in ["Come nel gioco", "Sempre visibile", "Nascosto (solo vestiti)"]:
		body.add_item(text)
	body.item_selected.connect(func(i: int):
		_body_mode = i
		_apply_body_mode())

	# In mano
	var hands := _section(root, "In mano")
	_held_option = _option(hands, "Oggetto")
	_held_option.add_item("Mani vuote")
	for item in _held_items:
		_held_option.add_item(item.display_name)
		_held_option.set_item_tooltip(_held_option.item_count - 1, item.id)
	_held_option.item_selected.connect(func(i: int): _hold(_held_items[i - 1] if i > 0 else null))

	# Animazione
	var anim := _section(root, "Animazione")
	_clip_option = _option(anim, "Clip")
	_clip_option.add_item("Gioco (AnimationTree)")
	for clip in _clips:
		_clip_option.add_item(("[candidata] " if _candidates.has(clip) else "") + clip)
	_clip_option.item_selected.connect(func(i: int): _play(&"" if i == 0 else _clips[i - 1]))
	var row := HBoxContainer.new()
	anim.add_child(row)
	_play_button = _button(row, "❚❚ Pausa", func(): _set_paused(not _paused))
	_button(row, "|◀", func(): _play(_clip))
	_button(row, "◀", func(): _step(-1))
	_button(row, "▶", func(): _step(1))
	_loop = CheckBox.new()
	_loop.text = "Loop"
	_loop.button_pressed = true
	_loop.focus_mode = Control.FOCUS_NONE
	row.add_child(_loop)
	_scrub = _slider(anim, "Tempo", 0.0, 1.0, 0.0, func(v: float):
		if not _clip.is_empty():
			_set_paused(true)
			_player.seek(v, true))
	_scrub.step = 0.001
	_slider(anim, "Velocità", 0.05, 2.0, 1.0, func(v: float):
		_speed = v
		if not _paused:
			Engine.time_scale = v)
	_move = _slider(anim, "Passo (m/s, Gioco)", 0.0, _model.body.jog_speed, 0.0, func(v: float): _model.set_move_speed(v))
	_strike_button = _button(anim, "Colpo dell'oggetto", func():
		if _clip.is_empty():
			_model.strike())
	_strike_button.disabled = true

	# Vista
	var view := _section(root, "Vista")
	var grid := GridContainer.new()
	grid.columns = 3
	view.add_child(grid)
	for key: String in VIEWS:
		_button(grid, VIEW_LABELS[key], _set_view.bind(key))
	var toggles := HBoxContainer.new()
	view.add_child(toggles)
	_button(toggles, "Wireframe [F]", _toggle_wireframe)
	_button(toggles, "Scheletro [B]", func(): _skeleton_lines.visible = not _skeleton_lines.visible)
	var light := _option(view, "Luce")
	light.add_item("Gioco")
	light.add_item("Studio (sfondo neutro)")
	light.item_selected.connect(func(i: int): _set_studio(i == 1))

	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size", 13)
	root.add_child(_info)
	_set_paused(false)
	_play(&"")


func _section(parent: Control, title: String) -> VBoxContainer:
	var fold := FoldableContainer.new()
	fold.title = title
	parent.add_child(fold)
	var box := VBoxContainer.new()
	fold.add_child(box)
	return box


func _option(parent: Control, label: String) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var text := Label.new()
	text.text = label
	text.custom_minimum_size.x = 90
	row.add_child(text)
	var option := OptionButton.new()
	option.focus_mode = Control.FOCUS_NONE
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.clip_text = true
	option.fit_to_longest_item = false   # altrimenti la voce più lunga allarga tutto il pannello
	row.add_child(option)
	return option


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE   # Spazio e frecce restano ai tasti del viewer
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _slider(parent: Control, label: String, from: float, to: float, value: float, changed: Callable) -> HSlider:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var text := Label.new()
	text.custom_minimum_size.x = 90
	row.add_child(text)
	var slider := HSlider.new()
	slider.min_value = from
	slider.max_value = to
	slider.step = 0.01
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var show := func(v: float): text.text = "%s %.2f" % [label, v]
	show.call(value)
	slider.value_changed.connect(show)
	slider.value_changed.connect(changed)
	return slider


func _update_time_label() -> void:
	(_scrub.get_parent().get_child(0) as Label).text = "Tempo %.2f / %.2f s" % [_scrub.value, _scrub.max_value]


func _update_info() -> void:
	if not _info:
		return
	var tris := 0
	for mesh: MeshInstance3D in _model.skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree() and mesh.mesh:
			tris += mesh.mesh.get_faces().size() / 3
	var worn := PackedStringArray()
	for item: ItemData in _worn.values():
		worn.append(item.id)
	_info.text = "Indossa: %s\nIn mano: %s\nClip: %s\nTriangoli visibili: %d\n\nTrascina = ruota · destro = sposta · rotella = zoom\nSpazio = pausa · ←/→ = fotogramma · F wireframe · B scheletro · H pannello" % [
		", ".join(worn) if worn else "niente", _held.id if _held else "niente",
		_clip if _clip else "Gioco (AnimationTree)", tris]


# --- Screenshot da riga di comando -----------------------------------------------------------

func _user_args() -> Dictionary:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	return args


func _find(items: Array[ItemData], id: String) -> ItemData:
	for item in items:
		if String(item.id) == id:
			return item
	push_error("CharacterViewer: oggetto non trovato: " + id)
	return null


func _shot(args: Dictionary) -> void:
	if not args.has("ui"):   # --ui: lascia il pannello e la finestra intera (per controllare il pannello)
		_ui.visible = false
		get_window().size = Vector2i(480, 720)
	if args.has("studio"):
		_set_studio(true)
	if args.has("outfit"):
		_wear_set(args["outfit"])
	for id in String(args.get("wear", "")).split(",", false):
		var item := _find(_wear_items, id)
		if item:
			_wear(item.slot, item)
	if args.has("hold"):
		_hold(_find(_held_items, args["hold"]))
	_body_mode = ["game", "visible", "hidden", "bare"].find(args.get("body", "game"))
	_apply_body_mode()
	if args.has("clip"):
		var clip := StringName(args["clip"])
		if clip in _clips:
			_play(clip)
			_player.seek(float(args.get("time", "0")), true)
		else:
			push_error("CharacterViewer: clip non trovata: %s (disponibili: %s)" % [clip, ", ".join(_clips)])
	_set_paused(true)   # posa ferma in tutte le viste
	var views := String(args.get("views", "front,right,back,threequarter")).split(",", false)
	var strip: Image
	for i in views.size():
		_set_view(views[i])
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if not strip:
			strip = Image.create(image.get_width() * views.size(), image.get_height(), false, image.get_format())
		strip.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(image.get_width() * i, 0))
	strip.save_png(args["shot"])
	print("VIEWER_SHOT %s | viste %s | %s" % [args["shot"], ",".join(views), _info.text.get_slice("\n\n", 0).replace("\n", " | ")])
	get_tree().quit()
