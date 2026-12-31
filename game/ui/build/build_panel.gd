extends Control
## Modalità costruzione (bozza CostruzioneD kit D del canvas UI, docs/ui.md → "Costruzione"): pezzi nella colonna a
## sinistra col costo (rosso se manca), legno in alto a destra, Chiudi. La camera si allarga sul recinto (PlayerCamera).
## Scelto un pezzo compare il fantasma (verde = si può, rosso col motivo) dove serve (PlotSnap: il buco nel pavimento, il
## contorno della casa, contro un muro); si sposta toccando o trascinandolo, ✓ o un tocco sul fantasma lo costruisce (il legno
## si toglie e il fantasma passa al posto dopo), ✗ lo toglie. Senza pezzo scelto, toccare un pezzo costruito lo evidenzia con
## Sposta (lo stesso fantasma, gratis: `_moving`) e Smantella (+ legno restituito: tutto il costo, anche dei muri che restano
## senza pavimento). Il baule si gira con Ruota (quarti di giro) e si smantella solo vuoto; un pavimento con sopra un baule non
## si smantella. Il focolare si può solo spostare. Una porta o una finestra puntata su un muro ne prende il posto, gratis
## (BasePlot.swap_at). Accanto a Smantella c'è Potenzia (costo del livello successivo,
## docs/gameplay.md → «Livelli di pavimenti e muri»): il pezzo resta evidenziato al nuovo livello. «Tutti» potenzia insieme quelli
## come lui: il primo tocco li evidenzia e dice quanto costano, il secondo conferma.
## Trascinare fuori dal fantasma sposta la vista entro il recinto. Il root ferma i tocchi: col pannello aperto
## joystick e bersagli non li ricevono (l'HUD nasconde i suoi comandi e ferma il PG).
## Linguette Strutture | Arredi (canvas CostruzioneD): gli arredi (bauli e stazioni) si creano dal Crafting e qui si
## vedono solo quelli che si hanno nello zaino, con ×N al posto del costo; smantellati tornano nello zaino. «Crea» porta alle loro
## ricette; «Posa», nel Crafting e nello Zaino, apre qui con l'arredo già in mano (`take`).
## Materiali e arredi sono quelli dello zaino e, da casa, dei bauli (Supplies): in alto a destra il totale di quello che serve al
## pezzo scelto (o il legno), con «N nei bauli». Smantellando, quello che non entra nello zaino va nei bauli.
## Un pezzo che il focolare non apre ancora resta nella colonna, spento, con «Focolare N» (Hearth.allows).

signal craft_asked                    ## «Crea» fra gli arredi: apre il Crafting l'HUD

const OK_COLOR := Color(0.45, 0.9, 0.45, 0.45)
const BAD_COLOR := Color(0.95, 0.32, 0.28, 0.45)
const PICK_COLOR := Color(0.56, 0.84, 0.95, 0.5)
const TAP_SLOP := 12.0        ## px: oltre, il tocco diventa un trascinamento
const GRAB_RADIUS := 60.0     ## px dalla figura del fantasma: si trascina lui invece della vista
const TOUCH_RADIUS := 26.0    ## px: un tocco così vicino è sul fantasma, e lo costruisce
const GLIDE := 0.08           ## s: il fantasma scivola da un posto all'altro
const WAVE := 0.07            ## s: fra un pezzo e l'altro, potenziandoli insieme
const WOOD := preload("res://data/items/resources/res_wood_base.tres")
const CLOSE_ICON := preload("res://assets/ui/icons/ui_close.tres")
const CHECK_ICON := preload("res://assets/ui/icons/ui_check.tres")
const MOVE_ICON := preload("res://assets/ui/icons/ui_move.tres")
const ROTATE_ICON := preload("res://assets/ui/icons/ui_rotate.tres")
const PLACE_SOUNDS := {   ## toccano terra col pezzo (PieceFx.FALL)
	BuildPieceData.Made.WOOD: preload("res://game/ui/sounds/build_place.tres"),
	BuildPieceData.Made.STONE: preload("res://game/ui/sounds/build_place_stone.tres"),
	BuildPieceData.Made.IRON: preload("res://game/ui/sounds/build_place_iron.tres"),
	BuildPieceData.Made.BANNER: preload("res://game/ui/sounds/build_place_banner.tres"),
	BuildPieceData.Made.FUR: preload("res://game/ui/sounds/build_place_fur.tres"),
	BuildPieceData.Made.EARTH: preload("res://game/ui/sounds/build_place_earth.tres"),
}
const REMOVE_SOUND := preload("res://game/ui/sounds/build_remove.tres")
const UPGRADE_SOUND := preload("res://game/ui/sounds/build_upgrade.tres")
const REJECT_SOUND := preload("res://game/ui/sounds/inv_reject.tres")
const VOLUME := -8.0          ## dB dei suoni di posa, smantella e potenzia
const GRID_SHADER := preload("res://game/systems/building/plot_grid.gdshader")
const STRUCTURES_ICON := preload("res://assets/ui/icons/ui_structures.tres")
const FURNITURE_ICON := preload("res://assets/ui/icons/ui_furniture.tres")
const TAB_TITLES := ["Strutture", "Arredi"]

