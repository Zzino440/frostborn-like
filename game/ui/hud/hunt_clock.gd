extends Control
## Quanto manca al branco (Hunt), attorno alla minimappa: un filo di ghiaccio che si consuma da quando si entra in una terra; ambra
## da quando l'hanno fiutato, rosso e pulsante quando sono qui (allora conta l'ondata dopo). Dal primo ululato c'è anche il tempo
## scritto. Dove non si caccia non si vede. È figlio della minimappa: ne segue la misura quando si ingrandisce.

const CALM := Color("8fd6f2")
const SCENT := Color("e3a24a")
const HERE := Color("ff6b3d")
const TRACK := Color(0.0, 0.0, 0.0, 0.38)
const GLASS := Color(0.11, 0.141, 0.169, 0.82)
const OUT := 8.5                       ## metà del filo, fuori dal bordo della minimappa (px)
const WIDTH := 5.0
const TICK := 0.2                      ## ogni quanto si ridisegna (s)
const PILL := Vector2(92.0, 38.0)
const PILL_AT := 16.0                  ## sotto la minimappa
const ICON := 26.0
const FONT := 22

var _hunt: Hunt
var _next := 0.0
var _box := StyleBoxFlat.new()


func _ready() -> void:
	_box.bg_color = GLASS
	_box.set_corner_radius_all(int(PILL.y * 0.5))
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
	draw_arc(center, radius, 0.0, TAU, 96, TRACK, WIDTH, true)
	draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * _hunt.share(), 96, tint, WIDTH, true)
	if _hunt.phase == Hunt.Phase.QUIET:
		return
	var pill := Rect2(Vector2(center.x - PILL.x * 0.5, size.y + PILL_AT), PILL)
	draw_style_box(_box, pill)
	draw_texture_rect(Hunt.ICON, Rect2(pill.position + Vector2(9.0, (PILL.y - ICON) * 0.5), Vector2.ONE * ICON), false, tint)
	var left := ceili(_hunt.seconds())
	var font := get_theme_default_font()
	draw_string(font, pill.position + Vector2(41.0, PILL.y * 0.5 + font.get_ascent(FONT) * 0.5 - 2.0), "%d:%02d" % [left / 60, left % 60],
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT, tint.lightened(0.25))
