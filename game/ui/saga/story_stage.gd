class_name StoryStage
extends CanvasLayer
## Le parole della storia sopra il gioco (docs/progression.md → «La storia»): cartelli a schermo pieno che fermano il mondo
## (prologo, pietre di Ásta, finale col nome da scrivere) e i sussurri, una riga in basso che non ferma niente. È figlio
## dell'autoload Saga: resta quando la scena si ricarica. Un tocco va avanti, «Salta» o Esc chiudono tutto.
## Sul nero un segno inciso brucia al suo posto (StorySign), le lettere si accendono come braci (StoryWords) e ogni cartello ha la sua
## nota di lira: in fila fanno le frasi della musica del titolo. Le pietre sono una lastra scolpita (StorySlab).

signal closed

enum Mood { WORLD, EMBER, ASH }         ## dietro: il gioco fermo, una brace nel buio, cenere e luce fredda

const CROWN := preload("res://assets/environment/barrow/barrow_door_sign_crown_v01.png")   ## il re addormentato: apre e chiude la storia
const DEAD := preload("res://assets/environment/barrow/barrow_door_sign_dead_v01.png")
const WORN := preload("res://assets/environment/barrow/barrow_door_sign_worn_v01.png")
const HAND := preload("res://assets/environment/barrow/barrow_door_sign_hand_v01.png")
const EYE := preload("res://assets/environment/barrow/barrow_door_sign_eye_v01.png")
const HELMET := preload("res://assets/ui/story/story_sign_helmet_v01.png")

const RE_LOW := preload("res://assets/third_party/freesound/story/story_note_d3.ogg")
const FA_LOW := preload("res://assets/third_party/freesound/story/story_note_f3.ogg")
const SOL := preload("res://assets/third_party/freesound/story/story_note_g3.ogg")
const LA := preload("res://assets/third_party/freesound/story/story_note_a3.ogg")
const RE := preload("res://assets/third_party/freesound/story/story_note_d4.ogg")
const FA := preload("res://assets/third_party/freesound/story/story_note_f4.ogg")
const SONG: Array[AudioStream] = [RE_LOW, LA, RE, FA, RE]          ## una nota per atto, quando la saga si canta intera
const CHISEL := preload("res://game/ui/saga/story_chisel.tres")
const CRACKLE := preload("res://game/ui/saga/story_ember.tres")
const SIGNED := preload("res://assets/third_party/freesound/story/story_sign.ogg")
const NAMED := preload("res://assets/third_party/freesound/story/story_name.ogg")

const PROLOGUE: Array[Dictionary] = [
	{text = "Si canta di quattro re che si chiusero vivi nei tumuli,\ncoi nomi degli altri.", seconds = 3.6, mark = CROWN, note = RE_LOW},
	{text = "Chi resta senza nome non muore.\nCammina.", seconds = 2.4, mark = DEAD, note = LA},
	{text = "Stamattina ti sei svegliato senza il tuo.\nFattene uno.", seconds = 3.2, mark = WORN, note = RE},
]
const FALL: Array[Dictionary] = [
	{text = "L'elmo rotola fino ai tuoi piedi.\nDentro non c'è nessuno.", mark = HELMET, note = LA},
	{text = "Non è mai stato un uomo. È la canzone che avevo scritto per te,\nil quarto re. Era venuta così bene che camminava da sola.", mark = CROWN, note = SOL},
	{text = "In un verso ci stava un nome solo. Così sono nati i re,\ne così sono nati i draugr. I nomi li ho persi io, non loro.", mark = DEAD, note = FA_LOW},
	{text = "Tu hai chiesto degli altri, e poi hai posato il tuo.\nE io, appena ti sei svegliato, ho ricominciato a cantarti.", mark = WORN, note = SOL},
	{text = "Stavolta fermami tu. Dimmi un nome,\ne lo incido dove lo legge solo chi viene a cena.", mark = HAND, note = RE_LOW},
]
const FALL_PAUSE := 2.6                 ## secondi per vederlo cadere, prima del buio
const ALL_IN := "\nCi stavano tutti. Bastava andare a capo."
## Nomi proposti a chi non ne ha uno pronto.
const NAMES: Array[String] = ["Eirik", "Sigrid", "Halvard", "Runa", "Torsten", "Ingrid", "Leif", "Solveig", "Ivar", "Freydis",
		"Orm", "Hilda", "Sverre", "Thora", "Ulf", "Liv"]
