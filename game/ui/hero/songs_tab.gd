extends VBoxContainer
## Linguetta «Canti» della schermata Eroe: sopra le due caselle dei pulsanti, sotto tutti i galdr. Si tocca una casella, poi un
## canto: va lì (toccato di nuovo, la libera). Quelli da trovare sono sagome col luogo della loro pietra.

const PLACE := "res://data/places/%s.tres"
const COLUMNS := 3

var _slots: Array[Button] = []
var _slot_names: Array[Label] = []
var _slot_notes: Array[Label] = []
var _cards: Array[SongCard] = []
var _picked := 0                       ## casella in cui finisce il prossimo canto toccato


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 24)
	add_child(row)
	for i in Progress.SONG_SLOTS:
		row.add_child(_slot(i))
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


## Una casella: il tondo col canto che c'è dentro e, accanto, come si chiama o come si apre.
func _slot(index: int) -> Control:
	var box := HBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 14)
	var button := Button.new()
	button.custom_minimum_size = Vector2(92.0, 92.0)
	button.focus_mode = Control.FOCUS_NONE
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(func() -> void:
		_picked = index
		refresh())
	box.add_child(button)
	_slots.append(button)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", -2)
	box.add_child(texts)
	for list: Array[Label] in [_slot_names, _slot_notes]:
		var label := Label.new()
		label.theme_type_variation = &"NameLabel" if list == _slot_names else &"DimLabel"
		label.custom_minimum_size.x = 1.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(label)
		list.append(label)
	return box


func refresh() -> void:
	_picked = mini(_picked, Progress.open_slots() - 1)
	for i in _slots.size():
		var open: bool = i < Progress.open_slots()
		var song: GaldrData = Progress.song(Progress.slots[i])
		_slots[i].disabled = not open
		_slots[i].theme_type_variation = &"SlotSelected" if open and i == _picked else &"Slot"
		_slots[i].icon = song.icon if song else null
		_slot_names[i].text = song.title if song else "Libera" if open else "Chiusa"
		_slot_notes[i].text = _note(i, open)
		_slot_notes[i].visible = _slot_notes[i].text != ""
	for card in _cards:
		card.refresh()


func _note(index: int, open: bool) -> String:
	if not open:
		return "Si apre quando cade il primo re dei tumuli"
	if index != _picked:
		return ""
	return "I canti si imparano davanti alle loro pietre" if Progress.songs.is_empty() else "Tocca un canto per metterlo qui"


func _choose(song: GaldrData) -> void:
	if Progress.knows(song.id):
		Progress.set_song(_picked, &"" if Progress.slots[_picked] == song.id else song.id)
		%PickSound.play()


func _place(song: GaldrData) -> PlaceData:
	return load(PLACE % song.place)
