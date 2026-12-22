extends CanvasLayer
## Pannello prestazioni per il playground: FPS, tempo frame, draw call, memoria video, risoluzione.
## Si vede se è acceso «Mostra FPS» nelle Impostazioni (F3 lo cambia); fuori dal debug solo la riga degli FPS.
## Si aggiorna due volte al secondo per essere leggibile. Sta in basso a sinistra, sotto il joystick: in alto coprirebbe la
## vita e l'obiettivo.

@onready var _label: Label = $Label
var _t := 0.0


func _ready() -> void:
	if OS.is_debug_build():
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Settings.changed.connect(func(): visible = Settings.get_show_fps())
	visible = Settings.get_show_fps()


## Fotogrammi lenti nel log (solo debug, anche a overlay spento): durata e pipeline della GPU preparate al volo nel
## fotogramma (Godot le prepara la prima volta che disegna un materiale: sul telefono è il calo «solo la prima volta»).
const SPIKE_MS := 50.0
var _pipelines := 0


func _log_spike(delta: float) -> void:
	var now := 0
	for info in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		now += RenderingServer.get_rendering_info(info)
	if delta * 1000.0 > SPIKE_MS:
		print("PICCO %.0f ms: pipeline preparate al volo +%d, script %.1f ms, fisica %.1f ms, GPU %.1f ms" % [
			delta * 1000.0, now - _pipelines, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	_pipelines = now


func _process(delta: float) -> void:
	if OS.is_debug_build():
		_log_spike(delta)
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	var vp := get_viewport()
	if not OS.is_debug_build():
		_label.text = "FPS %d" % Engine.get_frames_per_second()
		return
	_label.text = "FPS %d (%.1f ms) · draw call %d · primitive %dk\nVRAM %d MB · %s %s" % [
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
		Settings.set_show_fps(not visible)
