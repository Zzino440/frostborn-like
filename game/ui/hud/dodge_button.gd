extends Control
## Schivata: pulsante tondo accanto ad Attacco, a portata di pollice, con l'anello della ricarica. Tastiera: Maiusc.

const ICON := preload("res://assets/third_party/game_icons/dodging.svg")

var _player: Node
var _button := SkillButton.new()


func _ready() -> void:
	_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	_button.tooltip_text = "Schivata [Maiusc]"
	add_child(_button)
	_button.show_icon(ICON)
	_button.pressed.connect(func() -> void: _player.dodge())


func bind(player: Node) -> void:
	_player = player
	player.dodged.connect(_button.run)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.keycode == KEY_SHIFT and key.pressed and not key.echo and _player and is_visible_in_tree() and not get_viewport().disable_3d:
		_player.dodge()
		get_viewport().set_input_as_handled()
