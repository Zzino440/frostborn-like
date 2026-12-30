extends Control
## Schermata del titolo, la prima cosa che si vede: «Continua» con a che punto si era (livello, soprannome, giornate, Forza),
## «Nuova partita», «Carica partita» (se ce n'è un'altra), Impostazioni e Riconoscimenti. Intanto la scena di gioco si carica in sottofondo; l'immagine è la stessa
## della schermata di caricamento: premuto «Continua» spariscono solo i pulsanti e arriva la barra.
## Prove e strumenti che aprono `main.tscn` da soli non passano di qui; `-- --new-game` e la sonda delle prestazioni saltano il titolo.

const GAME := "res://game/main/main.tscn"
const HOME := "res://data/places/place_base.tres"
const LOADING := preload("res://game/ui/loading/loading_screen.tscn")
const SHARE := 0.4                             ## quanta barra tocca al caricamento della scena; il resto è di LoadingScreen.cover
const GAME_TITLE := "Senza nome"               ## provvisorio: si cambia solo qui
const MOTTO := "Un nome si guadagna."
const MUSIC := "res://assets/audio/music/title/music_title_a_v01.ogg"   ## finché non c'è: il brano della mappa del mondo
const FADE := 0.35
const ZOOM := 1.06                             ## l'immagine respira: si avvicina piano e torna
const ZOOM_TIME := 24.0

var _leaving := false
var _save := {}                                ## la partita da continuare (vuota = nessuna)
## Carica il gioco. Un filo nostro e non `load_threaded_request`: con quello Godot 4.7 divide il lavoro fra più fili e ogni tanto due
## si aspettano a vicenda, con la barra ferma per sempre (docs/optimization.md → «Avvio fermo sulla barra»).
var _loader := Thread.new()


func _enter_tree() -> void:
	if ResourceLoader.exists(MUSIC):
		$Music.tracks = [load(MUSIC)] as Array[AudioStream]


func _ready() -> void:
	%GameTitle.text = GAME_TITLE
	%Motto.text = MOTTO
	%Continue.pressed.connect(_open_game)
	%NewGame.pressed.connect(_on_new_game)
	%Settings.pressed.connect(%SettingsPanel.show)
	%Credits.pressed.connect(%CreditsPanel.show)
	%Confirm.confirmed.connect(_start_new)
	%Load.pressed.connect(%GamesDialog.open)
	%GamesDialog.chosen.connect(_open_other)
	%SettingsPanel.in_title = true
	for window: Control in [%SettingsPanel, %CreditsPanel]:
		window.visibility_changed.connect(_show_menu)
	if OS.get_cmdline_user_args().has("--new-game") or (OS.is_debug_build() and FileAccess.file_exists("user://perf_probe")):
		_open_game()
		return
	_show_save()
	resized.connect(_center_art)
	_center_art()
	var tween := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_property(%Art, ^"scale", Vector2.ONE * ZOOM, ZOOM_TIME)
	tween.tween_property(%Art, ^"scale", Vector2.ONE, ZOOM_TIME)


## Il filo parte dal primo fotogramma e non da `_ready`: prima i sistemi finiscono con la partita appena letta, chiamate differite
## comprese (es. un'impresa da premiare). Lì possono caricare un pezzo della base: col filo già al lavoro si aspetterebbero a vicenda.
func _process(_delta: float) -> void:
	set_process(false)
	_loader.start(_load_game)


## Il gioco e la mappa da cui si riparte: caricata poi, fermerebbe la barra. Le altre mappe si caricano andandoci.
func _load_game() -> PackedScene:
	var game := load(GAME) as PackedScene
	var place := PlaceData.of_save(_save)
	var _map: PackedScene = (place if place else load(HOME) as PlaceData).map_scene   # resta in memoria: la tiene il luogo
	return game


## Zoom dal centro e fiocchi su tutta la larghezza, qualunque sia lo schermo.
func _center_art() -> void:
	%Art.pivot_offset = size / 2.0
	%Snow.position = Vector2(size.x / 2.0, size.y / 2.0)
	%Snow.emission_rect_extents = size / 2.0