const NAME_MIN := 2
const NAME_MAX := 16
const FADE := 0.45
const WRITING := 0.6                            ## parte di un cartello a tempo che serve a scriverlo
const STROKES: Array[float] = [0.5, 0.88, 1.25, 2.05, 2.42]   ## i colpi di chi scolpisce mentre si legge: a frasi, non uno per parola
const STROKES_END := 0.35                       ## secondi prima della fine da cui tace: la mano in fondo ha il suo colpo
const TICK_CHISEL := 130                        ## millisecondi almeno fra una lettera e la dopo, nel nome scelto
const TICK_EMBER := 210
const ICE := Color("8fd6f2")
const FIRE := Color("ffb25e")
const WHISPER_FADE := 0.4
const WHISPER_WIDE := 540.0
const CAMERA_WAKE := 6.0                        ## distanza della camera quando si riaprono gli occhi, poi torna la sua

var _tapped := false
var _skipped := false
var _on := false                                ## un cartello copre lo schermo
var _paused_here := false
var _kept: Array[Node] = []                     ## musica e ambiente che suonano a mondo fermo (_keep_sounds)
var _asking := false                            ## si sta già chiedendo il nome
var _lines: Array[String] = []                  ## sussurri in coda
var _whispering := false
var _ticked := 0                                ## quando si è sentita l'ultima parola (ms)
var _strokes: Tween                             ## i colpi di scalpello che mancano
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
	%Words.word_lit.connect(func(_at: Vector2) -> void: _tick(CRACKLE, TICK_EMBER))
	%Slab.word_lit.connect(func() -> void:
		if %SignSound.stream == NAMED:
			_tick(CHISEL, TICK_CHISEL))
	%Slab.signed.connect(func() -> void:
		if _strokes:
			_strokes.kill()
		%SignSound.play())
	%WhisperText.letters.hot = ICE
	%WhisperText.letters.halo = false


# --- scene ----------------------------------------------------------------

