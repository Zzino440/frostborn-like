class_name SagaPanel
extends ScreenPanel
## La saga del giocatore (tasto J, docs/progression.md → «La storia»), in sei linguette: gli atti con la loro strofa,
## scritta man mano, e i passi fatti; le richieste dei corvi; le imprese coi loro gradini (FeatsPage); le pietre di Ásta lette;
## i conti della partita; il diario, gli ultimi messaggi da rileggere (MessageLog). Solo il passo di adesso è svelato: quelli
## dopo si contano e basta.
## Da fuori: `Hud.open_panel(&"SagaPanel").show_tab(&"requests")`.

const CHECK := preload("res://assets/ui/icons/ui_check_base_icon_v01.svg")
const FAME_ICON := preload("res://assets/third_party/game_icons/trophy.svg")
const PARCHMENT := Color("ece4d2")
const ICE := Color("8fd6f2")
const BRONZE := Color("c9ab74")
const TABS: Array[StringName] = [&"story", &"requests", &"feats", &"stones", &"records", &"log"]

var _tab := &"story"
var _chapter := -1                              ## atto mostrato (-1 = quello di adesso)
var _stone: StoneData
var _feats_dot := AttentionDot.new(6.0)         ## gradini presi da quando si è guardata la lista

@onready var _tab_buttons := {story = %StoryTab, requests = %RequestsTab, feats = %FeatsTab, stones = %StonesTab, records = %RecordsTab, log = %LogTab}
@onready var _pages := {story = %Story, requests = %Requests, feats = %Feats, stones = %Stones, records = %Records, log = %Log}


func _bound() -> void:
	for tab in TABS:
		_tab_buttons[tab].pressed.connect(show_tab.bind(tab))
	Saga.changed.connect(refresh)
	Saga.ravens.changed.connect(_on_ravens_changed)
	%FeatsTab.add_child(_feats_dot)
	Saga.feats.changed.connect(refresh)
	Progress.changed.connect(refresh)
	visibility_changed.connect(func() -> void:
		if not visible:
			_chapter = -1)
	_on_ravens_changed()


func show_tab(tab: StringName) -> void:
	_tab = tab
	refresh()


func _on_ravens_changed() -> void:
	%RequestsDot.visible = Saga.ravens.is_open() and Saga.ravens.unseen
	refresh()


func _refresh() -> void:
	for tab in TABS:
		_tab_buttons[tab].theme_type_variation = &"SlotSelected" if tab == _tab else &"IconButton"
		_pages[tab].visible = tab == _tab
	_feats_dot.count = 0 if _tab == &"feats" else Saga.feats.unseen
	%StonesTab.text = "Pietre %d/%d" % [Saga.stones.size(), Saga.all_stones().size()]
	match _tab:
		&"story":
			_refresh_story()
		&"requests":
			_refresh_requests()
			Saga.ravens.mark_seen.call_deferred()
		&"feats":
			%Feats.refresh()
			Saga.feats.mark_seen.call_deferred()
		&"stones":
			_refresh_stones()
		&"records":
			_refresh_records()
		&"log":
			_refresh_log()


# --- atti -----------------------------------------------------------------

func _refresh_story() -> void:
	var step: ObjectiveData = Saga.current()
	var now: int = step.chapter if step else Saga.chapters().size() - 1
	var shown := _chapter if _chapter >= 0 else now
	_clear(%Chapters)
	for data: ChapterData in Saga.chapters():
		var steps := _steps_of(data.number)
		var closed := steps.filter(func(o: ObjectiveData) -> bool: return o.id in Saga.done).size()
		var button := Button.new()
		button.theme_type_variation = &"SlotSelected" if data.number == shown else &"IconButton"
		button.custom_minimum_size = Vector2(0, 76)
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = data.number > now
		button.text = "   %s\n   %s" % [data.title if data.number <= now else "Atto ancora da scrivere",
				"%d di %d" % [closed, steps.size()] if data.number <= now else ""]
		button.pressed.connect(func() -> void:
			_chapter = data.number
			refresh())
		%Chapters.add_child(button)
	var chapter: ChapterData = Saga.chapter(shown)
	%VerseTitle.text = chapter.title
	_clear(%Verse)
	for i in chapter.lines.size():
		var written: bool = Saga.is_written(chapter, i)
		var line := _label(Saga.verse(chapter, i) if written else "· · ·", 25, PARCHMENT if written else Color(PARCHMENT, 0.25))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		%Verse.add_child(line)
	_clear(%Steps)
	if step and step.chapter == shown:
		%Steps.add_child(_current_row(step))
	var hidden := 0
	var closed_steps := _steps_of(shown).filter(func(o: ObjectiveData) -> bool: return o.id in Saga.done)
	hidden = _steps_of(shown).size() - closed_steps.size() - (1 if step and step.chapter == shown else 0)
	if hidden > 0:
		%Steps.add_child(_label("Poi, in questo atto: ancora %d" % hidden if hidden > 1 else "Poi, in questo atto: ancora uno", 19, Color(PARCHMENT, 0.5)))
	closed_steps.reverse()
	for objective: ObjectiveData in closed_steps:
		%Steps.add_child(_done_row(objective))


