extends Control
## Riconoscimenti (schermata del titolo): chi ha fatto icone, suoni, modelli e motore, con le licenze. I testi sono in CreditsData.


func _ready() -> void:
	%Close.pressed.connect(hide)
	for section: Array in CreditsData.SECTIONS:
		var title := _line(section[0], &"SectionLabel")
		title.uppercase = true
		title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		title.custom_minimum_size.y = 40
		for row: String in section[1]:
			_line(row, &"NameLabel").add_theme_font_size_override(&"font_size", 20)


func _line(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Rows.add_child(label)
	return label
