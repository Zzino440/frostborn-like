extends VBoxContainer
## Linguetta «Rune» della schermata Eroe: tre famiglie da otto, e sotto una scheda per famiglia. La scheda mostra la prossima
## da incidere, o quella toccata nella fila. «Rincidi» le fa tornare tutte da scegliere, gratis, ma solo nella base.

const AETT_NAMES := ["Freyr", "Hagall", "Týr"]
const AMONG := ["", "è rimasta una famiglia sola", "scegline una fra queste due", "scegline una fra queste tre"]   ## per famiglie non finite

var _player: Node
var _branches: Array[RuneBranch] = []
var _cards: Array[RuneCard] = []
var _picked: Array[RuneData] = [null, null, null]   ## toccata nella fila (null = la prossima)
var _status := Label.new()
var _forget := Button.new()


func _ready() -> void:
	for aett: int in RuneData.Aett.values():
		var row := HBoxContainer.new()
		var title := Label.new()
		title.text = AETT_NAMES[aett]
		title.theme_type_variation = &"SectionLabel"
		title.custom_minimum_size.x = 84.0
		row.add_child(title)
		var branch := RuneBranch.new(aett)
		for cell in branch.cells:
			cell.pressed.connect(_pick.bind(aett, cell.rune))
		row.add_child(branch)
		_branches.append(branch)
		add_child(row)
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 48.0
	add_child(line)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_status)
	_forget.text = "  Rincidi  "
	_forget.theme_type_variation = &"SecondaryButton"
	_forget.custom_minimum_size = Vector2(120.0, 48.0)
	_forget.focus_mode = Control.FOCUS_NONE
	_forget.pressed.connect(_ask_forget)
	line.add_child(_forget)
	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override(&"separation", 12)
	add_child(cards)
	for aett: int in RuneData.Aett.values():
		var card := RuneCard.new()
		card.carve_pressed.connect(_carve)
		cards.add_child(card)
		_cards.append(card)
	%AskForget.confirmed.connect(func() -> void:
		Progress.forget_runes()
		%CarveSound.play())


func bind(player: Node) -> void:
	_player = player


## Alla riapertura le schede tornano alle prossime da incidere.
func reset() -> void:
	_picked.fill(null)


func refresh() -> void:
	var can_carve: bool = Progress.rune_points() > 0
	var next: Array[RuneData] = [null, null, null]
	for rune in Progress.choices():
		next[rune.aett] = rune
	for aett: int in RuneData.Aett.values():
		var shown := _picked[aett] if _picked[aett] else next[aett] if next[aett] else _branches[aett].cells[-1].rune
		_branches[aett].show_runes(next[aett], can_carve, shown)
		_cards[aett].show_rune(shown, next[aett], can_carve)
	_status.theme_type_variation = &"AccentLabel" if can_carve else &"DimLabel"
	_status.text = _status_text()
	var home := _at_home()
	_forget.visible = not Progress.carved.is_empty()
	_forget.disabled = not home
	_forget.text = "  Rincidi  " if home else "  Si rincidono al focolare  "


func _status_text() -> String:
	var points: int = Progress.rune_points()
	if points > 0:
		return "Hai %s da incidere: %s" % ["una runa" if points == 1 else "%d rune" % points, AMONG[Progress.choices().size()]]
	if Progress.choices().is_empty():
		return "Le hai incise tutte: nessuno, da vivo, ne ha portate tante"
	return "La prossima runa arriva al livello %d, o quando cade un re dei tumuli" % Progress.next_rune_level()


## Dentro il recinto della base, dove sta il focolare.
func _at_home() -> bool:
	var plot := get_tree().get_first_node_in_group(&"base_plot") as BasePlot
	return plot != null and plot.in_plot(plot.cell_at(_player.global_position))


func _pick(aett: int, rune: RuneData) -> void:
	_picked[aett] = rune
	refresh()


func _carve(rune: RuneData) -> void:
	_picked[rune.aett] = null
	if not Progress.carve(rune):
		return
	%CarveSound.play()
	Input.vibrate_handheld(30)
	for cell in _branches[rune.aett].cells:
		if cell.rune == rune:
			cell.flash()


func _ask_forget() -> void:
	var count: int = Progress.carved.size()
	%AskForget.ask("Rincidere le rune?", ("La runa torna da scegliere" if count == 1 else "Le %d rune tornano da scegliere" % count)
			+ ": non costa niente, e puoi rifarlo quando vuoi.", "Cancella e riscegli")