var _player: Node
var _plot: BasePlot
var _piece: BuildPieceData            ## pezzo scelto; null = nessuno
var _spot: Variant                    ## dove sta il fantasma: casella (Vector2i) o bordo (Vector3i)
var _reason := ""                     ## "" = si può costruire qui
var _turn := 0                        ## verso dell'arredo fantasma, in quarti di giro: le spalle al muro, finché non lo gira il giocatore
var _turned := false                  ## lo ha girato lui: il verso resta quello
var _ghost: Node3D
var _ghost_top := 0.0                 ## altezza della sua figura (m)
var _last: Variant                    ## gli ultimi due posti costruiti con questo pezzo: il prossimo li segue
var _before: Variant
var _moving: Variant                  ## da dove viene il pezzo che si sta spostando; null = se ne costruisce uno nuovo
var _covered: Node3D                  ## il muro di cui il fantasma prenderebbe il posto: intanto non si vede
var _target: Variant                  ## pezzo costruito evidenziato per spostarlo o smantellarlo
var _target_top := 0.0
var _together: Array = []             ## i pezzi che «Tutti» sta per potenziare, evidenziati: il secondo tocco conferma
var _working := false                 ## li sta potenziando, uno dopo l'altro: intanto i tocchi non valgono
var _pressed := false
var _moved := false
var _grab_ghost := false
var _grab := Vector3.ZERO             ## dal punto a terra sotto il dito alla base del fantasma: preso in alto, non deve saltare
var _press := Vector2.ZERO
var _slots: Array[Button] = []
var _costs: Array[Dictionary] = []    ## per pulsante: materiale → etichetta della quantità
var _names: Array[Label] = []
var _locks: Array[Label] = []          ## «Focolare N» sui pezzi ancora chiusi
var _tiles: Array[Control] = []
var _tab := 0                         ## 0 = Strutture, 1 = Arredi
var _tabs: Array[Button] = []
var _title: Label
var _scroll: ScrollContainer
var _empty: Label
var _make: Button
var _ghost_mat := StandardMaterial3D.new()
var _pick_mat := StandardMaterial3D.new()
var _grid_mesh: MeshInstance3D           ## griglia a terra, solo col pannello aperto

var _grid: GridContainer
var _stock: HBoxContainer               ## in alto a destra: quanto si ha di quello che serve
var _stored: Dictionary[ItemData, int] = {}   ## contenuto dei bauli, riletto a ogni _refresh
var _hint: Label
var _actions: HBoxContainer
var _confirm: Button
var _rotate: Button
var _why: Label
var _remove: HBoxContainer
var _remove_button: Button
var _move_button: Button
var _upgrade_button: Button
var _all_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for mat in [_ghost_mat, _pick_mat]:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pick_mat.albedo_color = PICK_COLOR
	_build_ui()
	visibility_changed.connect(_on_visibility_changed)
	set_process(false)


func bind(player: Node) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)


