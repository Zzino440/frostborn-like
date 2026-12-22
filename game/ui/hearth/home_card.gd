class_name HomeCard
extends PanelContainer
## Un posto attorno al fuoco nella linguetta «La casa» (HearthPanel): chi ci vive, col ritratto e quello che fa per te; oppure
## la sagoma di chi può ancora arrivare e cosa deve succedere prima.

const AMBER := Color("e3a24a")
const DIM := Color("8a949a")
const SHADE := Color(0.075, 0.095, 0.115)    ## il ritratto scurito: si riconosce solo la figura
const KING_ICON := preload("res://assets/third_party/game_icons/viking_head.svg")
const FIRE_ICON := preload("res://assets/third_party/game_icons/campfire.svg")


func _init(person: PersonData) -> void:
	var lives := Folk.is_here(person.id)
	theme_type_variation = &"DetailPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	add_child(column)
	var stage := PanelContainer.new()
	stage.theme_type_variation = &"IconStage"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(stage)
	var portrait := TextureRect.new()
	portrait.texture = person.portrait
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.modulate = Color.WHITE if lives else SHADE
	stage.add_child(portrait)
	column.add_child(_label(person.display_name if lives else ("Senza nome" if person.king != &"" else "Di passaggio"), &"TitleLabel",
			Color.TRANSPARENT if lives else DIM))
	column.add_child(_label(person.role, &"DimLabel", AMBER if lives else DIM))
	var words := VBoxContainer.new()
	words.custom_minimum_size.y = 132.0       # le figure restano grandi uguali
	words.add_theme_constant_override(&"separation", 6)
	column.add_child(words)
	if lives:
		for line in person.does:
			words.add_child(_label(line, &"Label"))
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	words.add_child(row)
	var icon := TextureRect.new()
	icon.texture = KING_ICON if person.king != &"" else FIRE_ICON
	icon.custom_minimum_size = Vector2(36.0, 36.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = AMBER
	row.add_child(icon)
	row.add_child(_label(person.waits, &"Label", AMBER, false))


func _label(text: String, variation: StringName, color := Color.TRANSPARENT, wraps := true) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wraps:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 1.0
	if color != Color.TRANSPARENT:
		label.add_theme_color_override(&"font_color", color)
	return label
