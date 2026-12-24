extends HBoxContainer
## L'urlo scelto: un pulsante tondo a sinistra di Attacco, con la ricarica. Toccato dice una parola, tenuto premuto anche le altre che si
## sanno: attorno all'anello c'è un segno per ognuna, che si accende mentre la si dice. Nascosto finché non se ne conosce uno,
## spento quando l'urlo vuole un bersaglio e non ce n'è a tiro. Tastiera: Q, premuto e lasciato.

const LOOK_EVERY := 0.2                ## secondi fra un'occhiata e l'altra ai bersagli a tiro
const MARK := 0.4                      ## radianti del segno di una parola
const MARK_STEP := 0.55                ## fra un segno e il successivo

var button := SkillButton.new()        ## lo lascia l'HUD, lo indicano i primi passi

var _player: Node
var _marks := Control.new()


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	button.custom_minimum_size = Vector2.ONE * 88.0
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.button_down.connect(_press)
	button.button_up.connect(func() -> void: _player.galdr.let_go())
	add_child(button)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	button.add_child(_marks)
	var look := Timer.new()
	look.wait_time = LOOK_EVERY
	look.autostart = true
	look.timeout.connect(_look)
	add_child(look)
	set_process(false)
	hide()


func bind(player: Node) -> void:
	_player = player
	player.galdr.sung.connect(_refresh.unbind(1))
	player.galdr.refilled.connect(_refresh)
	Progress.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var song: GaldrData = _player.galdr.chosen()
	visible = song != null
	if song:
		button.show_icon(song.icon)
		button.tooltip_text = "%s [Q]" % song.title
		button.run(_player.galdr.left(song), _player.galdr.total(song))
		_marks.queue_redraw()
	_look()


func _look() -> void:
	var song: GaldrData = _player.galdr.chosen()
	if song and is_visible_in_tree():
		button.dimmed = Hearth.oaths.forbids(&"shout") or (song.aim_range > 0.0 and _player.galdr.target_for(song) == null)


func _press() -> void:
	_player.galdr.press()
	set_process(true)


## Solo mentre si grida, o si aspetta di poterlo fare: i segni si accendono, l'ultima volta si spengono.
func _process(_delta: float) -> void:
	_marks.queue_redraw()
	set_process(_player.galdr.waiting or _player.galdr.spoken() >= 0.0)


## In alto, appena fuori dall'anello. Con una parola sola non c'è niente da tenere premuto: niente segni.
func _draw_marks() -> void:
	var known: int = Progress.words_known()
	if known == 1:
		return
	var radius := _marks.size.x * 0.5 + 6.0
	for i in known:
		var from := -PI * 0.5 + (i - (known - 1) * 0.5) * MARK_STEP - MARK * 0.5
		var lit := clampf(_player.galdr.spoken() - i, 0.0, 1.0)
		_marks.draw_arc(_marks.size * 0.5, radius, from - 0.03, from + MARK + 0.03, 10, Color(0.05, 0.07, 0.09, 0.6), 7.0, true)
		_marks.draw_arc(_marks.size * 0.5, radius, from, from + MARK, 10, Color(SkillButton.ICE, 0.4), 3.0, true)
		if lit > 0.0:
			_marks.draw_arc(_marks.size * 0.5, radius, from, from + MARK * lit, 10, Color.WHITE, 4.0, true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.keycode != KEY_Q or key.echo or not _player:
		return
	if not key.pressed:
		_player.galdr.let_go()
	elif is_visible_in_tree() and not get_viewport().disable_3d:
		_press()
		get_viewport().set_input_as_handled()