# --- Interfaccia ---------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var column := PanelContainer.new()
	column.theme_type_variation = &"GlassPanel"
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	column.custom_minimum_size.x = 212
	add_child(column)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 12)
	column.add_child(halves)
	var rail := VBoxContainer.new()
	rail.add_theme_constant_override(&"separation", 10)
	halves.add_child(rail)
	var rail_pad := Control.new()
	rail_pad.custom_minimum_size.y = 12
	rail.add_child(rail_pad)
	for i in TAB_TITLES.size():
		var tab := RoomyButton.new()
		tab.custom_minimum_size = Vector2(52, 52)
		tab.focus_mode = Control.FOCUS_NONE
		tab.icon = [STRUCTURES_ICON, FURNITURE_ICON][i]
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.add_theme_constant_override(&"icon_max_width", 26)
		tab.tooltip_text = TAB_TITLES[i]
		tab.pressed.connect(_on_tab.bind(i))
		rail.add_child(tab)
		_tabs.append(tab)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(list)
	var pad := Control.new()
	pad.custom_minimum_size.y = 12
	list.add_child(pad)
	_title = Label.new()
	_title.theme_type_variation = &"NameLabel"
	_title.add_theme_font_size_override(&"font_size", 26)
	list.add_child(_title)
	_scroll = ScrollContainer.new()   # più di cinque arredi non stanno in altezza
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 12
	_scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(_scroll)
	var pieces := VBoxContainer.new()
	pieces.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(pieces)
	_grid = GridContainer.new()
	_grid.columns = 1
	_grid.add_theme_constant_override(&"h_separation", 8)
	_grid.add_theme_constant_override(&"v_separation", 6)
	pieces.add_child(_grid)
	_empty = Label.new()
	_empty.text = "Crea banco, fucina, bauli e arredi dal Crafting: li trovi qui"
	_empty.theme_type_variation = &"DimLabel"
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.custom_minimum_size.x = 110
	pieces.add_child(_empty)
	_make = RoomyButton.new()
	_make.text = "Crea"
	_make.tooltip_text = "Le ricette degli arredi"
	_make.custom_minimum_size = Vector2(110, 48)
	_make.focus_mode = Control.FOCUS_NONE
	_make.pressed.connect(craft_asked.emit)
	list.add_child(_make)
	list.add_child(pad.duplicate())

	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 16)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.position = Vector2(-32, 20)
	add_child(top)
	var pill := PanelContainer.new()
	pill.theme_type_variation = &"Pill"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pill)
	_stock = HBoxContainer.new()
	_stock.add_theme_constant_override(&"separation", 6)
	pill.add_child(_stock)
	var close := _icon_button(CLOSE_ICON, "Chiudi [B]")
	close.theme_type_variation = &"CloseButton"
	close.expand_icon = true
	close.pressed.connect(hide)
	top.add_child(close)

	var hint_pill := PanelContainer.new()
	hint_pill.theme_type_variation = &"Pill"
	hint_pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_pill.position.y -= 28
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_pill)
	_hint = Label.new()
	_hint.theme_type_variation = &"DimLabel"
	hint_pill.add_child(_hint)

	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override(&"separation", 14)
	add_child(_actions)
	var cancel := _icon_button(CLOSE_ICON, "Annulla")
	cancel.theme_type_variation = &"CloseButton"   # col fondo scuro: sul pavimento chiaro l'icona da sola si perde
	cancel.pressed.connect(_pick.bind(-1))
	_actions.add_child(cancel)
	_rotate = _icon_button(ROTATE_ICON, "Ruota")
	_rotate.theme_type_variation = &"CloseButton"
	_rotate.pressed.connect(_on_rotate)
	_actions.add_child(_rotate)
	_confirm = _icon_button(CHECK_ICON, "Costruisci qui")
	_confirm.theme_type_variation = &"AccentButton"
	_confirm.pressed.connect(_on_confirm)
	_actions.add_child(_confirm)
	_why = Label.new()
	_why.theme_type_variation = &"MissingLabel"
	_why.add_theme_constant_override(&"outline_size", 5)
	_why.add_theme_color_override(&"font_outline_color", Color(Ink.NIGHT, 0.9))
	_why.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_why)

	_remove = HBoxContainer.new()
	_remove.add_theme_constant_override(&"separation", 10)
	_remove.draw.connect(func() -> void:   # un vassoio scuro sotto: sul pavimento chiaro i contorni da soli si perdono
		_remove.draw_style_box(_remove.get_theme_stylebox(&"panel", &"Pill"), Rect2(Vector2.ZERO, _remove.size).grow(8)))
	add_child(_remove)
	var keep := _icon_button(CLOSE_ICON, "Annulla")
	keep.theme_type_variation = &"CloseButton"
	keep.custom_minimum_size = Vector2(48, 48)
	keep.pressed.connect(func() -> void: _set_target(null if _together.is_empty() else _target))
	_remove.add_child(keep)
	_move_button = RoomyButton.new()
	_move_button.theme_type_variation = &"SecondaryButton"
	_move_button.focus_mode = Control.FOCUS_NONE
	_move_button.custom_minimum_size = Vector2(0, 48)
	_move_button.text = "Sposta"
	_move_button.icon = MOVE_ICON
	_move_button.add_theme_constant_override(&"icon_max_width", 20)
	_move_button.pressed.connect(_on_move)
	_remove.add_child(_move_button)
	_remove_button = RoomyButton.new()
	_remove_button.theme_type_variation = &"SecondaryButton"
	_remove_button.focus_mode = Control.FOCUS_NONE
	_remove_button.custom_minimum_size = Vector2(0, 48)
	_remove_button.icon = WOOD.icon
	_remove_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_remove_button.add_theme_constant_override(&"icon_max_width", 24)
	_remove_button.pressed.connect(_on_remove)
	_remove.add_child(_remove_button)
	_upgrade_button = RoomyButton.new()
	_upgrade_button.theme_type_variation = &"AccentButton"
	_upgrade_button.focus_mode = Control.FOCUS_NONE
	_upgrade_button.custom_minimum_size = Vector2(0, 48)
	_upgrade_button.icon = WOOD.icon
	_upgrade_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_keep_colours(_upgrade_button)
	_upgrade_button.add_theme_constant_override(&"icon_max_width", 24)
	_upgrade_button.pressed.connect(_on_upgrade)
	_remove.add_child(_upgrade_button)
	_all_button = RoomyButton.new()
	_all_button.theme_type_variation = &"SecondaryButton"
	_all_button.focus_mode = Control.FOCUS_NONE
	_all_button.custom_minimum_size = Vector2(0, 48)
	_all_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_keep_colours(_all_button)
	_all_button.add_theme_constant_override(&"icon_max_width", 24)
	_all_button.pressed.connect(_on_upgrade_all)
	_remove.add_child(_all_button)


## Il materiale sul pulsante chiaro coi suoi colori: il tema lì scurisce le icone a linea.
func _keep_colours(button: Button) -> void:
	for state: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_hover_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.add_theme_color_override(&"icon_disabled_color", Color(Color.WHITE, 0.45))


