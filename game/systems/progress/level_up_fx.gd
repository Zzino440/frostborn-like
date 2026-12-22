extends Node3D
## Il momento del livello nuovo, addosso al PG: una colonna di luce calda, scintille che salgono, un anello che si allarga a
## terra. Due secondi, non ferma niente; poi si toglie da sé. Lo mette FameBar; il suono è in EventSounds, in fila con gli altri.

const TIME := 2.0
const GOLD := Color(1.0, 0.78, 0.48)
const RING := Vector2(1.0, 4.2)        ## diametro dell'anello all'inizio e alla fine (m)

var _ring := TargetRing.new()


func _ready() -> void:
	add_child(_ring)
	_ring.set_color(GOLD)
	_ring.follow_body(get_parent() as Node3D, RING.x)
	$Sparks.restart()
	var column := $Column as MeshInstance3D
	var tween := create_tween().set_parallel()
	tween.tween_method(func(fade: float) -> void: column.set_instance_shader_parameter(&"fade", fade), 0.0, 1.0, 0.18)
	tween.tween_property($Light, ^"light_energy", 3.2, 0.18).from(0.0)
	tween.tween_property(_ring, ^"scale", Vector3(RING.y, TargetRing.SIZE, RING.y) / TargetRing.SIZE, 0.9) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(alpha: float) -> void: _ring.set_color(Color(GOLD, alpha)), 1.0, 0.0, 0.9)
	tween.chain().tween_method(func(fade: float) -> void: column.set_instance_shader_parameter(&"fade", fade), 1.0, 0.0, TIME - 0.9)
	tween.tween_property($Light, ^"light_energy", 0.0, TIME - 0.9)
	get_tree().create_timer(TIME, false).timeout.connect(queue_free)
