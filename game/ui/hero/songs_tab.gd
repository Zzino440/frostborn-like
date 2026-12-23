extends VBoxContainer
## Linguetta «Urli» della schermata Eroe: sopra quello sul pulsante con le sue tre parole, sbiadite quelle che tornano coi re;
## sotto tutti gli urli. Nella base se ne tocca uno e va sul pulsante al posto di quello che c'è. Quelli da trovare sono
## sagome col luogo della loro pietra.

const PLACE := "res://data/places/%s.tres"
const COLUMNS := 3
const BACK := ["", "torna quando cade il primo re", "torna quando cade il secondo re"]   ## una parola che non si sa ancora

var _icon := Button.new()              ## l'urlo sul pulsante, come in gioco
var _name := Label.new()
var _note := Label.new()
var _words: Array[Label] = []
var _back: Array[Label] = []           ## sotto ogni parola dopo la prima: cosa dà, o quando torna
var _cards: Array[SongCard] = []


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	add_child(row)
	_icon.custom_minimum_size = Vector2(92.0, 92.0)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.focus_mode = Control.FOCUS_NONE
	_icon.theme_type_variation = &"SlotSelected"
	_icon.expand_icon = true
	_icon.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_icon)
	var texts := HBoxContainer.new()    # nome e parole partono dalla stessa riga, a metà del tondo
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override(&"separation", 14)
	row.add_child(texts)
	texts.add_child(_texts(_name, &"NameLabel", _note))
	for i in Progress.WORDS:
		_words.append(Label.new())
		_back.append(Label.new())
		texts.add_child(_texts(_words[i], &"TitleLabel", _back[i]))
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 12)
	add_child(grid)
	var songs: Array[GaldrData] = Progress.all_songs().duplicate()
	songs.sort_custom(func(a: GaldrData, b: GaldrData) -> bool: return _place(a).power < _place(b).power)
	for song in songs:   # nell'ordine in cui si incontrano le loro pietre
		var card := SongCard.new(song, _place(song))
		card.pressed.connect(_choose.bind(song))
		grid.add_child(card)
		_cards.append(card)


## Una scritta e, sotto, la sua nota.
func _texts(title: Label, style: StringName, note: Label) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", -2)
	title.theme_type_variation = style
	note.theme_type_variation = &"DimLabel"
	for label: Label in [title, note]:
		label.custom_minimum_size.x = 1.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	return box


func refresh() -> void:
	var song: GaldrData = Progress.song(Progress.slots[0])
	var home: bool = %Runes.at_home()
	_icon.icon = song.icon if song else null
	_name.text = song.title if song else "Nessun urlo"
	_note.text = "Gli urli si imparano davanti alle loro pietre" if Progress.songs.is_empty() \
			else "Si cambiano al focolare" if not home \
			else "È sul pulsante accanto all'Attacco" if song and Progress.songs.size() == 1 \
			else "Tocca un urlo per metterlo qui"
	for i in _words.size():
		var known: bool = i < Progress.words_known()
		_words[i].get_parent().visible = song != null
		_words[i].text = song.words[i].to_upper() if song else ""
		_words[i].modulate.a = 1.0 if known else 0.4
		_back[i].text = BACK[i] if not known else _gives(song, i) if song and i > 0 else ""
	for card in _cards:
		card.refresh(home)


## Cosa dà dire anche la parola `i` (GaldrEffect.release) e in quanto torna, senza contare le rune. Va a capo solo dopo la virgola.
func _gives(song: GaldrData, i: int) -> String:
	return ("dura di più" if song.seconds > 0.0 else "più forte") + ", torna\u00a0in\u00a0%d\u00a0s" % roundi(song.recharge * GaldrEffect.RECHARGE[i])


func _choose(song: GaldrData) -> void:
	if Progress.knows(song.id) and %Runes.at_home() and song.id != Progress.slots[0]:
		Progress.set_song(song.id)
		%PickSound.play()


func _place(song: GaldrData) -> PlaceData:
	return load(PLACE % song.place)
