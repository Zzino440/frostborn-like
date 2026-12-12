extends Control
## Schermata Impostazioni (bozza ImpostazioniD kit D del canvas UI, docs/ui.md): per ora solo l'Audio.
## Ogni riga: nome, altoparlante (tocco = muto/acceso, il volume resta), slider a passi del 5 %, percentuale.
## I valori vivono nell'autoload Settings; si salvano quando il pannello si chiude.

const ROWS := [
	[&"Master", "Generale"],
	[&"Music", "Musica"],
	[&"SFX", "Effetti"],
	[&"Ambience", "Ambiente"],
]
const SOUND_ON := preload("res://assets/ui/icons/ui_sound_on_base_icon_v01.svg")
const SOUND_OFF := preload("res://assets/ui/icons/ui_sound_off_base_icon_v01.svg")

var _sliders := {}   ## bus → HSlider
var _mutes := {}     ## bus → Button
var _values := {}    ## bus → Label


func _ready() -> void:
	%Close.pressed.connect(hide)
	%Back.pressed.connect(hide)
	%Reset.pressed.connect(func(): Settings.reset(); _refresh())
	visibility_changed.connect(func(): if not visible: Settings.save())
	for row in ROWS:
		var bus: StringName = row[0]
		var name_label := Label.new()
		name_label.text = row[1]
		name_label.theme_type_variation = &"NameLabel"
		name_label.custom_minimum_size.x = 120
		%Audio.add_child(name_label)

		var mute := Button.new()
		mute.theme_type_variation = &"IconButton"
		mute.custom_minimum_size = Vector2(48, 48)
		mute.focus_mode = Control.FOCUS_NONE
		mute.tooltip_text = "Muto"
		mute.pressed.connect(func(): Settings.set_muted(bus, not Settings.is_muted(bus)); _refresh())
		%Audio.add_child(mute)

		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size.y = 44
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(func(v: float): _on_slide(bus, v))
		%Audio.add_child(slider)

		var value := Label.new()
		value.theme_type_variation = &"NameLabel"
		value.custom_minimum_size.x = 56
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		%Audio.add_child(value)

		_sliders[bus] = slider
		_mutes[bus] = mute
		_values[bus] = value
	_refresh()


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
