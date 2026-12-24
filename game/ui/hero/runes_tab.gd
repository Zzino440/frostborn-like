extends VBoxContainer
## Linguetta «Rune» della schermata Eroe: tre famiglie da otto, e sotto una scheda per famiglia. La scheda mostra la prossima
## da incidere, o quella toccata nella fila: tenendo premuto «Incidi» la si scava nella pietra (RuneCard). In fondo a ogni fila
## le tacche della sua via: toccandole, sotto ci sono i tre passi al posto delle rune; quando una runa ne apre uno si va lì da
## soli. «Rincidi» le fa tornare tutte da scegliere, gratis, ma solo nella base.

signal rune_carved

const AETT_NAMES := ["Freyr", "Hagall", "Týr"]
const CARVE_DB := -11.0
const AMONG := ["", "è rimasta una famiglia sola", "scegline una fra queste due", "scegline una fra queste tre"]   ## per famiglie non finite

var _player: Node
var _branches: Array[RuneBranch] = []
var _cards: Array[RuneCard] = []
var _picked: Array[RuneData] = [null, null, null]   ## toccata nella fila (null = la prossima)
var _notches: Array[WayNotches] = []
var _steps: Array[StepCard] = []
var _way: WayData                      ## via mostrata sotto (null = le rune)
var _status := Label.new()
var _forget := RoomyButton.new()
var _hushing: Tween


func _ready() -> void:
	for aett: int in RuneData.Aett.values():
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		var title := Label.new()
		title.text = AETT_NAMES[aett]
		title.theme_type_variation = &"SectionLabel"
		title.custom_minimum_size.x = 76.0
		row.add_child(title)
		var branch := RuneBranch.new(aett)
		for cell in branch.cells:
			cell.pressed.connect(_pick.bind(aett, cell.rune))
		row.add_child(branch)
		_branches.append(branch)
		var notches := WayNotches.new(Progress.way_of(aett))
		notches.pressed.connect(_show_way.bind(notches.way))
		row.add_child(notches)
		_notches.append(notches)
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
	_forget.pressed.connect(func() -> void:
		if _way:
			_show_way(null)
		else:
			_ask_forget())
	line.add_child(_forget)
	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override(&"separation", 12)
	add_child(cards)
	for aett: int in RuneData.Aett.values():
		var card := RuneCard.new()
		card.carving.connect(_start_sound)
		card.let_go.connect(_hush)
		card.carve_pressed.connect(_carve)
		cards.add_child(card)
		_cards.append(card)
	for i in Progress.way_of(RuneData.Aett.FREYR).steps.size():
		var card := StepCard.new()
		card.hide()
		cards.add_child(card)
		_steps.append(card)
	Progress.step_opened.connect(_on_step_opened)
	%AskForget.confirmed.connect(func() -> void:
		Progress.forget_runes()
		%ForgetSound.play())


func bind(player: Node) -> void:
	_player = player


## Alla riapertura le schede tornano alle prossime da incidere.
func reset() -> void:
	_picked.fill(null)
	_way = null


func refresh() -> void:
	var can_carve: bool = Progress.rune_points() > 0
	var next: Array[RuneData] = [null, null, null]
	for rune in Progress.choices():
		next[rune.aett] = rune
	for aett: int in RuneData.Aett.values():
		var shown := _picked[aett] if _picked[aett] else next[aett] if next[aett] else _branches[aett].cells[-1].rune
		_branches[aett].show_runes(next[aett], can_carve, null if _way else shown)
		_cards[aett].show_rune(shown, next[aett], can_carve)
		_cards[aett].visible = _way == null
		_notches[aett].show_way(Progress.carved_in(aett), _way == _notches[aett].way)
	for i in _steps.size():
		_steps[i].visible = _way != null
		if _way:
			_steps[i].show_step(_way.steps[i], _way, Progress.carved_in(_way.aett), can_carve)
	_status.theme_type_variation = &"AccentLabel" if can_carve or _way else &"DimLabel"
	_status.text = "%s, %s" % [_way.title, _way.line] if _way else _status_text()
	var home := at_home()
	_forget.visible = _way != null or not Progress.carved.is_empty()
	_forget.disabled = not _way and not home
	_forget.text = "  Torna alle rune  " if _way else "  Rincidi  " if home else "  Si rincidono al focolare  "


func _status_text() -> String:
	var points: int = Progress.rune_points()
	if points > 0:
		return "Hai %s da incidere: %s" % ["una runa" if points == 1 else "%d rune" % points, AMONG[Progress.choices().size()]]
	if Progress.choices().is_empty():
		return "Le hai incise tutte: nessuno, da vivo, ne ha portate tante"
	return "La prossima runa arriva al livello %d, o quando cade un re dei tumuli" % Progress.next_rune_level()


## Dentro il recinto della base, dove sta il focolare: solo lì si rincide e si cambia l'urlo sul pulsante.
func at_home() -> bool:
	var plot := get_tree().get_first_node_in_group(&"base_plot") as BasePlot
	return plot != null and plot.in_plot(plot.cell_at(_player.global_position))


func _pick(aett: int, rune: RuneData) -> void:
	_picked[aett] = rune
	_way = null
	refresh()


## I tre passi di quella via; toccando la stessa un'altra volta (o null) tornano le rune.
func _show_way(way: WayData) -> void:
	_way = way if way != _way else null
	refresh()


## La runa appena incisa ha aperto un passo: accesa la pietra, è quello che si vede.
func _on_step_opened(step: WayStepData, way: WayData) -> void:
	while _cards.any(func(card: RuneCard) -> bool: return card.is_busy()):
		await get_tree().process_frame
	if not is_visible_in_tree():
		return
	_way = way
	refresh()
	_notches[way.aett].flash()
	for card in _steps:
		card.flash(step)
	%WaySound.play()
	Haptics.buzz(70)


func _carve(rune: RuneData) -> void:
	_picked[rune.aett] = null
	if Progress.carve(rune):
		_branches[rune.aett].light_up(rune)
		rune_carved.emit()


## Lo scalpello suona da quando si preme: i colpi cadono insieme a quelli che si vedono.
func _start_sound() -> void:
	if _hushing:
		_hushing.kill()
	%CarveSound.volume_db = CARVE_DB
	%CarveSound.play()


## Lasciata a metà: il suono si spegne lì.
func _hush() -> void:
	_hushing = create_tween()
	_hushing.tween_property(%CarveSound, ^"volume_db", -60.0, 0.15)
	_hushing.tween_callback(%CarveSound.stop)


func _ask_forget() -> void:
	var count: int = Progress.carved.size()
	%AskForget.ask("Rincidere le rune?", ("La runa torna da scegliere" if count == 1 else "Le %d rune tornano da scegliere" % count)
			+ ": non costa niente, e puoi rifarlo quando vuoi.", "Cancella e riscegli")
