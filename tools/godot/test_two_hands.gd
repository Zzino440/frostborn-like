extends SceneTree
## Prova headless delle armi a due mani portate davanti al corpo (docs/character.md → «Armi a due mani davanti al corpo»), sul
## CharacterModel vero, un fotogramma alla volta: la sinistra sta sul manico da fermo, camminando e correndo e ci torna dopo ogni
## gesto; busto e braccia entrano nei gesti e ne escono senza scatti; attrezzi e armi a una mano non prendono la posa.
## Se fallisce dopo un cambio di fermo o passi: bake_all.gd -- arma_a_due_mani capriola_due_mani raccolta_due_mani.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_two_hands.gd
## Deve dare `TWO HANDS ok`.

const PROFILE := "res://assets/characters/human/body/char_body_base_male_profile.tres"
const WEAPONS := "res://data/items/weapons/"
const ACTIONS := "res://data/actions/"
const PALM := Vector3(-0.00482, 0.08904, 0.0228)   ## dal polso al centro del pugno sinistro, come in bake_carry_weapon.gd
const ON_HAFT := 0.03                  ## metri fra il pugno sinistro e il manico
const JERK := 60.0                     ## m/s di cui la punta può cambiare velocità in un fotogramma, durante un raccordo
const TIP := 1.3                       ## metri da `Grip`

var _fails := 0
var _model: CharacterModel
var _off := 0.0                        ## il più lontano dal manico da quando si misura, metri
var _jerk := 0.0
var _path: Array[Vector3] = []         ## dov'era la punta negli ultimi due fotogrammi


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_clips()
	var look := CharacterAppearance.new()
	look.body = load(PROFILE)
	_model = CharacterModel.new()
	_model.appearance = look
	root.add_child(_model)
	_model.skeleton.skeleton_updated.connect(_look)
	for file in DirAccess.get_files_at(WEAPONS):
		var item: ItemData = load(WEAPONS + file)
		if item.bow:                       # sta nella sinistra, senza `Grip` da stringere (test_bow.gd)
			continue
		_model.equip(item)
		await _frames(40)
		var both := _model.held_model() != null and _model.held_model().has_node(^"Grip2")
		_check(both == (_model._heavy != null), "%s: la posa a due mani è di chi ha Grip2" % item.id)
		if both:
			await _carried(item)
			await _gestures(item)
	for tool_id: String in ["tool_pickaxe_base", "tool_axe_base"]:
		_model.equip(load("res://data/items/tools/%s.tres" % tool_id))
		_check(_model._heavy == null, "%s resta in spalla" % tool_id)
	print("TWO HANDS ok" if _fails == 0 else "TWO HANDS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## HaftBlend legge dalla clip tutte le sue ossa: se ne manca una, il giro del bacino si somma a ogni fotogramma.
func _clips() -> void:
	for file in DirAccess.get_files_at(ACTIONS):
		var step: ActionData = load(ACTIONS + file)
		if not step.two_handed:
			continue
		_check(is_equal_approx(step.two_handed.length, step.clip.length), "%s: le due clip durano uguale" % file)
		for bone: StringName in HaftBlend.BONES:
			_check(step.two_handed.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D) >= 0,
					"%s: la clip a due mani muove %s" % [file, bone])


func _carried(item: ItemData) -> void:
	for speed: float in [0.0, _model.body.walk_speed, _model.body.jog_speed]:
		_model.set_move_speed(speed)
		await _frames(50)
		_off = 0.0
		await _frames(60)
		_check(_off < ON_HAFT, "%s a %.1f m/s: sinistra a %.1f cm dal manico" % [item.id, speed, _off * 100.0])


func _gestures(item: ItemData) -> void:
	var steps: Array[ActionData] = item.action.strikes()
	for id: String in ["dodge", "pickup_left", "pickup_right", "eat", "galdr_cast"]:
		steps.append(load(ACTIONS + "action_%s.tres" % id))
	for speed: float in [0.0, _model.body.jog_speed]:
		_model.set_move_speed(speed)
		await _frames(50)
		for step in steps:
			_jerk = 0.0
			_model.set_action(item.action if step in item.action.strikes() else step)
			_model.strike(step.chain_from, step)
			await _frames(5)
			while _model.is_striking() or _model._haft.active:
				await process_frame
			await _frames(20)
			_off = 0.0
			await _frames(5)
			var what := "%s, %s a %.1f m/s" % [item.id, step.resource_path.get_file().get_basename(), speed]
			_check(_off < ON_HAFT, "%s: dopo, la sinistra torna sul manico (%.1f cm)" % [what, _off * 100.0])
			_check(_jerk < JERK, "%s: nessuno scatto nei raccordi (%.0f m/s)" % [what, _jerk])


## A scheletro finito, raccordo compreso.
func _look() -> void:
	if not _model.held_model():
		return
	var bones := _model.skeleton
	var grip := _model.held_model().get_node(^"Grip") as Node3D
	var haft := bones.get_bone_global_pose(bones.find_bone(_model.body.hand_bone)) * _model.held_model().transform * grip.transform
	var fist := bones.get_bone_global_pose(bones.find_bone(&"LeftHand")) \
			* (PALM * bones.motion_scale * _model.body.hand_scale + Vector3(0.0, 0.0, 0.0095))   # 0,0095: mezzo manico oltre la presa
	var at := haft.affine_inverse() * fist
	_off = maxf(_off, Vector2(at.x, at.z).length())
	var tip := haft * Vector3(0.0, TIP, 0.0)
	if _path.size() == 2 and _model._haft.active:
		_jerk = maxf(_jerk, (tip - 2.0 * _path[1] + _path[0]).length() * 60.0)
	_path.append(tip)
	if _path.size() > 2:
		_path.pop_front()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("  NO  ", what)
