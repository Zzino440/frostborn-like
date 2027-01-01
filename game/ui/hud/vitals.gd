extends Control
## La vita del PG in alto a sinistra: una linea inclinata che si accorcia, con la punta accesa, e i numeri accanto. Quella persa resta
## chiara un attimo e poi rincorre la punta, come sulla barra dei nemici (TargetBar): si vede quanto ha tolto il colpo. Sulla stessa
## linea: verde quella che sta tornando (cibo e cure, `Health.mending`), ghiaccio in fondo quella gelata, che non si riempie finché non
## ci si scalda (`Health.frost`, docs/world.md → «Il gelo»). Sotto, un filo per la scorza della via di Hagall (`BattleRunes.rind`): si
## riempie in dieci secondi senza danni, piena brilla e para metà del prossimo colpo. L'anello del livello, a sinistra, è FameBar.
## Un disegno per tutte le linee; si ridisegna solo quando qualcosa cambia. L'ombra morbida dietro è Root/Shade, nella scena dell'HUD.

const LINE := Rect2(60.0, 12.0, 286.0, 9.0)
const SLANT := 5.0
const TIP := Color("ffe9d8")
const GREEN := Color(0.62, 0.86, 0.55, 0.75)   ## quello dei numeri delle cure (DamageNumber)
const FROST := Color(0.62, 0.86, 0.95)
const FROST_EDGE := Color(0.93, 0.985, 1.0)
const CRACK := Color(0.27, 0.49, 0.63, 0.65)
const CRACKS := 11.0                   ## fra una crepa del ghiaccio e l'altra
const LOST_WAIT := 0.45                ## secondi in cui la parte persa resta lì, dal colpo più recente…
const LOST_TIME := 0.35                ## …e in cui raggiunge la punta
const RIND_TOP := 6.0                  ## sotto la linea della vita
const RIND_FULL := Color(0.80, 0.93, 1.0)
const RIND_FILLING := Color(0.45, 0.62, 0.70, 0.9)
const RIND_STEP := 0.01
const NUMBERS := Vector2(362.0, 26.0)
const NOW_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const MOST_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-Medium.ttf")
const GLOW := preload("res://assets/ui/kit/kit_glow.tres")

var _health: Health
var _runes: Node
var _now := 1.0                        ## parte della vita che c'è
var _ghost := 1.0                      ## fin dove arriva quella appena persa
var _losing: Tween
var _rind := -1.0                      ## scorza disegnata; -1 = non si ha quel passo della via
var _flash := 0.0:                     ## lampo quando la scorza si riempie o si spezza
	set(value):
		_flash = value
		queue_redraw()
var _ink := Ink.new()


func _ready() -> void:
	set_process(false)


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_health = player.health
	_now = _health.health / _health.max_health
	_ghost = _now
	_health.health_changed.connect(_on_health_changed)
	_health.damaged.connect(_on_damaged)
	_runes = player.runes
	_runes.rind_broken.connect(_blink)
	Progress.changed.connect(_look_for_rind)
	_look_for_rind()
	queue_redraw()


## Un colpo: la vita che c'era resta accesa e poi rincorre la punta. Il gelo e un vestito che cambia il massimo non lasciano scia.
func _on_damaged(amount: float, _from: Vector3) -> void:
	_now = _health.health / _health.max_health
	_ghost = clampf(_now + amount / _health.max_health, _ghost, 1.0)   # un colpo dopo l'altro: la scia parte dal primo
	if _losing:
		_losing.kill()
	_losing = create_tween()
	_losing.tween_interval(LOST_WAIT)
	_losing.tween_method(func(value: float) -> void:
		_ghost = value
		queue_redraw(), _ghost, _now, LOST_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _on_health_changed(health: float, max_health: float) -> void:
	_now = health / max_health
	if not _losing or not _losing.is_running():
		_ghost = _now
	queue_redraw()


func _look_for_rind() -> void:
	var has_rind := Progress.has_step(&"hagall_rind")
	set_process(has_rind)
	if not has_rind and _rind >= 0.0:
		_rind = -1.0
		queue_redraw()


func _process(_delta: float) -> void:
	var now: float = _runes.rind
	if absf(now - _rind) < RIND_STEP and (now < 1.0 or _rind >= 1.0):
		return
	var grown := now >= 1.0 and _rind < 1.0 and _rind >= 0.0
	_rind = now
	queue_redraw()
	if grown:
		_blink()


func _blink() -> void:
	create_tween().tween_property(self, ^"_flash", 0.0, 0.45).from(1.0)


func _draw() -> void:
	if not _health:
		return
	var share := _health.health / _health.max_health
	var full := LINE.size.x * share
	_ink.life(LINE, SLANT, share, _ghost)
	if _health.mending() > 0.0:
		var gain := minf(_health.mending(), _health.limit() - _health.health) / _health.max_health
		_ink.bar(Rect2(LINE.position + Vector2(full, 0.0), Vector2(LINE.size.x * gain, LINE.size.y)), SLANT, GREEN)
	if _health.frost > 0.0:
		_ink_frost(LINE.size.x * _health.frost)
	if _health.health > 0.0:
		var tip := LINE.position + Vector2(full, LINE.size.y)
		_ink.picture(GLOW, Rect2(tip + Vector2(SLANT * 0.5 - 15.0, -LINE.size.y * 0.5 - 13.0), Vector2(30.0, 26.0)), Color(1.0, 0.68, 0.45, 0.85))
		_ink.line(tip + Vector2(SLANT + 0.6, -LINE.size.y - 1.5), tip + Vector2(-0.8, 1.5), 2.0, TIP)
	if _rind >= 0.0:
		var under := Rect2(LINE.position + Vector2(-2.0, LINE.size.y + RIND_TOP), Vector2(LINE.size.x, 3.0))
		_ink.bar(under, 1.6, Ink.BACK)
		_ink.bar(Rect2(under.position, Vector2(under.size.x * clampf(_rind, 0.0, 1.0), 3.0)), 1.6, RIND_FULL if _rind >= 1.0 else RIND_FILLING)
		if _flash > 0.0:
			_ink.bar(under.grow(2.0), 3.0, Color(1.0, 1.0, 1.0, _flash * 0.7))
	_ink.draw(self)
	var now := str(ceili(_health.health))
	Ink.write(self, NOW_FONT, NUMBERS, now, 26)
	Ink.write(self, MOST_FONT, NUMBERS + Vector2(NOW_FONT.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 5.0, 0.0),
			"/ %d" % ceili(_health.max_health), 18, Ink.DIM)


## La parte gelata, in fondo alla linea: ghiaccio con le crepe.
func _ink_frost(long: float) -> void:
	var from := LINE.end.x - long
	_ink.bar(Rect2(from, LINE.position.y, long, LINE.size.y), SLANT, FROST)
	var x := LINE.end.x - CRACKS
	while x > from + 5.0:
		_ink.line(Vector2(x + SLANT * 0.4, LINE.position.y + 1.0), Vector2(x - 4.0, LINE.end.y - 1.0), 1.0, CRACK)
		x -= CRACKS
	_ink.line(Vector2(from + SLANT, LINE.position.y), Vector2(from, LINE.end.y), 2.0, FROST_EDGE)
