class_name SkillButton
extends Button
## Pulsante tondo di una mossa che si ricarica (schivata, galdr): icona, anello che si riempie in senso orario e secondi che
## mancano. Agisce appena toccato. `run(secondi)` fa partire la ricarica; si ridisegna solo mentre dura. Con `notches` l'anello è a
## tacche (il vigore della schivata): piene quelle che si possono spendere, a metà quella che sta tornando.

const TRACK := Color(1.0, 1.0, 1.0, 0.14)
const ICE := Color(0.561, 0.839, 0.949)          ## #8fd6f2, l'accento del gioco
const RING_WIDTH := 5.0
const SECONDS_FROM := 3.0              ## ricariche più corte di così non mostrano il numero
const DIM := 0.38                      ## icona mentre ricarica, o quando manca il bersaglio
const NOW := Color(1.0, 0.42, 0.24)    ## è il momento: lo stesso rosso del lampo sul nemico (BlowSign)
const CLOSING := 0.55                  ## quanto è più largo del pulsante l'anello quando comincia a stringersi
const NOTCH_GAP := 0.2                 ## radianti fra una tacca e l'altra
const SPENT := Color(0.878, 0.439, 0.353)   ## #e0705a: toccato senza più tacche, o rimasto senza
const REFUSED := 0.45                  ## secondi in cui l'anello si vede rosso dopo un tocco a vuoto

var chimes := true                     ## suona quando torna pronto (dopo una ricarica lunga)
var dimmed := false:                   ## adesso non servirebbe (nessun bersaglio a tiro)
	set(value):
		if dimmed != value:
			dimmed = value
			_tint()

## Da premere adesso: 1 → 0, quanto manca (un anello rosso gli si stringe attorno); sotto zero = niente.
var closing := -1.0:
	set(value):
		if closing != value:
			closing = value
			_ring.queue_redraw()

var notches := 0:                      ## in quante tacche è diviso l'anello (0 = intero)
	set(value):
		notches = value
		_tint()

## Tacche piene, compreso il pezzo di quella che torna. Sotto 1 il pulsante è spento.
var filled := 0.0:
	set(value):
		if filled != value:
			var usable := filled >= 1.0
			filled = value
			if usable != (value >= 1.0):
				_tint()
			_ring.queue_redraw()

var _refused := 0.0:                   ## 1 → 0: quanto è rosso l'anello
	set(value):
		_refused = value
		_ring.queue_redraw()
var _left := 0.0
var _total := 1.0
var _picture := TextureRect.new()
var _ring := Control.new()
var _seconds := Label.new()
var _chime := AudioStreamPlayer.new()


func _init() -> void:
	theme_type_variation = &"RoundAction"
	_chime.stream = preload("res://assets/third_party/freesound/galdr/song_ready.ogg")
	_chime.bus = &"SFX"
	_chime.volume_db = -10.0
	add_child(_chime)
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS


func _ready() -> void:
	for node: Control in [_picture, _ring, _seconds]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(node)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for side in [SIDE_LEFT, SIDE_TOP]:
		_picture.set_offset(side, 17.0)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		_picture.set_offset(side, -17.0)
	_seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seconds.add_theme_font_override(&"font", preload("res://assets/fonts/barlow/Barlow-Bold.ttf"))
	_seconds.add_theme_font_size_override(&"font_size", 28)
	_seconds.add_theme_color_override(&"font_outline_color", Color(0.05, 0.07, 0.09, 0.9))
	_seconds.add_theme_constant_override(&"outline_size", 8)
	_ring.draw.connect(_draw_ring)
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5
	set_process(false)
	_tint()


func show_icon(texture: Texture2D) -> void:
	_picture.texture = texture


## Ricarica: mancano `left` secondi su `total`.
func run(left: float, total := left) -> void:
	_left = left
	_total = maxf(total, 0.01)
	set_process(left > 0.0)
	_tint()
	_ring.queue_redraw()


## Toccato quando non può: l'anello si fa rosso un attimo.
func refuse() -> void:
	_refused = 1.0
	create_tween().tween_property(self, ^"_refused", 0.0, REFUSED)


func _process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	_ring.queue_redraw()
	if _total >= SECONDS_FROM:
		_seconds.text = str(ceili(_left))
	if _left <= 0.0:
		set_process(false)
		_tint()
		if chimes and _total >= SECONDS_FROM:      # gli urli; la schivata torna troppo spesso per suonare
			_chime.play()
		scale = Vector2.ONE * 1.12                # torna pronto: si fa notare un attimo
		create_tween().tween_property(self, ^"scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tint() -> void:
	_seconds.visible = _left > 0.0 and _total >= SECONDS_FROM
	_picture.modulate.a = DIM if dimmed or _left > 0.0 or (notches > 0 and filled < 1.0) else 1.0
	_ring.queue_redraw()


func _draw_ring() -> void:
	var center := size * 0.5
	var radius := size.x * 0.5 - RING_WIDTH * 0.5
	if notches > 0 and closing < 0.0:
		_draw_notches(center, radius)
	elif _left > 0.0:
		_ring.draw_arc(center, radius, 0.0, TAU, 48, TRACK, RING_WIDTH, true)
		_ring.draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _left / _total), 48, ICE, RING_WIDTH, true)
	elif closing >= 0.0:
		_ring.draw_circle(center, radius, Color(NOW, 0.34))
		_ring.draw_arc(center, radius, 0.0, TAU, 48, NOW, RING_WIDTH, true)
		_ring.draw_arc(center, radius * (1.0 + CLOSING * closing), 0.0, TAU, 48, Color(NOW, 1.0 - 0.6 * closing), RING_WIDTH, true)
	elif not dimmed:
		_ring.draw_arc(center, radius, 0.0, TAU, 48, Color(ICE, 0.55), 2.0, true)


## Le tacche, dall'alto in senso orario. Senza nemmeno una piena il fondo è rosso, e di più per chi tocca lo stesso.
func _draw_notches(center: Vector2, radius: float) -> void:
	var step := TAU / notches
	var track := TRACK.lerp(Color(SPENT, 0.9), maxf(_refused, 0.35 if filled < 1.0 else 0.0))
	for i in notches:
		var from := -PI * 0.5 + step * i + NOTCH_GAP * 0.5
		var share := clampf(filled - i, 0.0, 1.0)
		_ring.draw_arc(center, radius, from, from + step - NOTCH_GAP, 20, track, RING_WIDTH, true)
		if share > 0.02:
			_ring.draw_arc(center, radius, from, from + (step - NOTCH_GAP) * share, 20, ICE if share >= 1.0 else Color(ICE, 0.5), RING_WIDTH, true)
