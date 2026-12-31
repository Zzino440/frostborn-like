class_name SkillButton
extends Button
## Disco di una mossa che si ricarica (schivata, galdr): la figura della mossa, l'anello bianco che si chiude in senso orario e i
## secondi che mancano; pronta, ha la losanga di ghiaccio in cima. Agisce appena toccato. `run(secondi)` fa partire la ricarica; si
## ridisegna solo mentre dura. Con `notches` attorno ci sono le tacche (il vigore della schivata): piene quelle che si possono
## spendere, a metà quella che sta tornando.
## Disegna tutto da sé: a riposo sono solo pezzi dell'atlante, e i dischi vicini costano una chiamata di disegno in tutto.

const DISC := preload("res://assets/ui/kit/kit_disc.tres")
const GEM := preload("res://assets/ui/kit/kit_gem.tres")
const VIGOR := preload("res://assets/ui/kit/kit_vigor.tres")
const DISC_PX := 112.0                 ## i pezzi dell'atlante hanno il margine per l'ombra
const VIGOR_PX := 108.0
const GEM_PX := 34.0
const PICTURE_PX := 90.0
const RADIUS := 43.5                   ## il bordo del disco
const ICE := Ink.ICE                   ## #8fd6f2, l'accento del gioco
const LIGHT := Color(1.0, 1.0, 1.0, 0.92)
const RING_WIDTH := 3.0
const SECONDS_FROM := 3.0              ## ricariche più corte di così non mostrano il numero
const SECONDS_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const SECONDS_SIZE := 34
const DIM := 0.38                      ## figura mentre ricarica, o quando manca il bersaglio
const NOW := Color(1.0, 0.42, 0.24)    ## è il momento: lo stesso rosso del lampo sul nemico (BlowSign)
const CLOSING := 0.55                  ## quanto è più largo del pulsante l'anello quando comincia a stringersi
const NOTCH_RADIUS := 47.5
const NOTCH_WIDTH := 3.5
const NOTCH_GAP := 0.05                ## fra una tacca e l'altra, in giri
const NOTCH_BACK := Color(0.024, 0.043, 0.06, 0.45)
const SPENT := Color(0.878, 0.439, 0.353)   ## #e0705a: toccato senza più tacche, o rimasto senza
const REFUSED := 0.45                  ## secondi in cui l'anello si vede rosso dopo un tocco a vuoto
const EVERY := 0.04                    ## secondi fra un disegno e l'altro mentre ricarica

var chimes := true                     ## suona quando torna pronto (dopo una ricarica lunga)
var dimmed := false:                   ## adesso non servirebbe (nessun bersaglio a tiro)
	set(value):
		if dimmed != value:
			dimmed = value
			queue_redraw()

## Da premere adesso: 1 → 0, quanto manca (un anello rosso gli si stringe attorno); sotto zero = niente.
var closing := -1.0:
	set(value):
		if closing != value:
			closing = value
			queue_redraw()

var notches := 0:                      ## in quante tacche è diviso l'anello (0 = intero)
	set(value):
		notches = value
		queue_redraw()

## Tacche piene, compreso il pezzo di quella che torna. Sotto 1 il pulsante è spento.
var filled := 0.0:
	set(value):
		if floori(filled * 60.0) != floori(value * 60.0):
			queue_redraw()
		filled = value

var _refused := 0.0:                   ## 1 → 0: quanto è rosso l'anello
	set(value):
		_refused = value
		queue_redraw()
var _left := 0.0
var _total := 1.0
var _drawn := 0.0                      ## `_left` dell'ultimo disegno
var _icon: Texture2D
var _ink := Ink.new()
var _chime := AudioStreamPlayer.new()


func _init() -> void:
	theme_type_variation = &"HudIcon"       # il disco lo disegna _draw
	_chime.stream = preload("res://assets/third_party/freesound/galdr/song_ready.ogg")
	_chime.bus = &"SFX"
	_chime.volume_db = -10.0
	add_child(_chime)
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5
	set_process(false)


