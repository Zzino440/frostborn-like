class_name LiveView
extends TextureRect
## Un pezzo di mondo 3D dal vivo in un riquadro della UI: un `%Viewport` col mondo suo, ridisegnato 30 volte al secondo e solo
## quando si vede (docs/optimization.md). Lo usano il PG della schermata Eroe e il focolare del suo pannello.

const HZ := 30.0

var _wait := 0.0


func _ready() -> void:
	texture = %Viewport.get_texture()
	resized.connect(_fit)
	get_tree().root.size_changed.connect(_fit)
	visibility_changed.connect(_on_visibility_changed)
	set_process(false)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = maxf(_wait + 1.0 / HZ, 0.0)
		%Viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
	_wait = 0.0
	_fit.call_deferred()


## Ai pixel veri dello schermo, non a quelli della UI: altrimenti il riquadro verrebbe ingrandito e sgranato.
func _fit() -> void:
	if not is_inside_tree():
		return
	var px: Vector2 = size * get_viewport().get_final_transform().get_scale() * get_global_transform_with_canvas().get_scale()
	if px.x >= 1.0 and px.y >= 1.0:
		%Viewport.size = Vector2i(px.round())
