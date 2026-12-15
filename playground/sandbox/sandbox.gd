extends Node3D
## Sandbox: mette in mano al personaggio uno degli oggetti di `held_items`.
## Si cambia con i pulsanti in alto a destra o coi tasti 1…9 (0 = mani vuote).
## La presa viene dal punto "Grip" dell'oggetto e dal punto di presa della mano (CharacterModel.hand_socket).
## Il menu sopra "Piccona" (o il tasto V) sceglie l'animazione del colpo: quella attuale o una candidata
## in `anim_candidates/` (.glb importati come AnimationLibrary, es. da tools/blender/hymotion_npz_to_glb.py,
## oppure .tres con una Animation già cotta).
## Tasto R: prova il gesto di raccolta da terra candidato (`pickup_loot_*.tres` in `anim_candidates/`, da
## tools/godot/bake_pickup.gd): con la destra a mani vuote, con la sinistra se c'è un oggetto in mano.
## Tasto H: colpo subito. Tasto K: muore / si rialza (CharacterModel.hit, set_dead).
## Tasto O: veste/sveste tutto l'outfit (`OUTFIT`) con CharacterModel.set_wear, per guardarlo nelle animazioni.

const CANDIDATES := "res://playground/sandbox/anim_candidates/"
const OUTFIT: Array[ItemData] = [
	preload("res://data/items/wear/wear_cap_base.tres"),
	preload("res://data/items/wear/wear_tunic_base.tres"),
	preload("res://data/items/wear/wear_gloves_base.tres"),
	preload("res://data/items/wear/wear_trousers_base.tres"),
	preload("res://data/items/wear/wear_boots_base.tres"),
]

const MINING: ActionData = preload("res://data/actions/action_mining.tres")
const CHOP: ActionData = preload("res://data/actions/action_chop.tres")
const SPEAR_THRUST: ActionData = preload("res://data/actions/action_spear_thrust.tres")
const SWORD_SLASH: ActionData = preload("res://data/actions/action_sword_slash.tres")
const AXE_WAR_SLASH: ActionData = preload("res://data/actions/action_axe_war.tres")

@export var held_items: Array[PackedScene] = []

var _strike_clips: Array[Animation] = []
var _variant: OptionButton
var _variant_index := 0
var _held_index := -1
var _dressed := false
var _dead := false

@onready var _model := $Player/Visual/CharacterModel
@onready var _strike: Button = $UI/Strike


func _ready() -> void:
	_strike.pressed.connect(_model.strike)
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	$UI.add_child(bar)
	_add_button(bar, "0 Mani vuote", -1)
	for i in held_items.size():
		_add_button(bar, "%d %s" % [i + 1, held_items[i].resource_path.get_file().get_basename()], i)
	_add_strike_variants()
	_select(0 if held_items else -1)


func _add_strike_variants() -> void:
	_variant = OptionButton.new()
	_variant.focus_mode = Control.FOCUS_NONE
	_variant.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_variant.offset_left = _strike.offset_left
	_variant.offset_right = _strike.offset_right
	_variant.offset_top = _strike.offset_top - 52
	_variant.offset_bottom = _strike.offset_top - 8
	$UI.add_child(_variant)
	_strike_clips.append(MINING.clip)
	_variant.add_item("Colpo: attuale [V]")
	for file in DirAccess.get_files_at(CANDIDATES):
		var clips: Array[Animation] = []
		if file.get_extension() == "glb":
			var library := load(CANDIDATES + file) as AnimationLibrary
			for clip_name in library.get_animation_list():
				clips.append(library.get_animation(clip_name))
		elif file.get_extension() == "tres":   # clip già cotta, es. da tools/godot/bake_left_grip.gd
			clips.append(load(CANDIDATES + file) as Animation)
		for clip in clips:
			_strike_clips.append(clip)
			_variant.add_item("Colpo: " + file.get_basename())
	_variant.item_selected.connect(_set_strike_variant)


func _set_strike_variant(index: int) -> void:
	if _model.is_striking():   # non si cambia a metà colpo: torna alla voce in uso
		_variant.select(_variant_index)
		return
	_variant_index = index
	_variant.select(index)
	_set_clip(_strike_clips[index])


## Una clip candidata come gesto, con le dissolvenze predefinite.
func _set_clip(clip: Animation) -> void:
	var action := ActionData.new()
	action.clip = clip
	_model.set_action(action)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_SPACE and not _strike.disabled:
		_model.strike()
	if key and key.pressed and not key.echo and key.keycode == KEY_R:
		_pickup()
	if key and key.pressed and not key.echo and key.keycode == KEY_H:
		_model.hit()
	if key and key.pressed and not key.echo and key.keycode == KEY_K:
		_dead = not _dead
		_model.set_dead(_dead)
	if key and key.pressed and not key.echo and key.keycode == KEY_O:
		_dressed = not _dressed
		for item in OUTFIT:
			_model.set_wear(item.slot, item if _dressed else null)
	if key and key.pressed and not key.echo and key.keycode == KEY_V and _variant.visible:
		_set_strike_variant((_variant_index + 1) % _strike_clips.size())
	if key and key.pressed and not key.echo and key.keycode >= KEY_0 and key.keycode <= KEY_9:
		var index := key.keycode - KEY_1 if key.keycode != KEY_0 else -1
		if index < held_items.size():
			_select(index)


func _pickup() -> void:
	var path := CANDIDATES + ("pickup_loot_sinistra_1.10s.tres" if _held_index >= 0 else "pickup_loot_destra_1.10s.tres")
	if _model.is_striking() or not ResourceLoader.exists(path):
		return
	_set_clip(load(path))
	_model.strike()
	while _model.is_striking():
		await get_tree().process_frame
	_select(_held_index)   # rimette il colpo dell'oggetto in mano


func _add_button(bar: HBoxContainer, text: String, index: int) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE   # le frecce restano al movimento
	button.pressed.connect(_select.bind(index))
	bar.add_child(button)


func _select(index: int) -> void:
	if _model.is_striking():
		return
	_held_index = index
	var scene := held_items[index] if index >= 0 else null
	var pickaxe := scene == preload("res://assets/items/tools/pickaxe/tool_pickaxe_base_model_v03.glb")
	var spear := scene == preload("res://assets/items/weapons/spear/weapon_spear_base_model_v01.glb")
	var axe := scene == preload("res://assets/items/tools/axe/tool_axe_base_model_v01.glb")
	var sword := scene == preload("res://assets/items/weapons/sword/weapon_sword_steel_model_v01.glb")
	var war_axe := scene == preload("res://assets/items/weapons/axe/weapon_axe_war_model_v01.glb")
	_variant.visible = pickaxe
	_strike.disabled = not (spear or pickaxe or axe or sword or war_axe)
	_strike.text = "Affonda [Spazio]" if spear else "Fendente [Spazio]" if sword else "Schiacciata [Spazio]" if war_axe else "Taglia [Spazio]" if axe else "Piccona [Spazio]"
	if spear:
		_model.set_action(SPEAR_THRUST)
	elif sword:
		_model.set_action(SWORD_SLASH)
	elif war_axe:
		_model.set_action(AXE_WAR_SLASH)
	elif axe:
		_model.set_action(CHOP)
	elif pickaxe:
		_set_clip(_strike_clips[_variant_index])
	# Con l'accetta il bersaglio di prova è un tronco al posto della roccia.
	$PracticeTrunk.visible = axe
	$PracticeTrunk/Shape.disabled = not axe
	$PracticeRock.visible = not axe
	$PracticeRock/Shape.disabled = axe
	_model.hold(held_items[index].instantiate() if index >= 0 else null)
