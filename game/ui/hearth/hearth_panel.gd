extends ScreenPanel
## Focolare, cioè il livello della base (Hearth, docs/progression.md → «Il focolare»): si apre toccando il focolare.
## A sinistra i sette gradini come un sentiero, dal fuoco spento all'ultimo, ognuno con le icone di quello che apre;
## toccandone uno si vede cosa apre, cosa chiede e com'è il fuoco a quel gradino (HearthModel).
## In mezzo il gradino scelto: costo contato su zaino e bauli, il re da abbattere, «Alza il fuoco» (solo il prossimo) e
## «Segna» per seguirlo dall'HUD. A destra il riposo: cosa dà, quanto dura e i pezzi che renderebbero la casa più comoda.
## Linguetta «La casa»: chi vive attorno al fuoco e chi può ancora arrivare (Folk, docs/folk.md). Linguetta «Giuramenti», dal
## gradino che li apre: OathsTab.

const KING_ICON := preload("res://assets/ui/icons/ui_king.tres")
const REST_ICON := preload("res://assets/ui/icons/ui_fire.tres")
const COMFORT_ICON := preload("res://assets/ui/icons/ui_house.tres")
const PIN_ICON := preload("res://assets/ui/icons/ui_pin.tres")
const MODEL := preload("res://game/ui/hearth/hearth_model.tscn")
const FAR := Color(1.0, 1.0, 1.0, 0.4)      ## icone di quello che aprono i gradini lontani

var _picked := 0                      ## gradino mostrato (0 = il prossimo, o l'ultimo se è al massimo)
var _model: HearthModel               ## uno solo, spostato da un disegno all'altro del pannello
var _rethinking := false              ## «Ripensa le rune» toccato una volta: aspetta la conferma
var _tab := &"fire"                    ## linguetta: &"fire", &"home", &"oaths"
var _promise: Array[OathData] = []     ## giuramenti toccati e non ancora giurati


func _bound() -> void:
	Hearth.changed.connect(refresh)
	Saga.changed.connect(refresh)
	_player.inventory.changed.connect(refresh)
	Progress.changed.connect(refresh)
	Folk.changed.connect(refresh)
	visibility_changed.connect(_forget_choices)
	%Fire.pressed.connect(_show_tab.bind(&"fire"))
	%Home.pressed.connect(_show_tab.bind(&"home"))
	%Oaths.pressed.connect(_show_tab.bind(&"oaths"))


func _refresh() -> void:
	%Title.text = "Focolare spento" if not Hearth.is_lit() else "Focolare %d · %s" % [Hearth.level, Hearth.data(Hearth.level).title]
	if _model and _model.get_parent():
		_model.get_parent().remove_child(_model)
	for child in %Body.get_children():
		%Body.remove_child(child)
		child.queue_free()
	var tabs := {fire = %Fire, home = %Home, oaths = %Oaths}
	for tab: StringName in tabs:
		tabs[tab].theme_type_variation = &"SlotSelected" if tab == _tab else &"IconButton"
	%Oaths.visible = Hearth.oaths.most() > 0
	if _tab == &"oaths":
		%Title.text = "Giuramenti · una regola più dura, più Fama"
		var oaths := OathsTab.new(_promise)
		oaths.swore.connect(_on_swore)
		%Body.add_child(oaths)
		return
	if _tab == &"home":
		%Title.text = "La casa · per ora ci sei solo tu" if Folk.here.is_empty() else "La casa · in %d attorno al fuoco" % (Folk.here.size() + 1)
		for person in Folk.people():
			%Body.add_child(HomeCard.new(person))
		return
	var step := Hearth.data(_picked if _picked > 0 else mini(Hearth.level + 1, Hearth.levels().size()))
	%Body.add_child(_path(step))
	%Body.add_child(_step(step))
	%Body.add_child(_rest())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_model) and not _model.is_inside_tree():
		_model.free()


## Riaperto, il pannello riparte dal prossimo gradino.
func _forget_choices() -> void:
	_picked = 0
	_rethinking = false
	_tab = &"fire"
	_promise.clear()


