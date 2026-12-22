extends Node
## Lo carica solo l'override.cfg di tools/godot/godot_bg.sh: la finestra parte ridotta a icona e qui si apre dietro a tutte le
## altre, senza prendere il focus. Se il gioco non l'ha lanciato lo script (F5 dell'utente nel frattempo) si apre normale.
func _init() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not OS.has_environment("GODOT_BACKGROUND"):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
		DisplayServer.window_set_position(screen.position + (screen.size - DisplayServer.window_get_size()) / 2)
		DisplayServer.window_move_to_foreground()
		return
	OS.create_process(ProjectSettings.globalize_path("res://.godot/background_window.exe"),
			[str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))])
	# Si aspetta che sia aperta: chi ne cambia la misura mentre è un'icona salva foto della larghezza sbagliata.
	for i in 200:
		DisplayServer.process_events()
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_MINIMIZED:
			break
		OS.delay_msec(10)
