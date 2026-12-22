extends Control
## Quello che lo schermo dice nello scontro: bordo rosso quando la vita è sotto LOW (pulsa piano, più forte più è bassa) e una
## freccia sul bordo verso chi ha colpito da fuori campo. Il bordo è una cornice a nove riquadri col centro vuoto: niente
## disegni trasparenti a tutto schermo.

const LOW := 0.25
const EDGE_PX := 150
const RED := Color(0.72, 0.09, 0.06)
const ARROW_TIME := 1.1
const ARROW_IN := 74.0                 ## distanza della freccia dal bordo dello schermo
const ARROWS := 3                      ## al massimo insieme

var _player: Node3D
var _border := NinePatchRect.new()
var _pulse: Tween
var _hits: Array[Dictionary] = []      ## {at: Vector3, left: float}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_border.texture = _frame()
	_border.draw_center = false
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_border.set_patch_margin(side, EDGE_PX)
	_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_border.modulate = Color(RED, 0.0)
	_border.z_index = -1              # sotto la vita e i pulsanti: il rosso non copre quello che serve leggere proprio adesso
	_border.hide()
	add_child(_border)
	set_process(false)


func bind(player: Node) -> void:
	_player = player
	player.health.health_changed.connect(_on_health_changed)
	player.health.damaged.connect(_on_damaged)
	_on_health_changed(player.health.health, player.health.max_health)


func _on_health_changed(health: float, max_health: float) -> void:
	var low := health > 0.0 and health < max_health * LOW
	if low == (_pulse != null):
		return
	if _pulse:
		_pulse.kill()
		_pulse = null
	if not low:
		var out := create_tween()
		out.tween_property(_border, ^"modulate:a", 0.0, 0.4)
		out.tween_callback(func() -> void: _border.visible = _pulse != null)
		return
	_border.show()
	_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(_border, ^"modulate:a", 0.85, 0.55)
	_pulse.tween_property(_border, ^"modulate:a", 0.45, 0.75)


func _on_damaged(_amount: float, from: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or from == Vector3.ZERO:
		return
	if not camera.is_position_behind(from) and get_rect().grow(-20.0).has_point(camera.unproject_position(from + Vector3.UP)):
		return                                    # si vede da dove è arrivato
	if _hits.size() >= ARROWS:
		_hits.pop_front()
	_hits.append({at = from, left = ARROW_TIME})
	set_process(true)


func _process(delta: float) -> void:
	for hit in _hits:
		hit.left -= delta
	_hits = _hits.filter(func(hit: Dictionary) -> bool: return hit.left > 0.0)
	set_process(not _hits.is_empty())
	queue_redraw()


## Una punta rossa verso chi ha colpito, sul bordo dello schermo dalla sua parte.
func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if _hits.is_empty() or not camera or not _player:
		return
	var middle := size * 0.5
	var right := camera.global_basis.x
	var up := camera.global_basis.y
	for hit in _hits:
		var to: Vector3 = hit.at - _player.global_position
		var way := Vector2(to.dot(right), -to.dot(up)).normalized()   # come si vede dall'alto, non proiettato: vale anche dietro la camera
		if way == Vector2.ZERO:
			continue
		var room := (size * 0.5 - Vector2.ONE * ARROW_IN) / way.abs().max(Vector2.ONE * 0.001)
		var tip := middle + way * minf(room.x, room.y)
		var side := way.orthogonal()
		var alpha: float = clampf(hit.left / (ARROW_TIME * 0.6), 0.0, 1.0)
		var points := PackedVector2Array([tip + way * 20.0, tip - way * 14.0 + side * 30.0, tip - way * 4.0, tip - way * 14.0 - side * 30.0])
		draw_colored_polygon(points, Color(0.86, 0.2, 0.13, alpha * 0.92))
		points.append(points[0])
		draw_polyline(points, Color(0.1, 0.02, 0.02, alpha * 0.8), 2.0, true)


## Cornice: piena sul bordo, sfuma verso l'interno (bianca, la tinta la dà il nodo).
static func _frame() -> Texture2D:
	var side := EDGE_PX * 2 + 2
	var image := Image.create_empty(side, side, false, Image.FORMAT_LA8)
	for y in side:
		for x in side:
			var gone := Vector2(maxf(EDGE_PX - minf(x, side - 1 - x), 0.0), maxf(EDGE_PX - minf(y, side - 1 - y), 0.0)).length() / EDGE_PX
			image.set_pixel(x, y, Color(1, 1, 1, clampf(pow(gone, 2.2), 0.0, 1.0) * 0.8))
	return ImageTexture.create_from_image(image)
