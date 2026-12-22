extends Control
## La parte gelata della vita, in fondo alla barra del PG (Health.frost, docs/world.md → «Il gelo»): ghiaccio sopra il
## rosso, che non si riempie finché non ci si scalda. Sta sopra `HealthBar` e si vede solo quando c'è del gelo.

const ICE := Color(0.62, 0.86, 0.95)
const EDGE := Color(0.93, 0.985, 1.0)
const CRACK := Color(0.27, 0.49, 0.63, 0.65)
const INSET := 2.0                     ## bordo della barra
const CRACKS := 9.0                    ## px tra una crepa e l'altra

var _shown := 0.0
var _box := StyleBoxFlat.new()


func _ready() -> void:
	_box.bg_color = ICE
	_box.corner_radius_top_right = 5
	_box.corner_radius_bottom_right = 5
	hide()
	_bind.call_deferred()              # il PG entra nell'albero dopo la HUD


func _bind() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player:
		player.health.health_changed.connect(func(_now: float, _most: float) -> void: _show_frost(player.health.frost))
		_show_frost(player.health.frost)


func _show_frost(amount: float) -> void:
	if is_equal_approx(amount, _shown):
		return
	_shown = amount
	visible = amount > 0.0
	queue_redraw()


func _draw() -> void:
	var long := (size.x - INSET * 2.0) * _shown
	var area := Rect2(size.x - INSET - long, INSET, long, size.y - INSET * 2.0)
	draw_style_box(_box, area)
	draw_line(area.position, Vector2(area.position.x, area.end.y), EDGE, 2.0)
	var x := area.end.x - CRACKS
	while x > area.position.x + 5.0:
		draw_line(Vector2(x, area.position.y + 1.0), Vector2(x - 4.0, area.end.y - 1.0), CRACK, 1.0)
		x -= CRACKS