func _show_tab(tab: StringName) -> void:
	_tab = tab
	refresh()


## Come per un gradino nuovo: prima si vede la fiammata, poi la promessa.
func _on_swore() -> void:
	hide()
	for fire: BaseHearth in get_tree().get_nodes_in_group(BaseHearth.GROUP):
		fire.flare()
		fire.swell_sound.play()
	var oaths := Hearth.oaths.sworn
	GameEvents.announced_with.emit("Hai giurato", oaths[0].words if oaths.size() == 1 else Hearth.oaths.names(),
			oaths.map(func(oath: OathData) -> Texture2D: return oath.icon))


# --- Il sentiero dei gradini ---------------------------------------------------------------------------------

func _path(shown: HearthLevelData) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 308
	column.add_theme_constant_override(&"separation", 8)
	for entry in Hearth.levels():
		var done := entry.level <= Hearth.level
		var next := entry.level == Hearth.level + 1
		var row := Button.new()
		row.theme_type_variation = &"ChoiceButton"
		row.toggle_mode = true
		row.button_pressed = entry == shown
		row.focus_mode = Control.FOCUS_NONE
		row.custom_minimum_size.y = 66
		row.pressed.connect(_pick.bind(entry.level))
		var line := HBoxContainer.new()
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		line.add_theme_constant_override(&"separation", 14)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
		var number := _label(str(entry.level), &"TitleLabel", Ink.EMBER if done else (Ink.ICE if next else Ink.FAINT))
		number.custom_minimum_size.x = 30
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(number)
		var words := VBoxContainer.new()
		words.add_theme_constant_override(&"separation", -4)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(words)
		words.add_child(_label(entry.title, &"Label", Color.WHITE if done or next else Ink.FAINT))
		words.add_child(_label("Acceso" if done else ("Il prossimo" if next else _wants(entry)), &"DimLabel",
				Ink.EMBER if done else (Ink.ICE if next else Ink.FAINT)))
		var gifts := GridContainer.new()
		gifts.columns = 2 if entry.icons.size() < 5 else 3
		gifts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gifts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for icon in entry.icons:
			gifts.add_child(_icon(icon, 24, Color.WHITE if done or next else FAR))
		line.add_child(gifts)
		column.add_child(row)
	return column


func _pick(level: int) -> void:
	_picked = level
	refresh()


## Riga sotto i gradini lontani: il re che chiedono, se non è ancora caduto.
func _wants(entry: HearthLevelData) -> String:
	return "Dopo re %s" % _king(entry).get_slice(" ", 0) if entry.king != &"" and not Progress.has_beaten(entry.king) else "Più avanti"


func _king(entry: HearthLevelData) -> String:
	return Saga.king_name(entry.king)


# --- Il gradino scelto ---------------------------------------------------------------------------------------

func _step(step: HearthLevelData) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var whole := VBoxContainer.new()
	whole.add_theme_constant_override(&"separation", 10)
	panel.add_child(whole)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 14)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	whole.add_child(top)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 300
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 8)
	top.add_child(box)
	top.add_child(_fire(step))
	box.add_child(_label(step.title, &"TitleLabel"))
	box.add_child(_label("Cosa apre", &"SectionLabel"))
	var opens := VBoxContainer.new()
	opens.name = "Opens"
	opens.add_theme_constant_override(&"separation", 6)
	box.add_child(opens)
	for i in step.opens.size():
		opens.add_child(_open(step.icons[i], step.opens[i], Color.WHITE))
	if step.level > 1:                                # al primo il riposo è già una delle cose che apre
		for gain in step.rest:
			opens.add_child(_open(REST_ICON, "Da riposato: %s" % StatModifier.describe(gain.stat, gain.value), Ink.EMBER))
	if step.level <= Hearth.level:
		return panel
	box.add_child(_label("Cosa serve", &"SectionLabel"))
	var needs := HBoxContainer.new()
	needs.add_theme_constant_override(&"separation", 14 if step.cost.size() < 4 else 8)
	box.add_child(needs)
	for item: ItemData in step.cost:
		needs.add_child(_need(item, step.cost[item], 84.0 if step.cost.size() < 4 else 68.0))
	for hint in _where(step):
		box.add_child(hint)
	if step.king != &"":
		var fell := Progress.has_beaten(step.king)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		row.add_child(_icon(KING_ICON, 40, Ink.ICE if fell else Ink.SHORT))
		row.add_child(_label(("%s è caduto" if fell else "Prima deve cadere %s") % _king(step), &"Label", Ink.ICE if fell else Ink.SHORT))
		box.add_child(row)
	whole.add_child(_buttons(step))
	return panel


