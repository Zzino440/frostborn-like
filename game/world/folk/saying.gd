class_name Saying
extends Label3D
## Una riga detta a voce da chi sta nel mondo (la gente al focolare, i viandanti): compare sopra la testa, resta un po' e sfuma.

signal over

const TIME := 5.5

var _words: Tween


func _init() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	fixed_size = true
	pixel_size = 0.0011
	font = preload("res://assets/fonts/barlow/Barlow-Bold.ttf")
	font_size = 24
	outline_size = 8
	modulate = Color(0.97, 0.94, 0.86)
	outline_modulate = Color(0.06, 0.05, 0.05, 0.9)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	width = 330.0
	vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	render_priority = 6
	outline_render_priority = 5
	hide()


func say(line: String) -> void:
	if _words:
		_words.kill()
	text = line
	modulate.a = 0.0
	outline_modulate.a = 0.0
	show()
	_words = create_tween()
	_words.tween_property(self, ^"modulate:a", 1.0, 0.3)
	_words.parallel().tween_property(self, ^"outline_modulate:a", 0.9, 0.3)
	_words.tween_interval(TIME)
	_words.tween_property(self, ^"modulate:a", 0.0, 0.5)
	_words.parallel().tween_property(self, ^"outline_modulate:a", 0.0, 0.5)
	_words.tween_callback(func() -> void:
		hide()
		over.emit())
