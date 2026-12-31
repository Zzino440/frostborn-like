extends Control
## Quanto manca al branco (Hunt), attorno alla minimappa: un filo di ghiaccio che si consuma da quando si entra in una terra; ambra
## da quando l'hanno fiutato, rosso e pulsante quando sono qui (allora conta l'ondata dopo). Dal primo ululato c'è anche il tempo
## scritto. Dove non si caccia non si vede. È figlio della minimappa: ne segue la misura quando si ingrandisce.

const CALM := Ink.ICE
const SCENT := Color("ffab5e")
const HERE := Color("ff6b3d")
const TRACK := Color(0.0, 0.0, 0.0, 0.35)
const OUT := 5.0                       ## metà del filo, fuori dal bordo della minimappa (px)
const WIDTH := 2.8
const TICK := 0.2                      ## ogni quanto si ridisegna (s)
const BELOW := 32.0                    ## riga del tempo, sotto la minimappa
const ICON := 28.0
const FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const FONT_SIZE := 24

var _hunt: Hunt
var _next := 0.0
var _ink := Ink.new()


func _ready() -> void:
	hide()


## La caccia di questa mappa (null = non c'è).
func follow(hunt: Hunt) -> void:
	_hunt = hunt
	visible = hunt != null
	set_process(visible)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_instance_valid(_hunt):
		follow(null)
		return
	self_modulate.a = 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.006) if _hunt.phase == Hunt.Phase.HERE else 1.0
	_next -= delta
	if _next <= 0.0:
		_next = TICK
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_hunt):
		return
	var center := size * 0.5
	var radius := size.x * 0.5 + OUT
	var tint: Color = [CALM, SCENT, HERE][_hunt.phase]
	_ink.arc(center, radius, WIDTH + 1.4, 0.0, 1.0, TRACK)
	_ink.arc(center, radius, WIDTH, 0.0, _hunt.share(), tint)
	if _hunt.phase == Hunt.Phase.QUIET:
		_ink.draw(self)
		return
	var left := ceili(_hunt.seconds())
	var text := "%d:%02d" % [left / 60, left % 60]
	var wide := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
	var from := Vector2(center.x - (ICON + 6.0 + wide) * 0.5, size.y + BELOW)
	_ink.picture(preload("res://assets/ui/kit/kit_glow.tres"), Rect2(center.x - 70.0, from.y - 34.0, 140.0, 52.0), Color(Ink.NIGHT, 0.62))
	_ink.picture(Hunt.ICON, Rect2(from + Vector2(0.0, -FONT_SIZE * 0.36 - ICON * 0.5), Vector2.ONE * ICON), tint)
	_ink.draw(self)
	Ink.write(self, FONT, from + Vector2(ICON + 6.0, 0.0), text, FONT_SIZE, tint.lightened(0.3))
