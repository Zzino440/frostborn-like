extends Control
## La vita che sta tornando (cibo e cure, `Health.mend`): dopo il rosso, un tratto verde fin dove arriverà. Sta sopra
## `HealthBar`, sotto il gelo, e si vede solo mentre una cura fa effetto.

const GREEN := Color(0.62, 0.86, 0.55, 0.55)   ## quello dei numeri delle cure (DamageNumber)
const INSET := 2.0                     ## bordo della barra

var _health: Health


func _ready() -> void:
	_bind.call_deferred()              # il PG entra nell'albero dopo la HUD


func _bind() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player:
		_health = player.health
		_health.health_changed.connect(queue_redraw.unbind(2))


func _draw() -> void:
	if not _health or _health.mending() <= 0.0:
		return
	var long := (size.x - INSET * 2.0) / _health.max_health
	var gain := minf(_health.mending(), _health.limit() - _health.health)
	draw_rect(Rect2(INSET + long * _health.health, INSET, long * gain, size.y - INSET * 2.0), GREEN)
