extends Control
## La scorza della via di Hagall, filo sotto la barra della vita: si riempie in dieci secondi senza danni, piena brilla e para metà
## del prossimo colpo (BattleRunes.rind); parando si spezza. Senza quel passo della via non si vede.

const FULL := Color(0.80, 0.93, 1.0)
const FILLING := Color(0.45, 0.62, 0.70, 0.9)
const TRACK := Color(0.04, 0.055, 0.067, 0.55)
const STEP := 0.01                     ## si ridisegna solo quando cambia di tanto

var _runes: Node
var _shown := -1.0
var _flash := 0.0:                     ## lampo quando si riempie o si spezza
	set(value):
		_flash = value
		queue_redraw()


func _ready() -> void:
	hide()
	_bind.call_deferred()              # il PG entra nell'albero dopo la HUD


func _bind() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if not player:
		return
	_runes = player.runes
	_runes.rind_broken.connect(_blink)
	Progress.changed.connect(_update)
	_update()


func _update() -> void:
	visible = Progress.has_step(&"hagall_rind")
	set_process(visible)


func _process(_delta: float) -> void:
	if not _runes or (absf(_runes.rind - _shown) < STEP and (_runes.rind < 1.0 or _shown >= 1.0)):
		return
	var grown: bool = _runes.rind >= 1.0 and _shown < 1.0 and _shown >= 0.0
	_shown = _runes.rind
	queue_redraw()
	if grown:
		_blink()


func _blink() -> void:
	create_tween().tween_property(self, ^"_flash", 0.0, 0.45).from(1.0)


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_rect(area, TRACK)
	area.size.x *= clampf(_shown, 0.0, 1.0)
	draw_rect(area, FULL if _shown >= 1.0 else FILLING)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2(-3.0, -3.0), size + Vector2(6.0, 6.0)), Color(1.0, 1.0, 1.0, _flash * 0.7))
