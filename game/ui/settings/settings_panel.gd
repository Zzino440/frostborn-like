extends Control
## Schermata Impostazioni (bozza ImpostazioniD kit D del canvas UI, docs/ui.md): colonne Audio e gioco, Grafica.
## Audio, ogni riga: nome, altoparlante (tocco = muto/acceso, il volume resta), slider a passi del 5 %, percentuale.
## Grafica: le scelte sono gruppi di pulsanti (uno acceso); la qualità senza pulsante acceso = «Personalizzata».
## A tutto schermo su un velo leggero (docs/ui.md): si vede il gioco cambiare dietro. Misure da telefono: testi 20,
## righe e pulsanti alti 64 (il tema resta com'è finché Zaino e Crafting non passano a tutto schermo).

const TEXT := 20
const ROW := 64
## I valori vivono nell'autoload Settings; si salvano quando il pannello si chiude.

const ROWS := [
	[&"Master", "Generale"],
	[&"Music", "Musica"],
	[&"SFX", "Effetti"],
	[&"Ambience", "Ambiente"],
]
const TITLE := "res://game/main/title/title_screen.tscn"
const SOUND_ON := preload("res://assets/ui/icons/ui_sound_on_base_icon_v01.svg")
const SOUND_OFF := preload("res://assets/ui/icons/ui_sound_off_base_icon_v01.svg")

## Aperta dalla schermata del titolo: «Torna al titolo» non serve e si chiude con «Fatto».
var in_title := false:
	set(on):
		in_title = on
		%ToTitle.visible = not on
		%Back.text = "Fatto" if on else "Torna al gioco"

var _sliders := {}   ## bus → HSlider
var _mutes := {}     ## bus → Button
var _values := {}    ## bus → Label
var _quality: Array[Button] = []
var _scale: HSlider
var _scale_value: Label
var _fps: Array[Button] = []
var _smooth: Array[Button] = []
var _aa: Array[Button] = []
var _show_fps: Array[Button] = []
var _vibration: Button
var _shake: Button

const QUALITY_HINTS: Array[String] = [
	"Bassa: colori semplificati, niente ombre del sole, meno pixel nel 3D. Per i telefoni lenti.",
	"Media: colori semplificati, ombre accese.",
	"Alta: tutto acceso.",
]


func _ready() -> void:
	%Close.pressed.connect(hide)
	%Back.pressed.connect(hide)
	%ToTitle.pressed.connect(_to_title)
	%Reset.pressed.connect(func(): Settings.reset(); _refresh())
	visibility_changed.connect(func(): if not visible: Settings.save())
	for row in ROWS:
		var bus: StringName = row[0]
		var name_label := Label.new()
		name_label.text = row[1]
		name_label.theme_type_variation = &"NameLabel"
		name_label.custom_minimum_size.x = 140
		name_label.add_theme_font_size_override(&"font_size", TEXT)
		%Audio.add_child(name_label)

		var mute := Button.new()
		mute.theme_type_variation = &"IconButton"
		mute.custom_minimum_size = Vector2(ROW, ROW)
		mute.focus_mode = Control.FOCUS_NONE
		mute.tooltip_text = "Muto"
		mute.pressed.connect(func(): Settings.set_muted(bus, not Settings.is_muted(bus)); _refresh())
		%Audio.add_child(mute)

		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size.y = ROW
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(func(v: float): _on_slide(bus, v))
		%Audio.add_child(slider)

		var value := Label.new()
		value.theme_type_variation = &"NameLabel"
		value.custom_minimum_size.x = 64
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.add_theme_font_size_override(&"font_size", TEXT)
		%Audio.add_child(value)

		_sliders[bus] = slider
		_mutes[bus] = mute
		_values[bus] = value
	_vibration = _toggle(func(on: bool): Settings.vibration = on; Haptics.buzz(30))
	_shake = _toggle(func(on: bool): Settings.camera_shake = on)
	_build_graphics()
	_refresh()


## Si salva e si torna alla schermata del titolo: in una zona vale come chiudere il gioco lì (si riparte dalla mappa del mondo).
func _to_title() -> void:
	hide()
	SaveGame.leave()
	get_tree().change_scene_to_file(TITLE)


