extends ScreenPanel
## La scheda dell'orto (docs/ui.md → «Orto»): quattro solchi, quanto c'è in ognuno e quando arriva il prossimo pezzo. Un tocco su un
## solco lo sceglie e sotto si legge cosa ci si può mettere; «Raccogli» prende tutto, «Semina i solchi vuoti» usa i semi che ci
## sono. Niente da annaffiare, niente che marcisce.

const EMPTY_ICON := preload("res://assets/third_party/game_icons/herbs_bundle.svg")

const CALM := "Si semina una volta e ricresce da sola. Un pezzo ogni ora, e uno in più a ogni tuo viaggio. Non marcisce."
const FIND_SEEDS := "I semi si trovano raccogliendo cespugli di bacche e ciuffi di fibre."

var _garden: Garden
var _picked := 0
var _bars: Array[ProgressBar] = []
var _times: Array[Label] = []


func _ready() -> void:
	super()
	%Pick.pressed.connect(_gather)
	%Sow.pressed.connect(func() -> void:
		if _garden.sow_empty(_player) > 0:
			%SowSound.play())
	var tick := Timer.new()
	tick.autostart = true
	tick.timeout.connect(_tell_time)
	add_child(tick)


func _bound() -> void:
	_player.inventory.changed.connect(refresh)


## Lo apre l'HUD quando si tocca l'orto. Si comincia dal primo solco vuoto, se c'è.
func open(garden: Garden) -> void:
	if is_instance_valid(_garden):
		_garden.changed.disconnect(refresh)
	_garden = garden
	_garden.changed.connect(refresh)
	_picked = maxi(_garden.plants.find(null), 0)
	refresh()


func _refresh() -> void:
	if not is_instance_valid(_garden):
		hide()
		return
	_garden.update()
	for box: Control in [%Plots, %Choices]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_bars.clear()
	_times.clear()
	for i in Garden.PLOTS:
		%Plots.add_child(_plot(i))
	_choices()
	var ready := _garden.stock()
	%Pick.disabled = ready == 0
	%Pick.text = "Raccogli %d" % ready if ready > 0 else "Niente da raccogliere"
	var free := _garden.free_plots()
	var seeds: int = PlantData.all().reduce(func(n: int, plant: PlantData) -> int: return n + Supplies.count(plant.seed_item, _player), 0)
	var lacking := seeds == 0 and free > 0
	%Note.text = "\n".join(PackedStringArray(([] if lacking and free == Garden.PLOTS else [CALM]) + ([FIND_SEEDS] if lacking else [])))
	%Sow.visible = free > 0
	%Sow.disabled = seeds == 0
	%Sow.theme_type_variation = &"AccentButton" if ready == 0 else &"SecondaryButton"   # la cosa da fare adesso è una
	%Sow.text = "Non hai semi" if seeds == 0 else ("Semina il solco vuoto" if free == 1 else "Semina i solchi vuoti")
	_tell_time()


func _plot(i: int) -> Control:
	var plant := _garden.plants[i]
	var card := Button.new()
	card.name = "Plot%d" % i
	card.theme_type_variation = &"ChoiceButton"
	card.toggle_mode = true
	card.button_pressed = i == _picked
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.pressed.connect(func() -> void:
		_picked = i
		refresh())
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 6)
	card.add_child(column)
	var picture := HomeParts.icon(plant.gives.icon if plant else EMPTY_ICON, 80.0,
			Color.WHITE if plant else Color(1.0, 1.0, 1.0, 0.28))
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(picture)
	var title := HomeParts.label(plant.display_name if plant else "Vuoto", &"NameLabel", Color.TRANSPARENT if plant else HomeParts.DIM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var many := HomeParts.label("%d / %d" % [_garden.output.inventory.slots[i].quantity, Garden.EACH] if plant else " ", &"TitleLabel", HomeParts.AMBER)
	many.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(many)
	var bar := HomeParts.bar(0.0, 1.0)
	bar.modulate.a = 1.0 if plant else 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bar)
	_bars.append(bar)
	var when := HomeParts.label("", &"DimLabel")
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(when)
	_times.append(when)
	return card


## Cosa si può mettere nel solco scelto: un pulsante per pianta, coi semi che si hanno.
func _choices() -> void:
	var now := _garden.plants[_picked]
	%What.text = "Cosa ci semini?" if not now else "%s nel solco. Vuoi cambiare?" % now.display_name
	for plant in PlantData.all():
		var seeds := Supplies.count(plant.seed_item, _player)
		var here := plant == now
		var out := HomeParts.button("%s\n%s" % [plant.display_name, "È già qui" if here else ("%d semi" % seeds if seeds != 1 else "1 seme") if seeds > 0 else "Nessun seme"],
				&"SecondaryButton", seeds > 0 and not here)
		out.name = "Sow_%s" % plant.id
		out.custom_minimum_size.y = 76.0
		out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		out.icon = plant.seed_item.icon
		out.expand_icon = true
		out.alignment = HORIZONTAL_ALIGNMENT_LEFT
		out.add_theme_constant_override(&"icon_max_width", 56)
		out.pressed.connect(func() -> void:
			if _garden.sow(_picked, plant, _player):
				%SowSound.play()
				_picked = maxi(_garden.plants.find(null), 0) if _garden.free_plots() > 0 else _picked
				refresh()
			else:
				GameEvents.notice.emit(plant.gives.icon, "Zaino pieno", "Prima fai posto al raccolto."))
		%Choices.add_child(out)


## Ogni secondo cambiano solo barre e minuti: i pulsanti restano sotto il dito.
func _tell_time() -> void:
	if not is_visible_in_tree() or not is_instance_valid(_garden) or _bars.is_empty():
		return
	for i in Garden.PLOTS:
		var full := _garden.output.inventory.slots[i].quantity >= Garden.EACH
		_bars[i].value = _garden.grown(i) if _garden.plants[i] else 0.0
		_times[i].text = "" if not _garden.plants[i] else ("Piena" if full else
				"Fra %s" % HomeParts.time(Garden.EVERY - (_garden.home_now() - _garden.since[i])))


func _gather() -> void:
	var got := 0
	for i in Garden.PLOTS:
		if not _garden.output.inventory.slots[i].is_empty():
			got += Supplies.collect(_garden.output, i, _player)
	if got > 0:
		%TakeSound.play()
	refresh()
