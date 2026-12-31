class_name BuffCard
extends PanelContainer
## La scheda degli effetti attivi: nome, cosa fa e quanto resta, una riga l'uno; accesa quella che si sta toccando. La apre BuffStrip;
## si chiude toccando altrove, togliendo il mouse, o da sola dopo STAY secondi. Non ferma il gioco. Copre l'obiettivo, che nel
## frattempo si toglie (`opened`, SagaTracker).

signal opened(on: bool)

const STAY := 6.0
const AWAY := 0.4                      ## secondi da quando il mouse se ne va
const ROW := 54.0
const LINE := 20.0                     ## in più per ogni riga di testo oltre la prima
const CHIP := 38.0
const TEXT_X := 62.0
const NAME_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const TEXT_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-Medium.ttf")
const TIME_WIDTH := 74.0

var held := false                      ## il dito o il mouse stanno sugli effetti: resta aperta

var _buffs: Array[PlayerStats.Buff] = []
var _words: Array[TextParagraph] = []
var _tops: Array[float] = []           ## dove comincia ogni riga, più la fine
var _hot := -1
var _left := 0.0
var _by_mouse := false                 ## aperta passandoci sopra col mouse
var _rows := Control.new()
var _ink := Ink.new()


func _ready() -> void:
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.draw.connect(_draw_rows)
	add_child(_rows)
	set_process(false)
	set_process_input(false)


func show_buffs(buffs: Array[PlayerStats.Buff]) -> void:
	_buffs = buffs
	if visible and buffs.is_empty():
		close()
	elif visible:
		_measure()


## Un tocco apre sulla riga di quell'effetto; un altro sullo stesso richiude.
func toggle(i: int) -> void:
	if visible and not _by_mouse and i == _hot:
		close()
	elif i >= 0:
		_by_mouse = false
		_open(i)


## Il dito o il mouse sono passati su quell'effetto.
func look(i: int) -> void:
	if i < 0 or (visible and i == _hot):
		return
	_by_mouse = _by_mouse or not visible
	_open(i)


func _open(i: int) -> void:
	_hot = i
	_left = AWAY if _by_mouse else STAY
	if not visible:
		show()
		set_process(true)
		set_process_input(true)
		opened.emit(true)
	_measure()


func close() -> void:
	hide()
	_hot = -1
	_by_mouse = false
	set_process(false)
	set_process_input(false)
	opened.emit(false)


func _process(delta: float) -> void:
	if not held:
		_left -= delta
	if _left <= 0.0:
		close()
	else:
		_rows.queue_redraw()


## Un tocco altrove la chiude, e fa quello che deve (colpire, muoversi): qui si guarda e basta.
func _input(event: InputEvent) -> void:
	if _is_press(event) and not get_global_rect().has_point(event.position) \
			and not (get_parent() as Control).get_global_rect().has_point(event.position):
		close()


## Uno sulla scheda la chiude e finisce lì.
func _gui_input(event: InputEvent) -> void:
	if _is_press(event):
		close()


## Qualunque dito, anche col joystick tenuto, o il mouse vero: quello che Godot finge dal primo dito si salta.
static func _is_press(event: InputEvent) -> bool:
	return (event is InputEventScreenTouch or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION)) and event.pressed


func _measure() -> void:
	var wide := custom_minimum_size.x - get_theme_stylebox(&"panel").get_minimum_size().x
	_words.clear()
	_tops = [0.0]
	for buff in _buffs:
		var words := TextParagraph.new()
		words.width = wide - TEXT_X - TIME_WIDTH
		words.add_string(buff.words(), TEXT_FONT, 18)
		_words.append(words)
		_tops.append(_tops.back() + ROW + LINE * (words.get_line_count() - 1))
	_rows.custom_minimum_size.y = _tops.back()
	reset_size()
	_rows.queue_redraw()


func _draw_rows() -> void:
	var wide := _rows.size.x
	var centers: Array[Vector2] = []
	for i in _buffs.size():
		centers.append(Vector2(8.0 + CHIP * 0.5, (_tops[i] + _tops[i + 1]) * 0.5))
	if _hot >= 0 and _hot < _buffs.size():
		var lit := get_theme_stylebox(&"normal", &"SlotSelected") as ChosenBox
		_rows.draw_style_box(lit.base, Rect2(0.0, _tops[_hot], wide, _tops[_hot + 1] - _tops[_hot]))
	var others: Array[int] = []
	for i in _buffs.size():
		if not BuffChip.ink(_ink, _buffs[i], centers[i], CHIP):
			others.append(i)
	_ink.draw(_rows)
	for i in others:
		BuffChip.icon(_rows, _buffs[i], centers[i], CHIP)
	for i in _buffs.size():
		var buff := _buffs[i]
		var waits := buff.kind == PlayerStats.Kind.WAIT
		var color: Color = BuffChip.WAIT_TEXT if waits else Ink.TEXT
		_rows.draw_string(NAME_FONT, Vector2(TEXT_X, _tops[i] + 23.0), buff.title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, color)
		if waits:
			var after := NAME_FONT.get_string_size(buff.title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20).x
			_rows.draw_string(TEXT_FONT, Vector2(TEXT_X + after, _tops[i] + 23.0), " · si ricarica", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, color)
		_rows.draw_string(NAME_FONT, Vector2(wide - TIME_WIDTH, centers[i].y + 8.0), BuffChip.time(buff, true), HORIZONTAL_ALIGNMENT_RIGHT, TIME_WIDTH - 10.0, 21, color)
		_words[i].draw(_rows.get_canvas_item(), Vector2(TEXT_X, _tops[i] + 27.0), BuffChip.text_color(buff))
