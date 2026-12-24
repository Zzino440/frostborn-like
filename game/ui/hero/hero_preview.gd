extends LiveView
## Il PG dal vivo in un riquadro (schermata Eroe): copia del modello in un mondo 3D suo, come nello Zaino. Si gira col dito.

const TURN_SPEED := 0.01                ## radianti per pixel di trascinamento

var _player: Node
var _model: CharacterModel
var _worn: Dictionary[int, ItemData] = {}
var _held: ItemData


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


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		%Turntable.rotate_y(event.relative.x * TURN_SPEED)


func _on_visibility_changed() -> void:
	super()
	if _model:
		_model.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
