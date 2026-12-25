class_name KingCard
extends PanelContainer
## Un re dei tumuli nella linguetta «Forze dei re»: le sue tre forze, quelle prese accese, e cosa serve per la prossima.

signal choose_pressed

const PLACES := "res://data/places/"
const ENEMY := "res://data/enemies/%s.tres"
const FACE: Texture2D = preload("res://assets/third_party/game_icons/viking_head.svg")
const SHADOW := Color(0.05, 0.07, 0.09, 0.8)
const DIM := Color(1.0, 1.0, 1.0, 0.6)

var _king: StringName
var _name := ""
var _barrow: PlaceData
var _face := TextureRect.new()
var _title := Label.new()
var _text := Label.new()
var _offers := VBoxContainer.new()     ## le sue forze: segno e nome; caduto lui, cosa fanno
var _rows := {}                        ## GiftData → [segno, scritta]
var _choose := Button.new()


func _init(king: StringName) -> void:
	_king = king
	_name = (load(ENEMY % king) as EnemyData).display_name
	for file in ResourceLoader.list_directory(PLACES):
		var place := load(PLACES + file) as PlaceData if file.ends_with(".tres") else null
		if place and place.king == king:
			_barrow = place
	theme_type_variation = &"DetailPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	add_child(row)
	var stage := PanelContainer.new()
	stage.theme_type_variation = &"IconStage"
	stage.custom_minimum_size = Vector2(104.0, 104.0)
	stage.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(stage)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage.add_child(_face)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 6)
	row.add_child(column)
	for label: Label in [_title, _text]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 1.0
		column.add_child(label)
	_title.theme_type_variation = &"NameLabel"
	_text.theme_type_variation = &"DimLabel"
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_offers)
	for gift: GiftData in Progress.gifts_of(king):
		var offer := HBoxContainer.new()
		offer.add_theme_constant_override(&"separation", 10)
		_offers.add_child(offer)
		var icon := TextureRect.new()
		icon.texture = gift.icon
		icon.custom_minimum_size = Vector2(34.0, 34.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		offer.add_child(icon)
		var title := Label.new()
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size.x = 1.0
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		offer.add_child(title)
		_rows[gift] = [icon, title]
	_choose.text = "Scegli la sua forza"
	_choose.theme_type_variation = &"AccentButton"
	_choose.custom_minimum_size.y = 64.0
	_choose.focus_mode = Control.FOCUS_NONE
	_choose.pressed.connect(choose_pressed.emit)
	column.add_child(_choose)


func refresh() -> void:
	var beaten: bool = Progress.has_beaten(_king)
	var taken: Array[GiftData] = Progress.gifts_from(_king)
	var near: bool = Progress.kings.size() >= _barrow.kings_needed
	_face.texture = FACE
	_face.self_modulate = Color.WHITE if beaten else SHADOW
	_offers.visible = near and not _rows.is_empty()
	_choose.visible = taken.size() < Progress.gifts_earned(_king)
	for gift: GiftData in _rows:
		var mine := gift in taken
		_rows[gift][0].self_modulate = RuneCell.ICE if mine else Color.WHITE
		_rows[gift][1].text = gift.text if beaten else gift.title
		_rows[gift][0].custom_minimum_size = Vector2.ONE * (34.0 if beaten else 26.0)   # sopra c'è il testo lungo dei sigilli
		_rows[gift][0].get_parent().modulate = Color.WHITE if mine or _choose.visible else DIM
	if beaten:
		var needed: int = Progress.trials_for_next(_king)
		_title.text = _name
		_text.text = "Era la tua canzone. Adesso tace." if _rows.is_empty() \
				else "Una delle sue forze ti aspetta:" if _choose.visible \
				else "Per un'altra delle sue forze deve cadere con %s bracieri accesi." % ["due", "tre"][needed - 2] if needed > 0 \
				else "Tutte le sue forze sono tue."
	elif near:
		_title.text = _name
		_text.text = _where()
	else:
		_title.text = "Un re più lontano"
		_text.text = "%s: si apre quando %s." % [_barrow.title,
				"cade il primo re" if _barrow.kings_needed == 1 else "ne saranno caduti %d" % _barrow.kings_needed]


## Dove aspetta, quanti sigilli servono ancora per la sua porta, chi li ha e cosa lascia.
func _where() -> String:
	var needed: int = Progress.seals_needed(_barrow)
	var have := mini(Progress.seals_of(_barrow.difficulty), needed)
	var text := "Aspetta nel %s. Sigilli %d/%d. %s" % [_barrow.title, have, needed,
			SealBearer.where(_barrow.difficulty) if have < needed else "La porta si apre dalla mappa del mondo."]
	return text + " Una di queste sarà tua:" if _offers.get_child_count() > 0 else text