func _steps_of(number: int) -> Array:
	return Saga.objectives().filter(func(o: ObjectiveData) -> bool: return o.chapter == number)


## Il passo di adesso: cosa, come, a che punto, cosa si guadagna.
func _current_row(objective: ObjectiveData) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 14)
	box.add_child(head)
	head.add_child(_icon(Saga.icon_of(objective), 52))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	head.add_child(words)
	words.add_child(_label(objective.title, 26, ICE))
	var how := _label(objective.text, 20, PARCHMENT)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(how)
	var wall: String = Saga.blocked(objective)
	if wall:
		var warn := _label(wall, 20, BRONZE)
		words.add_child(warn)
	if objective.quantity > 1:
		head.add_child(_label("%d/%d" % [Saga.count(objective), objective.quantity], 30, ICE))
		box.add_child(_bar(Saga.count(objective), objective.quantity))
	box.add_child(_reward_row(objective))
	return panel


func _done_row(objective: ObjectiveData) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var tick := _icon(CHECK, 24)
	tick.modulate = ICE
	row.add_child(tick)
	row.add_child(_label(objective.title, 21, Color(PARCHMENT, 0.75)))
	return row


# --- richieste ------------------------------------------------------------

func _refresh_requests() -> void:
	var ravens: Ravens = Saga.ravens
	_clear(%Cards)
	%RequestsNote.text = "Non scadono. A ogni uscita ne arriva una nuova, e una la puoi cambiare."
	if not ravens.is_open():
		%RequestsNote.text = "I corvi si posano dove il fumo si vede da lontano: alza il focolare al gradino %d." % Ravens.FROM_HEARTH
		return
	for request in ravens.requests():
		%Cards.add_child(_request_card(request))
	for i in Ravens.MOST - ravens.active.size():
		%Cards.add_child(_empty_card())


