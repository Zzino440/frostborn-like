class_name StoryStage
extends CanvasLayer
## Le parole della storia sopra il gioco (docs/progression.md → «La storia»): cartelli a schermo pieno che fermano il mondo
## (prologo, pietre di Ásta, finale col nome da scrivere) e i sussurri, una riga in basso che non ferma niente. È figlio
## dell'autoload Saga: resta quando la scena si ricarica. Un tocco va avanti, «Salta» o Esc chiudono tutto.

signal closed

const PROLOGUE: Array[Dictionary] = [
	{text = "Quattro re non vollero essere dimenticati.\nSi chiusero vivi nei tumuli, coi nomi degli altri.", seconds = 3.2},
	{text = "Chi resta senza nome non muore.\nCammina.", seconds = 2.4},
	{text = "Stamattina ti sei svegliato senza il tuo.\nFattene uno.", seconds = 3.0},
]
const FALL: Array[Dictionary] = [
	{text = "L'elmo rotola fino ai tuoi piedi.\nDentro non c'è nessuno."},
	{text = "Il quarto re si alzò, aprì la porta da dentro\ne posò il suo nome sulla soglia,\nperché gli altri potessero riprendersi i loro."},
	{text = "Poi camminò fino a un cerchio di pietre fredde\ne si addormentò.\nEri tu."},
	{text = "Quel nome non lo rivuole nessuno. Nemmeno tu.\nHo lo scalpello in mano da un pezzo: dimmi il prossimo."},
]
const FALL_PAUSE := 2.6                 ## secondi per vederlo cadere, prima del buio
const LAST_WORDS := "Sotto il quarto tumulo la scala scende ancora.\nNessuno sa quanto. Adesso però sanno chi ci va."
## Nomi proposti a chi non ne ha uno pronto.
const NAMES: Array[String] = ["Eirik", "Sigrid", "Halvard", "Runa", "Torsten", "Ingrid", "Leif", "Solveig", "Ivar", "Freydis",
		"Orm", "Hilda", "Sverre", "Thora", "Ulf", "Liv"]
const NAME_MIN := 2
const NAME_MAX := 16
const FADE := 0.45
const WHISPER_FADE := 0.4
const CAMERA_WAKE := 6.0                        ## distanza della camera quando si riaprono gli occhi, poi torna la sua

var _tapped := false
var _skipped := false
var _on := false                                ## un cartello copre lo schermo
var _paused_here := false
var _asking := false                            ## si sta già chiedendo il nome
var _lines: Array[String] = []                  ## sussurri in coda
var _whispering := false
var _stale := false                              ## il sussurro in vista è della partita di prima

@onready var _veil: Control = %Veil


func _ready() -> void:
	_veil.hide()
	%Whisper.modulate.a = 0.0
	_veil.gui_input.connect(_on_veil_input)
	%Skip.pressed.connect(_skip)
	%NameEdit.text_changed.connect(_on_name_changed)
	%NameEdit.text_submitted.connect(func(_text: String) -> void: _confirm_name())
	%Carve.pressed.connect(_confirm_name)
	%Others.pressed.connect(_suggest)


# --- scene ----------------------------------------------------------------