## Partita nuova: tre cartelli sul nero (meno di 12 secondi), poi si aprono gli occhi accanto al fuoco spento.
func prologue() -> void:
	_open(Mood.EMBER, true)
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
	_open(Mood.WORLD, false)
	await _show({caption = stone.title, text = Saga.stone_words(stone), stone = true,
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
	_open(Mood.ASH, false)
	for card in FALL:
		await _show(card)
	Saga.set_name_chosen(await _ask_name())
	_set_mood(Mood.EMBER, 2.5)                    # col nome torna il fuoco
	await _show({caption = "Inciso sulla pietra davanti a casa", text = Saga.hero_name, stone = true, big = true})
	AudioServer.set_bus_mute(music, was_mute)
	await _close(1.0)
	_asking = false


## Tornati a casa col nome: la saga intera, strofa per strofa, e stavolta anche chi sta attorno al fuoco. Poi l'invito a scendere ancora.
func sing() -> void:
	await calm()
	if Saga.ending != Saga.Ending.NAMED:
		return
	_open(Mood.EMBER, true)
	for data in Saga.chapters():
		if _skipped:
			break
		var lines: Array[String] = []
		for i in data.lines.size():
			lines.append(Saga.verse(data, i))
		await _show({caption = data.title, text = "\n".join(lines), seconds = 6.5, mark = data.mark, note = SONG[data.number % SONG.size()]})
	_skipped = false
	await _show({caption = "La saga di %s" % Saga.hero_name, text = _everyone() + ALL_IN, mark = EYE, note = RE_LOW})
	Saga.ending = Saga.Ending.SUNG
	SaveGame.save_soon()
	await _close(1.0)
	Saga.tell(&"stair")


## «E di Bersi, di Yrsa, di Odd.»
func _everyone() -> String:
	var names: Array = Folk.here.map(func(id: StringName) -> String: return "di " + Folk.person(id).display_name)
	if Saga.fifty.count() == Fifty.ALL:
		names.append("dei cinquanta")
	return "E %s." % ", ".join(names) if names else "E di chi siederà a questo fuoco."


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
func _open(mood: Mood, skippable: bool) -> void:
	_close_panels()
	_on = true
	_skipped = false
	_set_mood(mood)
	(%SlabSound if mood == Mood.WORLD else %DarkSound).play()
	%Card.modulate.a = 0.0
	%NameBox.hide()
	%Skip.visible = skippable
	_veil.modulate.a = 1.0
	_veil.show()
	if not get_tree().paused:
		if mood == Mood.WORLD:
			_keep_sounds()
		get_tree().paused = true
		_paused_here = true


## La pausa ferma anche musica e suoni d'ambiente: dietro una pietra, dove il gioco si vede, vanno avanti.
func _keep_sounds() -> void:
	for kind: String in ["MusicPlayer", "AmbiencePlayer"]:
		for node in get_tree().root.find_children("*", kind, true, false):
			if node.process_mode == PROCESS_MODE_INHERIT and node.can_process():   # una cripta che dorme no
				node.process_mode = PROCESS_MODE_ALWAYS
				_kept.append(node)


## Cosa c'è dietro le parole. `seconds` = quanto ci mette a cambiare.
func _set_mood(mood: Mood, seconds := 0.0) -> void:
	var wide := _veil.get_viewport_rect().size
	%Backdrop.visible = mood != Mood.WORLD
	for flakes: CPUParticles2D in [%Sparks, %Ash]:
		flakes.position = Vector2(wide.x * 0.5, wide.y + 20.0 if flakes == %Sparks else -20.0)
		flakes.emission_rect_extents.x = wide.x * 0.5 + 60.0
	%Sparks.emitting = mood == Mood.EMBER
	%Ash.emitting = mood == Mood.ASH
	var look := %Backdrop.material as ShaderMaterial
	var cold := 1.0 if mood == Mood.ASH else 0.0
	if seconds > 0.0:
		create_tween().tween_property(look, ^"shader_parameter/cold", cold, seconds)
	else:
		look.set_shader_parameter(&"cold", cold)
	%Words.letters.hot = ICE if mood == Mood.ASH else FIRE


func _close(seconds: float) -> void:
	%Skip.hide()
	_close_panels()                              # il tasto Indietro del telefono può averne aperto uno qui sotto
	if _paused_here:
		get_tree().paused = false
		_paused_here = false
	for node in _kept:
		if is_instance_valid(node):
			node.process_mode = PROCESS_MODE_INHERIT
	_kept.clear()
	var tween := create_tween()
	tween.tween_property(_veil, ^"modulate:a", 0.0, seconds)
	await tween.finished
	_veil.hide()
	%Sparks.emitting = false
	%Ash.emitting = false
	_on = false
	closed.emit()


func _close_panels() -> void:
	var scene := get_tree().current_scene
	var hud := scene.get_node_or_null(^"Hud") if scene else null
	if hud and hud.has_method(&"close_panels"):
		hud.close_panels()


## Un cartello: {text, caption, seconds (senza = aspetta un tocco), hint, mark (il segno), note, stone (sulla lastra), big (un nome)}.
func _show(card: Dictionary) -> void:
	var on_stone: bool = card.get("stone", false)
	var big: bool = card.get("big", false)
	var letters := 96 if big else 34
	var page: StoryWords = %Slab.words if on_stone else %Words
	var words := page.balanced(card.text, letters, page.size.x if on_stone else %Card.size.x)
	%Slab.visible = on_stone
	%Words.visible = not on_stone
	%Line.visible = not on_stone
	%Caption.text = card.get("caption", "")
	%Caption.visible = %Caption.text != "" and not on_stone
	%Sign.burn_in(card.get("mark"), ICE if %Ash.emitting else FIRE)
	var waits: bool = not card.has("seconds")
	%Hint.text = card.get("hint", "")
	%Hint.visible = %Hint.text != ""
	%Tap.visible = waits
	%NameBox.hide()
	%Card.show()
	_tapped = false
	if on_stone:
		%SignSound.stream = NAMED if big else SIGNED
		%Slab.carve(card.get("caption", ""), words, letters, big)
		if not big:
			_chisel(page.lasts() - STROKES_END)
	else:
		page.write(words, 2.6 if waits else card.seconds * WRITING)
	if card.has("note"):
		%NoteSound.stream = card.note
		%NoteSound.play()
	%Line.pivot_offset = %Line.size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(%Card, ^"modulate:a", 1.0, FADE)
	tween.tween_property(%Line, ^"scale:x", 1.0, 0.9).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _wait(INF if waits else card.seconds)
	if page.is_writing():                        # primo tocco mentre si scrive: le righe intere, poi si aspetta il secondo
		page.finish()
		_tapped = false
		await _wait(INF if waits else card.seconds)
	var out := create_tween()
	out.tween_property(%Card, ^"modulate:a", 0.0, FADE * 0.7)
	await out.finished


## I colpi di chi scolpisce, finché le righe si scrivono: al più tardi a `last` secondi. Un tocco che le finisce li ferma.
func _chisel(last: float) -> void:
	var due := STROKES.filter(func(at: float) -> bool: return at <= last)
	if due.is_empty():
		return
	_strokes = create_tween().set_parallel()
	for at: float in due:
		_strokes.tween_callback(_tick.bind(CHISEL, 0)).set_delay(at)


## Una parola che si accende o un colpo di scalpello, mai più fitti di `gap` millisecondi.
func _tick(sound: AudioStream, gap: int) -> void:
	if Time.get_ticks_msec() - _ticked < gap:
		return
	_ticked = Time.get_ticks_msec()
	if %TickSound.stream != sound:             # cambiarlo zittisce le code
		%TickSound.stream = sound
	%TickSound.play()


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
	MessageLog.add(null, "Ásta" if &"stone_pine_1" in Saga.stones else "Una voce", line)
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
	%WhisperText.write(%WhisperText.balanced(line, %WhisperText.get_theme_font_size(&"normal_font_size"), WHISPER_WIDE))
	if line:
		%BreathSound.play()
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