## «Continua» c'è solo con un salvataggio che si legge; leggerlo dà già a ogni sistema il suo stato, da qui livello e giornate.
func _show_save() -> void:
	var data := SaveGame.load_data()
	_save = data
	%Continue.visible = not data.is_empty()
	%Summary.visible = not data.is_empty()
	%NewGame.theme_type_variation = &"AccentButton" if data.is_empty() else &"SecondaryButton"
	%Newer.visible = SaveGame.is_newer()
	%Load.visible = SaveGame.enabled and SaveGame.games().any(func(game: Dictionary) -> bool: return game.path != SaveGame.path)
	if data.is_empty():
		return
	var power: int = Progress.level
	for item in SaveGame.gear_of(data):
		power += item.power
	var epithet: String = Progress.call(&"epithet") if Progress.has_method(&"epithet") else ""
	%Summary.text = "Livello %d%s\nGiornata %d · Forza %d" % [Progress.level, " · " + epithet if epithet else "", Seasons.days + 1, power]


## Sotto un pannello a tutto schermo resta solo l'immagine: le scritte del menu si leggerebbero in trasparenza dietro le sue.
func _show_menu() -> void:
	%Menu.visible = not (%SettingsPanel.visible or %CreditsPanel.visible)


## Con una partita già cominciata si chiede conferma; senza, si parte.
func _on_new_game() -> void:
	if SaveGame.enabled and SaveGame.has_save():
		%Confirm.show()
	else:
		_start_new()


func _start_new() -> void:
	_open_game(func() -> void:
		SaveGame.start_another()
		_save = {})


func _open_other(file: String) -> void:
	_open_game(func() -> void: _save = SaveGame.open(file))


## `switch` cambia partita. Solo a filo finito: dare ai sistemi il loro stato può caricare risorse, e i due si aspetterebbero a vicenda.
func _open_game(switch := Callable()) -> void:
	if _leaving:
		return
	_leaving = true
	var tween := create_tween().set_parallel()
	tween.tween_property(%Menu, ^"modulate:a", 0.0, FADE)
	tween.tween_property(%Shade, ^"modulate:a", 0.0, FADE)
	tween.tween_property(%Art, ^"scale", Vector2.ONE, FADE)
	%Menu.propagate_call(&"set_mouse_filter", [Control.MOUSE_FILTER_IGNORE])
	var screen := LOADING.instantiate() as LoadingScreen   # la stessa schermata e la stessa barra che poi continuano nel gioco
	screen.layer = 1
	add_child(screen)
	$Music.set_silenced(true)
	var parts := Array(ResourceLoader.get_dependencies(GAME)).map(func(part: String) -> String: return part.get_slice("::", 2))
	while tween.is_running() or not _loader.is_started() or _loader.is_alive():
		screen.follow(SHARE * parts.filter(ResourceLoader.has_cached).size() / parts.size())   # quanti pezzi della scena sono pronti
		await get_tree().process_frame
	var game: PackedScene = _loader.wait_to_finish()
	if switch.is_valid():
		MessageLog.lines.clear()   # il Diario di quest'altra partita non racconta quella di prima
		switch.call()
		await get_tree().process_frame   # le chiamate differite dei sistemi, come in _process
		_loader.start(_load_game)        # il gioco c'è già: manca la mappa di quest'altra partita
		while _loader.is_alive():
			await get_tree().process_frame
		_loader.wait_to_finish()
	LoadingScreen.carried = SHARE
	screen.follow(SHARE)
	await get_tree().process_frame
	get_tree().change_scene_to_packed(game)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()


## Indietro (o Esc) chiude quello che è aperto; dal menu, sul telefono, esce dal gioco.
func _go_back() -> void:
	for window: Control in [%Confirm, %GamesDialog, %SettingsPanel, %CreditsPanel]:
		if window.visible:
			window.hide()
			return
	if OS.has_feature("mobile") and not _leaving:
		get_tree().quit()