## Un pulsante per pezzo del recinto: il recinto arriva con la mappa, dopo l'HUD, e si cerca alla prima apertura.
func _make_slots() -> void:
	for i in _plot.pieces.size():
		var piece := _plot.pieces[i]
		var tile := VBoxContainer.new()
		tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tile.add_theme_constant_override(&"separation", 2)
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(88, 88)
		slot.focus_mode = Control.FOCUS_NONE
		slot.mouse_filter = Control.MOUSE_FILTER_PASS   # il dito che trascina fa scorrere la colonna
		var furniture_item: ItemData = piece.cost.keys()[0] if _is_furniture(piece) else null
		slot.icon = furniture_item.icon if furniture_item and furniture_item.icon else piece.icon   # arredi: la stessa icona dello zaino
		slot.expand_icon = true
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.tooltip_text = piece.display_name
		slot.pressed.connect(_pick.bind(i))
		tile.add_child(slot)
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"ChipPanel"
		chip.position = Vector2(4, 4)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cost := HBoxContainer.new()
		cost.add_theme_constant_override(&"separation", 3)
		cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(cost)
		var amounts := {}
		for item: ItemData in piece.cost:   # icona e quantità per materiale; senza icona ancora, il nome; arredi: solo ×N
			if item.icon and not _is_furniture(piece):
				cost.add_child(_icon(item.icon, 20))
			var amount := Label.new()
			amount.theme_type_variation = &"NameLabel"
			cost.add_child(amount)
			amounts[item] = amount
		slot.add_child(chip)
		var lock := Label.new()   # «Focolare 4» sopra l'icona spenta: il nome resta sotto, si sa cosa si aspetta
		lock.theme_type_variation = &"LockBadge"
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 4)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(lock)
		_locks.append(lock)
		var label := Label.new()
		label.text = piece.display_name
		label.theme_type_variation = &"DimLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 88
		tile.add_child(label)
		_grid.add_child(tile)
		_tiles.append(tile)
		_slots.append(slot)
		_costs.append(amounts)
		_names.append(label)


