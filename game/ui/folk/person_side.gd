class_name PersonSide
extends PanelContainer
## La colonna di sinistra delle schede di chi vive al focolare: il ritratto e una cosa che ti dice.

const WIDTH := 292.0

var _portrait := bust(null)
var _words := Label.new()


func _init() -> void:
	theme_type_variation = &"DetailPanel"
	custom_minimum_size.x = WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	add_child(column)
	var stage := PanelContainer.new()
	stage.theme_type_variation = &"IconStage"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(stage)
	_portrait.custom_minimum_size.y = 200.0
	stage.add_child(_portrait)
	_words.add_theme_font_size_override(&"font_size", 22)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(1.0, 116.0)   # quattro righe: il ritratto non salta da una riga all'altra
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_words)


## Il ritratto che riempie la cornice: via il vuoto sopra la testa, i gomiti fuori se la cornice è stretta.
static func bust(portrait: Texture2D) -> TextureRect:
	var face := AtlasTexture.new()
	face.atlas = portrait
	face.region = Rect2(0.0, 70.0, 420.0, 410.0)
	var rect := TextureRect.new()
	rect.texture = face
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.clip_contents = true
	return rect


func tell(data: PersonData, words: String) -> void:
	(_portrait.texture as AtlasTexture).atlas = data.portrait
	_words.text = "«%s»" % words
