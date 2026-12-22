extends TextureRect
## Il PG dal vivo in un riquadro (schermata Eroe): copia del modello in un mondo 3D suo, come nello Zaino. Si gira col dito,
## si ridisegna 30 volte al secondo e solo quando si vede (docs/optimization.md).

const TURN_SPEED := 0.01                ## radianti per pixel di trascinamento
const HZ := 30.0

var _player: Node
var _model: CharacterModel
var _worn: Dictionary[int, ItemData] = {}
var _held: ItemData
var _wait := 0.0


func _ready() -> void:
	texture = %Viewport.get_texture()
	resized.connect(_fit)
	get_tree().root.size_changed.connect(_fit)
	visibility_changed.connect(_on_visibility_changed)
	set_process(false)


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


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = maxf(_wait + 1.0 / HZ, 0.0)
		%Viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
	_wait = 0.0
	if _model:
		_model.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
	_fit.call_deferred()


## Ai pixel veri dello schermo, non a quelli della UI: altrimenti il riquadro verrebbe ingrandito e sgranato.
func _fit() -> void:
	var px: Vector2 = size * get_viewport().get_final_transform().get_scale() * get_global_transform_with_canvas().get_scale()
	if px.x >= 1.0 and px.y >= 1.0:
		%Viewport.size = Vector2i(px.round())