func _icon(texture: Texture2D, side: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _icon_button(texture: Texture2D, tip: String) -> Button:
	var button := RoomyButton.new()
	button.theme_type_variation = &"IconButton"
	button.icon = texture
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(56, 56)
	return button


func _refresh() -> void:
	if not visible or not _plot:
		return
	_stored = Supplies.stored(_player)
	_show_stock()
	_title.text = TAB_TITLES[_tab]
	for t in _tabs.size():
		_tabs[t].theme_type_variation = &"SlotSelected" if t == _tab else &"IconButton"
	var shown := 0
	for i in _slots.size():
		var piece := _plot.pieces[i]
		var furniture := _is_furniture(piece)
		for item: ItemData in _costs[i]:
			var label: Label = _costs[i][item]
			var owned := _count(item)
			if furniture:
				label.text = "×%d" % owned
			else:
				label.text = str(piece.cost[item]) if item.icon else "%d %s" % [piece.cost[item], item.display_name]
			label.theme_type_variation = &"NameLabel" if owned >= piece.cost[item] else &"MissingLabel"
		var on := piece == _piece and _moving == null
		_tiles[i].visible = furniture == (_tab == 1) and (not furniture or _affordable(piece) or on)
		var open := Hearth.allows(piece)
		_slots[i].disabled = not open
		_slots[i].self_modulate.a = 1.0 if open else 0.45   # solo l'icona: la scritta resta piena
		_locks[i].text = "" if open else Hearth.needs(piece)
		_locks[i].visible = not open
		shown += int(_tiles[i].visible)
		_slots[i].theme_type_variation = &"SlotSelected" if on else &""
		_names[i].theme_type_variation = &"NameLabel" if on else &"DimLabel"
	_empty.visible = _tab == 1 and shown == 0
	_make.visible = _tab == 1
	if _piece:
		_show_spot()
	elif _target != null:
		var block := _plot.removal_block(_target)
		var next := _plot.next_level(_target)
		var gives := "torna nello zaino" if _is_furniture(_plot.node_at(_target).get_meta(&"piece")) else "torna tutto il legno"
		_hint.text = block if block != "" else "Smantella: " + gives
		var sure := not _together.is_empty()
		_move_button.disabled = _plot.move_block(_target) != ""
		_move_button.visible = not sure
		_remove_button.visible = not BasePlot.is_hearth(_target) and not sure
		if next:
			_hint.text += "  ·  Potenzia: %s (livello %d)" % [next.display_name, next.level]
			_upgrade_button.disabled = not _affordable(next)
		_upgrade_button.visible = next != null and not sure
		_remove_button.disabled = block != ""
		_show_all(_plot.alike(_target) if next else [])
	else:
		_hint.text = "Scegli un pezzo a sinistra, o toccane uno costruito per spostarlo, potenziarlo o smantellarlo"


## «Tutti»: quanti pezzi come questo si possono potenziare con quello che si ha; dopo il primo tocco, quanto costano insieme.
func _show_all(alike: Array) -> void:
	var payable := _payable(alike).size()
	_all_button.visible = alike.size() > 1
	_all_button.disabled = payable < 2
	_all_button.icon = null
	_all_button.theme_type_variation = &"SecondaryButton" if _together.is_empty() else &"AccentButton"
	_all_button.text = "Tutti  ×%d" % alike.size() if payable < 2 or payable == alike.size() else "Tutti  %d su %d" % [payable, alike.size()]
	if not _together.is_empty():
		var cost := _cost_of(_together)
		_all_button.text = "Potenzia %d pezzi  %s" % [_together.size(), _cost_text(cost)]
		_all_button.icon = _cost_icon(cost)
		_hint.text = "Tocca ancora Potenzia per confermare, ✗ per lasciar perdere"


func _cost_of(spots: Array) -> Dictionary[ItemData, int]:
	var out: Dictionary[ItemData, int] = {}
	for spot in spots:
		var cost := _plot.next_level(spot).cost
		for item in cost:
			out[item] = out.get(item, 0) + cost[item]
	return out


## I primi pezzi di `spots` che si possono pagare tutti insieme.
func _payable(spots: Array) -> Array:
	var left := {}
	for i in spots.size():
		var cost := _plot.next_level(spots[i]).cost
		for item in cost:
			left[item] = left.get(item, _count(item)) - cost[item]
			if left[item] < 0:
				return spots.slice(0, i)
	return spots


## Quanti se ne hanno: zaino e bauli.
func _count(item: ItemData) -> int:
	return _player.inventory.get_item_count(item) + int(_stored.get(item, 0))


## Il totale di ogni materiale del pezzo scelto, o del livello dopo di quello toccato; senza, il legno.
func _show_stock() -> void:
	for child in _stock.get_children():
		_stock.remove_child(child)
		child.queue_free()
	var next := _plot.next_level(_target) if _target != null and not _piece else null
	var piece := _piece if _piece and _moving == null and not _is_furniture(_piece) else next
	var items: Array = piece.cost.keys() if piece else [WOOD]
	var in_chests := false
	for item: ItemData in items:
		_stock.add_child(_icon(item.icon, 32))
		var amount := Label.new()
		amount.text = str(_count(item))
		amount.theme_type_variation = &"NameLabel" if not piece or _count(item) >= piece.cost[item] else &"MissingLabel"
		amount.add_theme_font_size_override(&"font_size", 24)
		_stock.add_child(amount)
		in_chests = in_chests or _stored.has(item)
	if in_chests:
		var note := Label.new()
		note.text = "  bauli compresi"   # i pezzi di materiali diversi sommati non direbbero niente
		note.theme_type_variation = &"DimLabel"
		_stock.add_child(note)


# --- Aperto / chiuso -----------------------------------------------------------------------------------------

func _on_visibility_changed() -> void:
	set_process(visible)
	var camera := get_viewport().get_camera_3d()
	if visible:
		if not is_instance_valid(_plot):
			_plot = get_tree().get_first_node_in_group(&"base_plot") as BasePlot
			if not _plot:
				hide.call_deferred()   # mappa senza recinto
				return
			for child in _grid.get_children():
				child.free()
			_slots.clear()
			_costs.clear()
			_names.clear()
			_locks.clear()
			_tiles.clear()
			_make_slots()
		var asked: RecipeData = Saga.recipe_now()   # la saga aspetta proprio l'arredo che si ha nello zaino: ci si trova già lì
		if asked and asked.result.is_furniture() and Supplies.count(asked.result, _player) > 0:
			_tab = 1
		var corner := _plot.corner()
		var side := _plot.cells * BasePlot.CELL
		camera.set_build_view(true, AABB(corner, Vector3(side, 0, side)))
		_show_grid(true)
		_refresh()
	else:
		_pick(-1)
		_set_target(null)
		_show_grid(false)
		if camera and camera.has_method(&"set_build_view"):
			camera.set_build_view(false)


func _show_grid(on: bool) -> void:
	if on and not is_instance_valid(_grid_mesh):
		var side := _plot.cells * BasePlot.CELL
		var plane := PlaneMesh.new()
		plane.size = Vector2(side, side)
		var mat := ShaderMaterial.new()
		mat.shader = GRID_SHADER
		mat.set_shader_parameter(&"cells", float(_plot.cells))
		plane.material = mat
		_grid_mesh = MeshInstance3D.new()
		_grid_mesh.mesh = plane
		_grid_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_plot.add_child(_grid_mesh)
		_grid_mesh.global_position = _plot.corner() + Vector3(side * 0.5, 0.01, side * 0.5)
	if is_instance_valid(_grid_mesh):
		_grid_mesh.visible = on


# --- Tocchi sul mondo ----------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if _working:
		accept_event()
		return
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_pressed = true
			_moved = false
			_press = button.global_position
			_grab_ghost = _on_ghost(_press, GRAB_RADIUS)
			if _grab_ghost:
				_grab = _plot.spot_transform(_spot).origin - _ground(_press)
		elif _pressed:
			_pressed = false
			if not _moved:
				_tap(button.global_position)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion and _pressed:
		if not _moved and motion.global_position.distance_to(_press) > TAP_SLOP:
			_moved = true
		if _moved:
			if _grab_ghost:
				_move_ghost(motion.global_position, _grab)
			else:
				get_viewport().get_camera_3d().pan(motion.relative)
		accept_event()


func _tap(screen: Vector2) -> void:
	if _piece:
		if _on_ghost(screen, TOUCH_RADIUS):
			_on_confirm()
		else:
			_move_ghost(screen)
		return
	var at := _ground(screen)
	_set_target(_plot.piece_at(at) if at.is_finite() else null)


## Punto del piano del recinto sotto il dito (INF se il raggio non lo tocca).
func _ground(screen: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var hit: Variant = Plane(Vector3.UP, _plot.corner().y).intersects_ray(
			camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	return hit if hit != null else Vector3.INF


func _screen_of(world: Vector3) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(world)


## Il dito è sulla figura del fantasma: la casella di un pavimento, il muro da un capo all'altro, un arredo dalla base alla cima.
func _on_ghost(screen: Vector2, slack: float) -> bool:
	if not _ghost:
		return false
	var at := _plot.spot_transform(_spot)
	var half := at.basis.x * BasePlot.CELL * 0.5
	var from := at.origin
	var to := at.origin + Vector3.UP * _ghost_top
	match _piece.kind:
		BuildPieceData.Kind.FLOOR:
			from = at.origin - half * 0.7
			to = at.origin + half * 0.7
		BuildPieceData.Kind.WALL:
			from = at.origin - half + Vector3.UP * _ghost_top * 0.5
			to = at.origin + half + Vector3.UP * _ghost_top * 0.5
	return screen.distance_to(Geometry2D.get_closest_point_to_segment(screen, _screen_of(from), _screen_of(to))) < slack


# --- Pezzo scelto e fantasma ---------------------------------------------------------------------------------

## Sceglie il pezzo `index` della colonna (lo stesso di nuovo, o -1, = nessuno).
func _pick(index: int) -> void:
	if _working and index >= 0:
		return
	var piece: BuildPieceData = _plot.pieces[index] if _plot and index >= 0 else null
	if piece == _piece and _moving == null:
		piece = null
	if piece:
		_set_target(null)
	_drop()
	_piece = piece
	_last = null
	_before = null
	if piece:
		var model := piece.scene.instantiate() as Node3D
		_turn = 0
		_go_to(_next_spot())
		_hold(model)
		model.free()
	_refresh()


## «Posa» dal Crafting o dallo Zaino: si apre con questo arredo già in mano.
func take(item: ItemData) -> void:
	_tab = 1
	var index := _plot.pieces.find_custom(func(piece: BuildPieceData) -> bool: return _is_furniture(piece) and piece.cost.has(item))
	_pick(index)
	await get_tree().process_frame   # la colonna si misura al frame dopo
	if visible:
		_scroll.ensure_control_visible(_tiles[index])


## Il pezzo in mano: il fantasma di `model`, già al suo posto.
func _hold(model: Node3D) -> void:
	_ghost = _shape_of(model)
	_ghost_top = _height(model)
	_plot.add_child(_ghost)
	_ghost.global_transform = _plot.spot_transform(_spot, _turn)
	_turned = false
	_rotate.visible = _is_furniture(_piece)


## Via il fantasma; quello che si stava spostando ricompare dov'era.
func _drop() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	if _moving != null and is_instance_valid(_plot):
		_plot.node_at(_moving).show()
		_plot.lifted = null
	_moving = null
	_spot = null
	_cover(null)
	_why.hide()   # il motivo è del fantasma: senza, resterebbe scritto accanto al pezzo appena posato


## Solo la figura di un pezzo, senza script, luci, suoni né collisioni: un manichino fantasma non si aggancia, un focolare
## fantasma non scalda.
func _shape_of(model: Node3D) -> Node3D:
	var shape := Node3D.new()
	var meshes := _meshes_of(model)
	for mesh in meshes:
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.transform = meshes[mesh]
		copy.material_override = _ghost_mat
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shape.add_child(copy)
	return shape


## Le mesh di un pezzo che si vedono, ognuna col suo posto dentro il pezzo (che può non essere ancora nella scena). Non i piani
## stesi a terra, come la terra battuta attorno al focolare: sono più larghi del pezzo.
static func _meshes_of(model: Node3D) -> Dictionary[MeshInstance3D, Transform3D]:
	var out: Dictionary[MeshInstance3D, Transform3D] = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var seen := mesh.mesh != null and mesh.get_aabb().size.y > 0.001
		var node: Node = mesh
		while node != model:
			if node is Node3D:
				at = node.transform * at
				seen = seen and node.visible
			node = node.get_parent()
		if seen:
			out[mesh] = at
	return out


## Altezza sopra cui stanno i pulsanti di un pezzo.
static func _height(model: Node3D) -> float:
	var meshes := _meshes_of(model)
	var top := 0.3
	for mesh in meshes:
		top = maxf(top, (meshes[mesh] * mesh.get_aabb()).end.y)
	return top


## Il muro che il fantasma sostituirebbe sparisce finché lui ci sta sopra.
func _cover(node: Node3D) -> void:
	if is_instance_valid(_covered):
		_covered.show()
	_covered = node
	if node:
		node.hide()


func _move_ghost(screen: Vector2, offset := Vector3.ZERO) -> void:
	var at := _ground(screen)
	if at.is_finite():
		_go_to(PlotSnap.under(_plot, _piece, at + offset))
		_show_spot()


## Il fantasma sul nuovo posto. Un arredo dà le spalle al muro che trova.
func _go_to(spot: Variant) -> void:
	if spot != null and not is_same(spot, _spot):
		_spot = spot
		if _is_furniture(_piece) and not _turned:
			_turn = PlotSnap.turn_at(_plot, Vector2i(spot.x, spot.y), _turn if _moving != null else 0)


## Dove va da solo: la prima volta vicino a dove si guarda, poi di seguito a quello appena posato (un arredo, lì accanto).
## null = non resta niente da fare.
func _next_spot() -> Variant:
	var near := _ground(get_viewport_rect().size * 0.5)
	if _last != null and _is_furniture(_piece):
		near = _plot.spot_transform(_last).origin
	elif not near.is_finite():
		near = _plot.global_position
	var spot: Variant = PlotSnap.best(_plot, _piece, near, _last, _before)
	return spot if spot != null or _last != null else _plot.spot_at(_piece, near)


func _show_spot() -> void:
	_ghost.create_tween().tween_property(_ghost, ^"global_transform", _plot.spot_transform(_spot, _turn), GLIDE)
	var swap := _plot.swap_at(_piece, _spot)
	_cover(_plot.node_at(_spot) if swap else null)
	_hint.text = "Trascinalo o tocca dove metterlo, poi conferma" if _moving != null \
			else "Prende il posto di quello che c'è, senza costi" if swap \
			else "Tocca dove metterlo o trascinalo: un tocco sul pezzo lo costruisce"
	_reason = _plot.check(_piece, _spot)
	if _reason == "" and _moving == null and not swap and not _affordable(_piece):
		_reason = "Crealo dal Crafting" if _is_furniture(_piece) else "Mancano materiali"
		if not Supplies.at_home(_player) and not _plot.chests.is_empty():
			_reason = "Non l'hai addosso: entra nel recinto per usare i bauli"
	_ghost_mat.albedo_color = OK_COLOR if _reason == "" else BAD_COLOR
	_confirm.disabled = _reason != ""
	_why.text = _reason
	_why.visible = _reason != ""


func _on_tab(index: int) -> void:
	if index == _tab:
		return
	_tab = index
	_pick(-1)


static func _is_furniture(piece: BuildPieceData) -> bool:
	return piece.kind in [BuildPieceData.Kind.CHEST, BuildPieceData.Kind.STATION, BuildPieceData.Kind.DECOR]


func _affordable(piece: BuildPieceData) -> bool:
	for item in piece.cost:
		if _count(item) < piece.cost[item]:
			return false
	return true


func _on_rotate() -> void:
	_turn = (_turn + 1) % 4
	_turned = true
	_show_spot()


func _on_confirm() -> void:
	if _reason != "":
		_play(REJECT_SOUND)
		return
	_play(PLACE_SOUNDS[_piece.made_of], VOLUME)
	Haptics.buzz(20)
	if _moving != null:
		var there: Variant = _spot
		_plot.move(_moving, there, _turn)
		PieceFx.land(_plot.node_at(there), _plot.footprint(there))
		_moving = there                    # è lui il suo posto, adesso: `_drop` lo fa ricomparire lì
		_pick(-1)
		_set_target(there)
		return
	var swap := _plot.swap_at(_piece, _spot)
	if swap:
		_plot.replace(_spot, swap)
	else:
		for item in _piece.cost:
			Supplies.take(item, _piece.cost[item], _player)
		_stored = Supplies.stored(_player)
		_plot.place(_piece, _spot, _turn)
		GameEvents.built.emit(_piece)
	PieceFx.land(_plot.node_at(_spot), _plot.footprint(_spot))
	if _is_furniture(_piece) and not _affordable(_piece):   # piazzato l'ultimo: la sua casella sparisce
		_pick(-1)
		return
	_before = _last
	_last = _spot
	var next: Variant = _next_spot()
	if next == null:
		_pick(-1)
		_hint.text = "La casa è chiusa tutt'attorno: per un muro in mezzo scegli il pezzo e tocca dove"
		return
	_go_to(next)
	_refresh()


## Sposta: il pezzo toccato torna in mano, senza costi; nel recinto resta suo il posto finché non si conferma.
func _on_move() -> void:
	var from: Variant = _target
	if _plot.move_block(from) != "":
		_play(REJECT_SOUND)
		return
	_set_target(null)
	var node := _plot.node_at(from)
	_piece = node.get_meta(&"piece")
	_moving = from
	_spot = from
	_plot.lifted = from
	_turn = int(node.get_meta(&"turn"))
	_hold(node)
	node.hide()
	_refresh()


# --- Smantella -----------------------------------------------------------------------------------------------

func _set_target(spot: Variant) -> void:
	for s in _together:
		_tint(s, null)
	_together = []
	if _target != null:
		_highlight(_target, null)
	_target = spot
	if spot != null:
		_highlight(spot, _pick_mat)
		_target_top = _height(_plot.node_at(spot))
		var refund := _plot.refund(spot)
		_remove_button.text = "Smantella  +" + _cost_text(refund)
		_remove_button.icon = _cost_icon(refund)
		var next := _plot.next_level(spot)
		if next:
			_upgrade_button.text = "Potenzia  " + _cost_text(next.cost)
			_upgrade_button.icon = _cost_icon(next.cost)
	_refresh()


## Un solo materiale con l'icona: la quantità (l'icona va sul pulsante); altrimenti quantità e nomi («10 Legno + 6 Pietra»).
func _cost_text(cost: Dictionary) -> String:
	if _cost_icon(cost):
		return str(cost.values()[0])
	var parts: PackedStringArray = []
	for item: ItemData in cost:
		parts.append("%d %s" % [cost[item], item.display_name])
	return " + ".join(parts)


func _cost_icon(cost: Dictionary) -> Texture2D:
	return cost.keys()[0].icon if cost.size() == 1 else null


func _highlight(spot: Variant, mat: Material) -> void:
	for s in _plot.removal(spot):
		_tint(s, mat)


func _tint(spot: Variant, mat: Material) -> void:
	for mesh in _meshes_of(_plot.node_at(spot)):
		mesh.material_overlay = mat


func _on_remove() -> void:
	if _plot.removal_block(_target) != "":
		_play(REJECT_SOUND)
		return
	var refund := _plot.refund(_target)
	if not Supplies.has_room(refund, _player, _plot.node_at(_target)):
		_play(REJECT_SOUND)
		_hint.text = "Zaino e bauli pieni: libera spazio per riprenderlo" if _plot.chests.size() > 0 else "Zaino pieno: libera spazio per riprenderlo"
		return
	_highlight(_target, null)
	for spot in _plot.removal(_target):
		var old := _plot.node_at(spot)
		PieceFx.crumble(_plot, _plot.footprint(spot), old.global_position.y, Ground.model_box(old).size.y, old.get_meta(&"piece").made_of in [BuildPieceData.Made.STONE, BuildPieceData.Made.IRON])
	_plot.remove(_target)
	_target = null
	for item in refund:
		Supplies.give(item, refund[item], _player)
	_play(REMOVE_SOUND, VOLUME)
	_refresh()


func _on_upgrade() -> void:
	var next := _plot.next_level(_target)
	if not next or not _affordable(next):
		_play(REJECT_SOUND)
		return
	var spot: Variant = _target
	_set_target(null)
	_improve(spot)
	_set_target(spot)
	_play(UPGRADE_SOUND, VOLUME)
	Haptics.buzz(40)


## «Tutti»: prima si vede quali, poi un pezzo dopo l'altro a partire da quello toccato. Ognuno si paga quando tocca a lui: chiudendo
## a metà, quelli che restano sono com'erano.
func _on_upgrade_all() -> void:
	if _together.is_empty():
		var spots := _payable(_plot.alike(_target))
		_highlight(_target, null)
		for spot in spots:
			_tint(spot, _pick_mat)
		_together = spots
		_refresh()
		return
	var todo := _together
	_set_target(null)
	_working = true
	for i in todo.size():
		_improve(todo[i])
		if i % 3 == 0:                     # tutti si accavallerebbero in un rombo
			_play(PLACE_SOUNDS[BuildPieceData.Made.WOOD], VOLUME)
		await get_tree().create_timer(WAVE).timeout
		if not visible:
			break
	_working = false
	_play(UPGRADE_SOUND, VOLUME)
	Haptics.buzz(40)


func _improve(spot: Variant) -> void:
	var next := _plot.next_level(spot)
	for item in next.cost:
		Supplies.take(item, next.cost[item], _player)
	_plot.upgrade(spot)
	PieceFx.land(_plot.node_at(spot), _plot.footprint(spot))
	GameEvents.upgraded.emit(next)


func _play(stream: AudioStream, volume_db := 0.0) -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = volume_db
	sound.bus = &"SFX"
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	sound.play()


# --- Pulsanti sopra il pezzo ---------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	_actions.visible = _ghost != null
	_remove.visible = _target != null and _piece == null
	if _ghost:
		var top := _screen_of(_ghost.global_position + Vector3.UP * _ghost_top)
		var base := _screen_of(_ghost.global_position)
		_place(_actions, top - Vector2(_actions.size.x * 0.5, _actions.size.y + 10))
		_place(_why, base + Vector2(-_why.size.x * 0.5, 14))
	if _remove.visible:
		_remove.reset_size()              # i pulsanti cambiano: resta centrato sul pezzo
		var top := _screen_of(_plot.node_at(_target).global_position + Vector3.UP * _target_top)
		_place(_remove, top - Vector2(_remove.size.x * 0.5, _remove.size.y + 10))


## Dentro lo schermo e fuori dalla colonna dei pezzi.
func _place(control: Control, at: Vector2) -> void:
	var screen := get_viewport_rect().size
	control.position = Vector2(clampf(at.x, 220, screen.x - control.size.x - 8), clampf(at.y, 8, screen.y - control.size.y - 8))
