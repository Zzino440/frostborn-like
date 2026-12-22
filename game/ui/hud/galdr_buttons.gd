extends HBoxContainer
## I galdr scelti: due pulsanti tondi sopra Attacco, con la ricarica. Nascosti finché non se ne conosce uno, spenti quando il
## canto vuole un bersaglio e non ce n'è a tiro. Tastiera: Q e R.

const KEYS: Array[Key] = [KEY_Q, KEY_R]
const LOOK_EVERY := 0.2                ## secondi fra un'occhiata e l'altra ai bersagli a tiro

var _player: Node
var _buttons: Array[SkillButton] = []


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 14)
	for i in KEYS.size():
		var button := SkillButton.new()
		button.custom_minimum_size = Vector2.ONE * 78.0
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: _player.galdr.sing(i))
		add_child(button)
		_buttons.append(button)
	var look := Timer.new()
	look.wait_time = LOOK_EVERY
	look.autostart = true
	look.timeout.connect(_look)
	add_child(look)
	hide()


func bind(player: Node) -> void:
	_player = player
	player.galdr.sung.connect(_refresh.unbind(1))
	player.galdr.refilled.connect(_refresh)
	Progress.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var any := false
	for i in _buttons.size():
		var song: GaldrData = _player.galdr.song_in(i)
		_buttons[i].visible = song != null
		if song:
			any = true
			_buttons[i].show_icon(song.icon)
			_buttons[i].tooltip_text = "%s [%s]" % [song.title, OS.get_keycode_string(KEYS[i])]
			_buttons[i].run(_player.galdr.left(song), _player.galdr.total(song))
	visible = any
	_look()


func _look() -> void:
	if not is_visible_in_tree():
		return
	for i in _buttons.size():
		var song: GaldrData = _player.galdr.song_in(i)
		if song:
			_buttons[i].dimmed = song.aim_range > 0.0 and _player.galdr.target_for(song) == null


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode in KEYS and _player and is_visible_in_tree() and not get_viewport().disable_3d:
		_player.galdr.sing(KEYS.find(key.keycode))
		get_viewport().set_input_as_handled()
