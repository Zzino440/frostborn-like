extends Control
## Una mossa dell'arma (docs/combat.md → «Giro e Balzo»): pulsante tondo sopra Attacco, con la ricarica. Nascosto finché non la si
## sa; spento con un'arma che non la fa, o senza un nemico vicino. Tastiera: `key`.

const LOOK_EVERY := 0.2                ## secondi fra un'occhiata e l'altra ai nemici vicini

@export var move: WeaponMoveData
@export var key := KEY_R

var button := SkillButton.new()        ## lo indicano i primi passi

var _player: Node


func _ready() -> void:
	button.set_anchors_preset(Control.PRESET_FULL_RECT)
	_show(move)
	add_child(button)
	button.chimes = false                  # il suono è degli urli: qui tornerebbe ogni pochi secondi
	button.pressed.connect(func() -> void: _player.use_move(move))
	var look := Timer.new()
	look.wait_time = LOOK_EVERY
	look.autostart = true
	look.timeout.connect(_look)
	add_child(look)
	hide()


func bind(player: Node) -> void:
	_player = player
	player.moves.changed.connect(_refresh)
	player.held_changed.connect(_look.unbind(1))
	_refresh()


func _refresh() -> void:
	visible = _player.moves.known(move)
	button.run(_player.moves.left(move), _player.moves.total(move))
	_look()


func _look() -> void:
	if _player and is_visible_in_tree():
		if _player.moves.fits(move):
			_show(_player.moves.now(move))
		button.dimmed = not _player.moves.fits(move) or not is_instance_valid(_player.enemy_target)


## La mossa com'è con l'arma in mano.
func _show(now: WeaponMoveData) -> void:
	button.tooltip_text = "%s [%s]" % [now.title, OS.get_keycode_string(key)]
	button.show_icon(now.icon)


func _unhandled_key_input(event: InputEvent) -> void:
	var pressed := event as InputEventKey
	if pressed.keycode == key and pressed.pressed and not pressed.echo and _player and is_visible_in_tree() and not get_viewport().disable_3d:
		_player.use_move(move)
		get_viewport().set_input_as_handled()