func _request_card(request: ObjectiveData) -> Control:
	var ravens: Ravens = Saga.ravens
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	panel.add_child(box)
	box.add_child(_icon(Saga.icon_of(request), 128))
	var title := _label(request.title, 26, ICE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var how := _label(request.text, 22, PARCHMENT)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(how)
	var count := _label("%d/%d" % [ravens.count(request), request.quantity], 30, PARCHMENT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(count)
	box.add_child(_bar(ravens.count(request), request.quantity))
	var reward := _reward_row(request)
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(reward)
	var swap := Button.new()
	swap.theme_type_variation = &"SecondaryButton"
	swap.custom_minimum_size = Vector2(0, 64)
	swap.focus_mode = Control.FOCUS_NONE
	swap.text = "Cambia" if ravens.can_swap else "Cambia dopo un'uscita"
	swap.disabled = not ravens.can_swap
	swap.pressed.connect(func() -> void:
		if not ravens.swap(request):
			swap.text = "I corvi non hanno altro"
			swap.disabled = true)
	box.add_child(swap)
	return panel


func _empty_card() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.modulate.a = 0.6
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 12)
	panel.add_child(box)
	box.add_child(_icon(Ravens.ICON, 64))
	var words := _label("Un altro corvo arriva dopo la prossima uscita", 20, PARCHMENT)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(words)
	return panel


# --- pietre ---------------------------------------------------------------

func _refresh_stones() -> void:
	_clear(%StoneList)
	if not _stone or not _stone.id in Saga.stones:
		_stone = null
		for stone: StoneData in Saga.all_stones():
			if stone.id in Saga.stones:
				_stone = stone
	for stone: StoneData in Saga.all_stones():
		var read: bool = stone.id in Saga.stones
		var button := Button.new()
		button.theme_type_variation = &"SlotSelected" if stone == _stone else &"IconButton"
		button.custom_minimum_size = Vector2(0, 64)
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = not read
		button.text = "   " + (stone.title if read else _where_is(stone))
		button.pressed.connect(func() -> void:
			_stone = stone
			refresh())
		%StoneList.add_child(button)
	%StoneTitle.text = _stone.title if _stone else "Le pietre di Ásta"
	%StoneText.text = _stone.text if _stone else "Qualcuno incide righe sulle pietre e le lascia in giro. Una a uscita, nelle terre: la minimappa la segna."


## Dove cercarne una non letta, senza svelarne il titolo.
func _where_is(stone: StoneData) -> String:
	if stone.kings_needed > Progress.kings.size():
		return "Più avanti"
	var place := Catalog.place(stone.place)
	return "Da trovare · %s" % (place.title if place else "in qualche terra")


# --- conti ----------------------------------------------------------------

func _refresh_records() -> void:
	_clear(%RecordGrid)
	var foes: int = Saga.tally(&"killed")
	var rows := [
		["Forza", _player.power()],
		["Livello", Progress.level],
		["Uscite", Saga.tally(&"day")],
		["Nemici abbattuti", foes],
		["Re abbattuti", "%d di %d" % [Progress.kings.size(), Progress.KINGS.size()]],
		["Sigilli spezzati", Saga.tally(&"seal")],
		["Luoghi visti", _places_seen()],
		["Piano più profondo", Saga.deepest() if Saga.deepest() > 0 else "–"],
		["Bauli aperti", Saga.tally(&"chest")],
		["Oggetti creati", Saga.tally(&"made")],
		["Richieste dei corvi", Saga.ravens.served_count],
		["Cadute", Saga.tally(&"death")],
	]
	for row: Array in rows:
		var panel := PanelContainer.new()
		panel.theme_type_variation = &"DetailPanel"
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override(&"separation", -4)
		panel.add_child(box)
		var number := _label(str(row[1]), 42, ICE)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(number)
		var what := _label(row[0], 20, PARCHMENT)
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(what)
		%RecordGrid.add_child(panel)


func _places_seen() -> String:
	var all := Catalog.places()
	var seen := all.filter(func(place: PlaceData) -> bool: return Saga.tally(&"place", place.id) > 0).size()
	return "%d di %d" % [seen, all.size()]


# --- diario ---------------------------------------------------------------

## Gli ultimi messaggi, il più nuovo in alto, con quanto tempo fa.
func _refresh_log() -> void:
	_clear(%LogList)
	if MessageLog.lines.is_empty():
		%LogList.add_child(_label("Qui si rilegge quello che è successo da quando giochi", 22, PARCHMENT))
	for line in MessageLog.lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 16)
		var icon := _icon(line.icon, 40)
		row.add_child(icon)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override(&"separation", -2)
		words.add_child(_label(line.title, 22, ICE))
		if line.text:
			var text := _label(line.text, 20, PARCHMENT)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.add_child(text)
		row.add_child(words)
		var ago := (Time.get_ticks_msec() - int(line.at)) / 60000
		row.add_child(_label("adesso" if ago < 1 else "%d min fa" % ago if ago < 60 else "%d h fa" % (ago / 60), 20, BRONZE))
		%LogList.add_child(row)


# --- pezzi ----------------------------------------------------------------

func _reward_row(objective: ObjectiveData) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var fame := _icon(FAME_ICON, 26)
	fame.modulate = BRONZE
	row.add_child(fame)
	row.add_child(_label("%d Fama" % objective.fame, 20, BRONZE))
	for item: ItemData in objective.rewards:
		row.add_child(_icon(item.icon, 40))
		row.add_child(_label("%s ×%d" % [item.display_name, objective.rewards[item]], 20, PARCHMENT))
	return row


func _bar(value: int, most: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"CraftProgress"
	bar.custom_minimum_size = Vector2(0, 8)
	bar.show_percentage = false
	bar.max_value = most
	bar.value = value
	return bar


func _icon(texture: Texture2D, side: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon


func _label(text: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size_px)
	label.add_theme_color_override(&"font_color", color)
	return label


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
