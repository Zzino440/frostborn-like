extends LiveView
## Il PG dal vivo in un riquadro (schermata Eroe): copia del modello in un mondo 3D suo, come nello Zaino. Si gira col dito.

const TURN_SPEED := 0.01                ## radianti per pixel di trascinamento
const GLOW := Color(0.62, 0.90, 1.0)    ## la luce di una runa appena incisa

var _player: Node
var _model: CharacterModel
var _worn: Dictionary[int, ItemData] = {}
var _held: ItemData

@onready var _plain := ($Viewport/Light as DirectionalLight3D).light_color


func bind(player: Node) -> void:
	_player = player
	_model = CharacterModel.new()
	_model.appearance = player.model.appearance
	%Turntable.add_child(_model)
	_on_visibility_changed()


## Stesso oggetto in mano e stessi vestiti del PG.
func sync() -> void:
	if _held != _player.held:
		_held = _player.held
		_model.equip(_held)
	for slot: int in ItemData.Slot.values():
		var item: ItemData = _player.equipment.get_item(slot)
		if item != _worn.get(slot):
			_worn[slot] = item
			_model.set_wear(slot, item)


## Una runa incisa arriva anche a chi la porta: la luce si fa di ghiaccio e poi torna quella di sempre.
func glow() -> void:
	var light: DirectionalLight3D = $Viewport/Light
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(light, ^"light_color", _plain, 1.1).from(GLOW)
	tween.tween_property(light, ^"light_energy", 1.0, 1.1).from(1.8)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		%Turntable.rotate_y(event.relative.x * TURN_SPEED)


func _on_visibility_changed() -> void:
	super()
	if _model:
		_model.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