func _build_graphics() -> void:
	var box := HBoxContainer.new()
	_quality = _choice(box, Settings.QUALITY_NAMES, func(i: int): Settings.set_quality(i); _refresh())
	_row("Qualità", box)

	_scale = HSlider.new()
	_scale.min_value = Settings.MIN_SCALE
	_scale.max_value = 1.0
	_scale.step = 0.05
	_scale.custom_minimum_size.y = ROW
	_scale.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scale.focus_mode = Control.FOCUS_NONE
	_scale.value_changed.connect(func(v: float): Settings.set_render_scale(v); _refresh())
	_scale_value = _row("Risoluzione 3D", _scale)

	box = HBoxContainer.new()
	_fps = _choice(box, ["30", "60"], func(i: int): Settings.set_fps_cap(30 if i == 0 else 60); _refresh())
	_row("Limite FPS", box)
	box = HBoxContainer.new()
	_smooth = _choice(box, ["No", "Sì"], func(i: int): Settings.set_smooth_barrows(i == 1); _refresh())
	_row("60 FPS nei tumuli", box)
	box = HBoxContainer.new()
	_aa = _choice(box, ["No", "Sì"], func(i: int): Settings.set_antialias(i == 1); _refresh())
	_row("Antialiasing", box)
	box = HBoxContainer.new()
	_show_fps = _choice(box, ["No", "Sì"], func(i: int): Settings.set_show_fps(i == 1); _refresh())
	_row("Mostra FPS", box)


## Riga della griglia Grafica: nome, comando, valore (vuoto se non serve). Ritorna l'etichetta del valore.
func _row(text: String, control: Control) -> Label:
	var name_label := Label.new()
	name_label.text = text
	name_label.theme_type_variation = &"NameLabel"
	name_label.custom_minimum_size.x = 170
	name_label.add_theme_font_size_override(&"font_size", TEXT)
	%Graphics.add_child(name_label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	%Graphics.add_child(control)
	var value := Label.new()
	value.theme_type_variation = &"NameLabel"
	value.custom_minimum_size.x = 64
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override(&"font_size", TEXT)
	%Graphics.add_child(value)
	return value


## Riga Gioco: un'opzione in un pulsante solo, acceso = cornice chiara; il testo («Vibrazione: sì») lo scrive _refresh.
func _toggle(on_change: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.theme_type_variation = &"ChoiceButton"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = ROW
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override(&"font_size", TEXT)
	b.toggled.connect(func(on: bool): on_change.call(on); _refresh())
	%Play.add_child(b)
	return b


## Pulsanti a scelta singola dentro `box`; `on_pick` riceve l'indice.
func _choice(box: HBoxContainer, labels: Array, on_pick: Callable) -> Array[Button]:
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.toggle_mode = true
		b.button_group = group
		b.theme_type_variation = &"ChoiceButton"   # acceso = cornice chiara (slot_selected del tema)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(120, ROW)
		b.pressed.connect(on_pick.bind(i))
		box.add_child(b)
		buttons.append(b)
	return buttons


static func _pick(buttons: Array[Button], index: int) -> void:
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i == index)


## Muovere lo slider di un bus muto lo riaccende: chi alza il volume lo vuole sentire.
func _on_slide(bus: StringName, volume: float) -> void:
	Settings.set_volume(bus, volume)
	if Settings.is_muted(bus) and volume > 0.0:
		Settings.set_muted(bus, false)
	_refresh()


func _refresh() -> void:
	for row in ROWS:
		var bus: StringName = row[0]
		var volume := Settings.get_volume(bus)
		var off := Settings.is_muted(bus) or volume <= 0.0
		_sliders[bus].set_value_no_signal(volume)
		_sliders[bus].modulate.a = 0.4 if off else 1.0
		_mutes[bus].icon = SOUND_OFF if off else SOUND_ON
		_values[bus].text = "Off" if off else "%d%%" % roundi(volume * 100.0)
	var custom := Settings.is_custom_scale()
	_pick(_quality, -1 if custom else Settings.get_quality())
	_scale.set_value_no_signal(Settings.get_render_scale())
	_scale_value.text = "%d%%" % roundi(Settings.get_render_scale() * 100.0)
	_pick(_fps, 0 if Settings.get_fps_cap() == 30 else 1)
	_pick(_smooth, 1 if Settings.get_smooth_barrows() else 0)
	_pick(_aa, 1 if Settings.get_antialias() else 0)
	_pick(_show_fps, 1 if Settings.get_show_fps() else 0)
	_vibration.set_pressed_no_signal(Settings.vibration)
	_vibration.text = "Vibrazione: %s" % ("sì" if Settings.vibration else "no")
	_shake.set_pressed_no_signal(Settings.camera_shake)
	_shake.text = "Scossoni: %s" % ("sì" if Settings.camera_shake else "no")
	%GraphicsHint.text = "Personalizzata: risoluzione 3D scelta a mano." if custom else QUALITY_HINTS[Settings.get_quality()]
