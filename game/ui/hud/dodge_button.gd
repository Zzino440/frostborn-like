extends Control
## Schivata: pulsante tondo accanto ad Attacco, a portata di pollice. L'anello sono le tacche di vigore (Player.VIGOR): una a
## schivata, torna da sola o subito se si è schivato davvero un colpo; senza, il pulsante è spento e toccarlo lo fa rosso.
## Tastiera: Alt. Si accende insieme al lampo sul nemico (BlowSign) quando sta per arrivare un colpo che prenderebbe il PG, se
## può schivarlo.

const ICON := preload("res://assets/third_party/game_icons/dodging.svg")

var _player: Node
var _button := SkillButton.new()


func _ready() -> void:
	_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	_button.tooltip_text = "Schivata [Alt]"
	add_child(_button)
	_button.show_icon(ICON)
	_button.pressed.connect(func() -> void: _player.dodge())


func bind(player: Node) -> void:
	_player = player
	player.dodged.connect(_button.run)
	player.dodge_back.connect(_button.run.bind(0.0))
	player.out_of_vigor.connect(_on_out_of_vigor)
	_button.notches = player.VIGOR
	_button.filled = player.vigor()


func _on_out_of_vigor() -> void:
	_button.refuse()
	Haptics.buzz(30)


func _process(_delta: float) -> void:
	if _player:
		_button.filled = _player.vigor()
	var striker := Enemy.next_striker() if _player and _player.can_dodge() else null
	var left := striker.blow_left(true) if striker else INF
	_button.closing = left / EnemyMoveData.READ if left <= EnemyMoveData.READ else -1.0


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.keycode == KEY_ALT and key.pressed and not key.echo and _player and is_visible_in_tree() and not get_viewport().disable_3d:
		_player.dodge()
		get_viewport().set_input_as_handled()
