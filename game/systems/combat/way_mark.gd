class_name WayMark
extends Sprite3D
## La runa di Týr accesa su un nemico attraversato schivando (via di Týr, Marchio): il prossimo colpo su di lui fa di più e la
## spegne. Sta sul corpo e muore con lui; attraversandolo di nuovo il tempo riparte.

const NODE := ^"WayMark"
const GLYPH := preload("res://assets/ui/runes/rune_tiwaz.svg")
const GOLD := Color(1.0, 0.76, 0.34)
const SIDE := 0.85                     ## metri

var _left := 0.0


static func put(body: Node3D, seconds: float) -> void:
	var me := body.get_node_or_null(NODE) as WayMark
	if not me:
		me = WayMark.new()
		me.name = String(NODE)
		body.add_child(me)
		me.position = Vector3.UP * Health.of(body).bar_height * 0.55
		me.create_tween().tween_property(me, ^"pixel_size", SIDE / GLYPH.get_height(), 0.28).from(SIDE * 2.4 / GLYPH.get_height()) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	me._left = seconds


## C'era: il colpo la consuma.
static func take(body: Node) -> bool:
	var me := body.get_node_or_null(NODE) as WayMark
	if not me or me.is_queued_for_deletion():
		return false
	Burst.spawn(body.get_parent(), me.global_position, {count = 14, color = GOLD, size = 0.16, speed = 3.6, seconds = 0.45, fall = -1.0, glow = true})
	me.queue_free()
	return true


func _init() -> void:
	texture = GLYPH
	modulate = GOLD
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	render_priority = 8
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_left -= delta
	modulate.a = clampf(_left * 2.0, 0.0, 1.0) * (0.82 + 0.18 * sin(_left * 7.0))
	if _left <= 0.0 or not Health.of(get_parent()).is_alive():
		queue_free()