## Partita nuova: tre cartelli sul nero (meno di 12 secondi), poi si aprono gli occhi accanto al fuoco spento.
func prologue() -> void:
	_open(1.0, true)
	for card in PROLOGUE:
		if not _skipped:
			await _show(card)
	var camera := get_viewport().get_camera_3d()
	if camera and &"distance" in camera:
		var usual: float = camera.get(&"distance")
		camera.set(&"distance", CAMERA_WAKE)
		create_tween().tween_property(camera, ^"distance", usual, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _close(1.4)
	Saga.tell(&"wake")


## Una pietra di Ásta: il titolo, le sue righe che compaiono come incise, quante se ne sono lette.
func show_stone(stone: StoneData) -> void:
	_open(0.86, false)
	var words := stone.text
	if stone.place == Saga.HOME and Saga.hero_name:
		words = "%s.\nQui c'era un nome grattato via. Adesso ce n'è uno inciso a fondo." % Saga.hero_name
	await _show({caption = stone.title, text = words, emblem = true,
			hint = "Pietre lette %d di %d" % [Saga.stones.size(), Saga.all_stones().size()]})
	await _close(0.35)


## Il Senza Nome è caduto: l'elmo, la risposta, il nome da scegliere. Il bottino resta lì: a casa si torna coi propri piedi.
func fall_of_the_nameless() -> void:
	await get_tree().create_timer(FALL_PAUSE).timeout
	if not _in_game():                            # nel frattempo si è tornati al titolo: lo si chiede a casa
		return
	await ask_who_you_are()
	Saga.tell(&"home_named")


## Le ultime parole di Ásta sopra il silenzio, poi il nome. Una volta sola, anche se lo chiedono insieme la caduta del re e il
## risveglio a casa di chi è caduto con lui.
func ask_who_you_are() -> void:
	if _asking or Saga.ending != Saga.Ending.NONE:
		return
	_asking = true
	var music := AudioServer.get_bus_index(&"Music")
	var was_mute := AudioServer.is_bus_mute(music)
	AudioServer.set_bus_mute(music, true)
	_open(1.0, false)
	for card in FALL:
		await _show(card)
	Saga.set_name_chosen(await _ask_name())
	AudioServer.set_bus_mute(music, was_mute)
	await _show({caption = "Inciso sulla pietra davanti a casa", text = Saga.hero_name, big = true})
	await _close(1.0)
	_asking = false


## Tornati a casa col nome: la saga intera, strofa per strofa, e l'invito a scendere ancora.
func sing() -> void:
	await calm()
	if Saga.ending != Saga.Ending.NAMED:
		return
	_open(1.0, true)
	for data in Saga.chapters():
		if _skipped:
			break
		var lines: Array[String] = []
		for i in data.lines.size():
			lines.append(Saga.verse(data, i))
		await _show({caption = data.title, text = "\n".join(lines), seconds = 6.5})
	_skipped = false
	await _show({caption = "La saga di %s" % Saga.hero_name, text = LAST_WORDS})
	Saga.ending = Saga.Ending.SUNG
	SaveGame.save_soon()
	await _close(1.0)


# --- cartelli -------------------------------------------------------------

## Aspetta che si veda il gioco: niente caricamento, cartello o pannello (la schermata della morte) davanti.
func calm() -> void:
	while _hidden():
		await get_tree().create_timer(0.3).timeout


## Partita nuova o ricaricata: i sussurri in coda, e quello che aspetta sotto un pannello, erano di quella di prima.
func forget() -> void:
	MessageLog.lines.clear()
	_lines.clear()
	_stale = true


## Copre lo schermo e ferma il mondo. `skippable` = col pulsante «Salta».
func _open(darkness: float, skippable: bool) -> void:
	_close_panels()
	_on = true
	_skipped = false
	%Dark.color.a = darkness
	%Card.modulate.a = 0.0
	%NameBox.hide()
	%Skip.visible = skippable
	_veil.modulate.a = 1.0
	_veil.show()
	if not get_tree().paused:
		get_tree().paused = true
		_paused_here = true


func _close(seconds: float) -> void:
	%Skip.hide()
	_close_panels()                              # il tasto Indietro del telefono può averne aperto uno qui sotto
	if _paused_here:
		get_tree().paused = false
		_paused_here = false
	var tween := create_tween()
	tween.tween_property(_veil, ^"modulate:a", 0.0, seconds)
	await tween.finished
	_veil.hide()
	_on = false
	closed.emit()


func _close_panels() -> void:
	var scene := get_tree().current_scene
	var hud := scene.get_node_or_null(^"Hud") if scene else null
	if hud and hud.has_method(&"close_panels"):
		hud.close_panels()


## Un cartello: {text, caption, seconds (senza = aspetta un tocco), hint, emblem, big}.
func _show(card: Dictionary) -> void:
	%Caption.text = card.get("caption", "")
	%Caption.visible = %Caption.text != ""
	%Emblem.visible = card.get("emblem", false)
	var letters := 96 if card.get("big", false) else 34
	%Words.text = _balanced(card.text, %Words, letters, %Card.size.x)
	%Words.add_theme_font_size_override(&"font_size", letters)
	%Words.add_theme_color_override(&"font_color", Color("8fd6f2") if card.get("big", false) else Color("ece4d2"))
	var waits: bool = not card.has("seconds")
	%Hint.text = card.get("hint", "")
	%Tap.visible = waits
	%NameBox.hide()
	%Card.show()
	%Words.visible_ratio = 0.0
	_tapped = false
	var tween := create_tween()
	tween.tween_property(%Card, ^"modulate:a", 1.0, FADE)
	tween.parallel().tween_property(%Words, ^"visible_ratio", 1.0, clampf(card.text.length() * 0.016, 0.5, 2.0))
	await _wait(INF if waits else card.seconds)
	if tween.is_running():                       # primo tocco mentre si scrive: le righe intere, poi si aspetta il secondo
		tween.kill()
		%Card.modulate.a = 1.0
		%Words.visible_ratio = 1.0
		_tapped = false
		await _wait(INF if waits else card.seconds)
	var out := create_tween()
	out.tween_property(%Card, ^"modulate:a", 0.0, FADE * 0.7)
	await out.finished


## Una riga più larga di `most` si spezza a metà, sullo spazio più vicino: mai una parola sola a capo.
func _balanced(text: String, label: Label, letters: int, most: float) -> String:
	var font := label.get_theme_font(&"font")
	var out := PackedStringArray()
	for line in text.split("\n"):
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > most:
			var middle := line.length() / 2
			var before := line.rfind(" ", middle)
			var after := line.find(" ", middle)
			var cut := after if before < 0 or (after >= 0 and after - middle < middle - before) else before
			if cut > 0:
				line = line.left(cut) + "\n" + line.substr(cut + 1)
		out.append(line)
	return "\n".join(out)


## Fino al tocco, a «Salta» o a `seconds`.
func _wait(seconds: float) -> void:
	var left := seconds
	while not _tapped and not _skipped and left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		if _paused_here and not get_tree().paused:   # tornando da un'altra app il gioco riparte da solo: qui no
			get_tree().paused = true


func _on_veil_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if (event is InputEventScreenTouch and event.pressed) or (click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT):
		_tapped = true


func _input(event: InputEvent) -> void:
	if not _on:
		return
	var key := event as InputEventKey
	if not key or %NameBox.visible:
		return
	if key.pressed and not key.echo:
		if key.keycode == KEY_ESCAPE and %Skip.visible:
			_skip()
		elif key.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			_tapped = true
	get_viewport().set_input_as_handled()          # sotto un cartello i tasti del gioco non contano


func _skip() -> void:
	_skipped = true


## Il tasto Indietro del telefono salta il cartello, come «Salta»; dove non si salta va avanti, come un tocco.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or not _on:
		return
	if %Skip.visible:
		_skip()
	elif not %NameBox.visible:
		_tapped = true


# --- il nome --------------------------------------------------------------

## Chiede il nome (2–16 lettere) e lo restituisce. In alto, così la tastiera del telefono non lo copre.
func _ask_name() -> String:
	%Card.hide()
	%NameBox.modulate.a = 0.0
	%NameBox.show()
	%NameEdit.text = ""
	_on_name_changed("")
	_suggest()
	create_tween().tween_property(%NameBox, ^"modulate:a", 1.0, FADE)
	var chosen: String = await _named
	%NameBox.hide()
	return chosen


signal _named(chosen: String)


func _suggest() -> void:
	var pool := NAMES.duplicate()
	pool.shuffle()
	for i in %Suggestions.get_child_count() - 1:
		var button := %Suggestions.get_child(i) as Button
		button.text = pool[i]
		if button.pressed.is_connected(_take_name):
			button.pressed.disconnect(_take_name)
		button.pressed.connect(_take_name.bind(pool[i]))


func _take_name(suggested: String) -> void:
	%NameEdit.text = suggested
	_on_name_changed(suggested)


func _on_name_changed(text: String) -> void:
	var clean := clean_name(text)
	if clean != text:
		var caret: int = %NameEdit.caret_column
		%NameEdit.text = clean
		%NameEdit.caret_column = mini(caret, clean.length())
	%Carve.disabled = clean.strip_edges().length() < NAME_MIN


func _confirm_name() -> void:
	var chosen: String = clean_name(%NameEdit.text).strip_edges()
	if chosen.length() >= NAME_MIN:
		_named.emit(chosen)


## Lettere (anche accentate), spazi, apostrofi e trattini, al massimo NAME_MAX.
static func clean_name(text: String) -> String:
	var out := ""
	for letter in text:
		if letter.to_upper() != letter.to_lower() or letter in [" ", "'", "’", "-"]:
			out += letter
	return out.strip_edges(true, false).left(NAME_MAX)


# --- sussurri -------------------------------------------------------------

## Una riga di Ásta in basso, senza fermare niente: una alla volta, quando si può leggere.
func whisper(line: String) -> void:
	MessageLog.add(null, "Una voce", line)
	_lines.append(line)
	_next_whisper.call_deferred()


## Una riga di storia è a schermo in questo momento.
func is_whispering() -> bool:
	return %Whisper.modulate.a > 0.0


func _next_whisper() -> void:
	if _whispering or _lines.is_empty():
		return
	_whispering = true
	await calm()
	while _announcing():
		await get_tree().create_timer(0.3).timeout
	_stale = false
	var line: String = "" if _lines.is_empty() else _lines.pop_front()
	%WhisperText.text = _balanced(line, %WhisperText, %WhisperText.get_theme_font_size(&"font_size"), %WhisperText.size.x)
	var left := maxf(3.6, line.length() * 0.062) if line else 0.0
	while left > 0.0 and not _stale:              # un pannello sopra (il dono del re, il bottino): sparisce e torna dopo
		await _fade_whisper(1.0)
		while left > 0.0 and not _stale and not _hidden():
			await get_tree().create_timer(0.1).timeout
			left -= 0.1
		if left > 0.0 and not _stale:
			%Whisper.modulate.a = 0.0
			await calm()
			left = maxf(left, 2.5)
	await _fade_whisper(0.0)
	_whispering = false
	_next_whisper()


func _fade_whisper(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(%Whisper, ^"modulate:a", alpha, WHISPER_FADE)
	await tween.finished


## Un annuncio grande in alto: il sussurro viene dopo (se arriva mentre si legge, restano tutti e due).
func _announcing() -> bool:
	var scene := get_tree().current_scene
	var announcer := scene.get_node_or_null(^"Hud/Root/Announcer") if scene else null
	return announcer != null and announcer.is_busy()


## Sotto un cartello, un pannello o il caricamento un sussurro non si leggerebbe; alla schermata del titolo non c'entra.
func _hidden() -> bool:
	if _on or get_viewport().disable_3d or not _in_game():
		return true
	var loading := get_tree().current_scene.get_node_or_null(^"LoadingScreen") as CanvasLayer
	return loading != null and loading.visible


func _in_game() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.has_node(^"Hud")