func show_icon(texture: Texture2D) -> void:
	if texture != _icon:
		_icon = texture
		queue_redraw()


## Ricarica: mancano `left` secondi su `total`.
func run(left: float, total := left) -> void:
	_left = left
	_total = maxf(total, 0.01)
	set_process(left > 0.0)
	queue_redraw()


## Toccato quando non può: l'anello si fa rosso un attimo.
func refuse() -> void:
	_refused = 1.0
	create_tween().tween_property(self, ^"_refused", 0.0, REFUSED)


func _process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	if _drawn - _left >= EVERY or _left <= 0.0:
		queue_redraw()
	if _left <= 0.0:
		set_process(false)
		if chimes and _total >= SECONDS_FROM:      # gli urli; la schivata torna troppo spesso per suonare
			_chime.play()
		scale = Vector2.ONE * 1.12                # torna pronto: si fa notare un attimo
		create_tween().tween_property(self, ^"scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _box(px: float) -> Rect2:
	return Rect2(size * 0.5 - Vector2.ONE * px * 0.5, Vector2.ONE * px)


func _draw() -> void:
	_drawn = _left
	var center := size * 0.5
	var waiting := _left > 0.0 and notches == 0
	var ready := not (dimmed or _left > 0.0 or (notches > 0 and filled < 1.0))
	draw_texture_rect(DISC, _box(DISC_PX), false, Color(1.5, 1.5, 1.5) if is_pressed() and ready else Color.WHITE)
	if _icon:
		draw_texture_rect(_icon, _box(PICTURE_PX), false, Color(1.0, 1.0, 1.0, 1.0 if ready else DIM))
	if notches > 0 and filled >= notches and closing < 0.0:
		draw_texture_rect(VIGOR, _box(VIGOR_PX), false)
	elif notches > 0 and closing < 0.0:
		_ink_notches(center)
	elif waiting:
		_ink.arc(center, RADIUS, RING_WIDTH, 0.0, 1.0 - _left / _total, LIGHT)
	elif closing >= 0.0:
		_ink.arc(center, RADIUS * 0.5, RADIUS, 0.0, 1.0, Color(NOW, 0.34))
		_ink.arc(center, RADIUS, 5.0, 0.0, 1.0, NOW)
		_ink.arc(center, RADIUS * (1.0 + CLOSING * closing), 5.0, 0.0, 1.0, Color(NOW, 1.0 - 0.6 * closing))
	elif ready:
		draw_texture_rect(GEM, Rect2(center + Vector2(-GEM_PX * 0.5, -RADIUS - GEM_PX * 0.5), Vector2.ONE * GEM_PX), false)
	_ink.draw(self)
	if _left > 0.0 and _total >= SECONDS_FROM:
		Ink.write(self, SECONDS_FONT, Vector2(0.0, center.y + SECONDS_SIZE * 0.36), str(ceili(_left)), SECONDS_SIZE, Ink.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x)


## Le tacche, dall'alto in senso orario. Senza nemmeno una piena il fondo è rosso, e di più per chi tocca lo stesso.
func _ink_notches(center: Vector2) -> void:
	var step := 1.0 / notches
	var red := maxf(_refused, 0.35 if filled < 1.0 else 0.0)
	for i in notches:
		var from := step * i + NOTCH_GAP * 0.5
		var long := step - NOTCH_GAP
		var share := clampf(filled - i, 0.0, 1.0)
		_ink.arc(center, NOTCH_RADIUS, NOTCH_WIDTH + 2.5, from, from + long, NOTCH_BACK.lerp(Color(SPENT, 0.9), red))
		if share > 0.02:
			_ink.arc(center, NOTCH_RADIUS, NOTCH_WIDTH, from, from + long * share, ICE if share >= 1.0 else Color(ICE, 0.55))