func _open(icon: Texture2D, text: String, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	row.add_child(_icon(icon, 34, color))
	row.add_child(_wrapped(text, &"Label"))
	return row


## Il fuoco com'è a quel gradino, dal vivo.
func _fire(step: HearthLevelData) -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.2
	if not _model:
		_model = MODEL.instantiate()
		_model.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_model)
	_model.show_level.call_deferred(step.level)       # appena nato non ha ancora il suo focolare
	var when := _label("Adesso" if step.level == Hearth.level else ("Com'era" if step.level < Hearth.level else "Come sarà"),
			&"DimLabel", Ink.EMBER if step.level == Hearth.level else Color.TRANSPARENT)
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(when)
	return column


## Dove si trova quello che manca («Argento del tumulo · Tumuli dei re»): una riga a materiale, al massimo due se c'è anche
## il re, e una in meno se i materiali sono quattro. Quello che si crea (assi, lingotti) non ne ha.
func _where(step: HearthLevelData) -> Array[Control]:
	var out: Array[Control] = []
	for item: ItemData in step.cost:
		if item.found != "" and Hearth.owned(item, _player) < step.cost[item] and out.size() < (3 if step.king == &"" else 2) - (1 if step.cost.size() > 3 else 0):
			out.append(_wrapped("%s · %s" % [item.display_name, item.found]))
	return out


func _need(item: ItemData, amount: int, side: float) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override(&"separation", 2)
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(side, side)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cell.add_child(slot)
	slot.ready.connect(slot.show_item.bind(item, 1, false))   # i colori della rarità vengono dal tema: serve lo slot nell'albero
	var have := Hearth.owned(item, _player)
	var count := _label("%d / %d" % [mini(have, 999), amount], &"NameLabel" if have >= amount else &"MissingLabel")
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(count)
	return cell


func _buttons(step: HearthLevelData) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	var is_next := step.level == Hearth.level + 1
	var raise := Button.new()
	raise.theme_type_variation = &"AccentButton"
	raise.focus_mode = Control.FOCUS_NONE
	raise.custom_minimum_size.y = 68
	raise.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raise.disabled = not (is_next and Hearth.can_raise() and Hearth.can_pay(_player))
	if not is_next:
		raise.text = "Prima il gradino %d" % (Hearth.level + 1)
	elif not Hearth.can_raise():
		raise.text = "Dopo re %s" % _king(step).get_slice(" ", 0)
	elif raise.disabled:
		raise.text = "Mancano materiali"
	else:
		raise.text = "Accendi il fuoco" if Hearth.level == 0 else "Alza il fuoco"
	raise.pressed.connect(_on_raise)
	row.add_child(raise)
	var pin := Button.new()
	pin.theme_type_variation = &"SecondaryButton"
	pin.focus_mode = Control.FOCUS_NONE
	pin.custom_minimum_size = Vector2(140, 68)
	var pinned := Saga.pinned == step
	pin.text = "Segnato" if pinned else "Segna"
	pin.icon = ItemSlot.TICK_ON if pinned else PIN_ICON
	pin.tooltip_text = "Tienilo sotto gli occhi mentre giochi"
	pin.pressed.connect(func() -> void: Saga.pin(null if Saga.pinned == step else step))
	row.add_child(pin)
	return row


