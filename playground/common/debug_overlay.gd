extends CanvasLayer
## Pannello prestazioni per il playground: FPS, tempo frame, draw call, memoria video, risoluzione.
## F3 mostra/nasconde. Si aggiorna due volte al secondo per essere leggibile.

@onready var _label: Label = $Label
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	var vp := get_viewport()
	_label.text = "FPS %d  (%.1f ms)\ndraw call %d   primitive %dk\nVRAM %d MB\n%s  %s" % [
		Engine.get_frames_per_second(),
		1000.0 / maxf(Engine.get_frames_per_second(), 1.0),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
		vp.get_visible_rect().size,
		ProjectSettings.get_setting("rendering/renderer/rendering_method"),
	]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		visible = not visible