## Prima si chiude il pannello, così la fiammata si vede; l'annuncio lo dà Hearth.
func _on_raise() -> void:
	if not visible:   # due tocchi insieme: un gradino solo
		return
	hide()
	Hearth.pay_and_raise(_player)


# --- Riposo e comodità ---------------------------------------------------------------------------------------

func _rest() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.custom_minimum_size.x = 296
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	panel.add_child(box)
	box.add_child(_label("Riposo", &"TitleLabel"))
	if not Hearth.is_lit():
		box.add_child(_wrapped("Acceso il fuoco, chi gli sta accanto riparte più forte."))
		return panel
	var lines := Hearth.rest_lines()
	if lines.size() < 3:
		box.add_child(_wrapped("Stare accanto al fuoco ti prepara al viaggio."))
	var gain := HBoxContainer.new()
	gain.add_theme_constant_override(&"separation", 12)
	gain.add_child(_icon(REST_ICON, 40, Ink.EMBER))
	var words := _wrapped("%s\nper %d minuti" % ["\n".join(lines), Hearth.rest_minutes()], &"Label")
	gain.add_child(words)
	box.add_child(gain)
	var most := Hearth.REST_MOST - Hearth.REST_MINUTES
	box.add_child(_label("Comodità della casa  %d / %d" % [mini(Hearth.comfort(), most), most], &"SectionLabel"))
	var ideas := Hearth.comfort_ideas()
	var raid := get_tree().get_first_node_in_group(&"raid")
	if Hearth.comfort() >= most:
		box.add_child(_wrapped("Più comoda di così non serve: si riposa al massimo."))
	elif not ideas.is_empty():
		box.add_child(_wrapped("Ogni punto è un minuto in più. Potresti fare:"))
		for piece in ideas.slice(0, 3 - int(raid and raid.is_known() and not Progress.carved.is_empty()) - int(lines.size() > 3)):
			box.add_child(_idea(piece))
	if raid and raid.is_known():
		box.add_child(_raid_button())
	if not Progress.carved.is_empty():
		box.add_child(_rethink())
	return panel


## Il corno di guerra sta accanto al fuoco: da qui si apre la stessa scheda.
func _raid_button() -> Control:
	var button := Button.new()
	button.theme_type_variation = &"SecondaryButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 68
	button.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	button.text = "Assalto"
	button.pressed.connect(func() -> void: get_tree().current_scene.get_node(^"Hud").open_panel(&"RaidPanel"))
	return button


## Le rune si rincidono al focolare, gratis: due tocchi, poi si apre la schermata Eroe per sceglierle di nuovo.
func _rethink() -> Control:
	var button := Button.new()
	button.theme_type_variation = &"DangerButton" if _rethinking else &"SecondaryButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 68
	button.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	button.text = "Sì, ricomincio da capo" if _rethinking else "Ripensa le rune (%d)" % Progress.carved.size()
	button.pressed.connect(_on_rethink)
	return button


func _on_rethink() -> void:
	if not _rethinking:
		_rethinking = true
		refresh()
		return
	Progress.forget_runes()
	get_tree().current_scene.get_node(^"Hud").open_panel(&"HeroPanel")


func _idea(piece: BuildPieceData) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	row.add_child(_icon(Hearth.icon_of(piece), 44, Color.WHITE))
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", -4)
	words.add_child(_label(piece.display_name, &"Label"))
	words.add_child(_label("+%d" % piece.comfort if Hearth.allows(piece) else "+%d · %s" % [piece.comfort, Hearth.needs(piece)], &"DimLabel"))
	row.add_child(words)
	return row


# --- Pezzi ---------------------------------------------------------------------------------------------------

func _label(text: String, variation: StringName, color := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color != Color.TRANSPARENT:
		label.add_theme_color_override(&"font_color", color)
	return label


func _wrapped(text: String, variation := &"DimLabel") -> Label:
	var label := _label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 180.0       # senza, appena nato va a capo a ogni lettera e il pannello resta alto così
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _icon(texture: Texture2D, side: int, color: Color) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.modulate = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
