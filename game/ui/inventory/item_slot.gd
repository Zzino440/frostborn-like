class_name ItemSlot
extends Button
## Uno slot di oggetto (zaino, slot rapidi, equipaggiamento): icona, quantità in basso a destra,
## nome al posto dell'icona finché l'oggetto non ne ha una. Vuoto = stile "disabled" del tema.
## Rarità oltre la comune: fondo colorato dietro l'icona (rarity_slot.gdshader) e bordo del colore della rarità;
## selezionato = bordo bianco del tema anche sugli oggetti rari.

const RARITY_KEYS := { ItemData.Rarity.UNCOMMON: &"uncommon", ItemData.Rarity.RARE: &"rare", ItemData.Rarity.EPIC: &"epic" }
const STYLES := [&"normal", &"hover", &"pressed"]

static var _rarity_material: ShaderMaterial
static var _rarity_styles := {}         ## (variante del tema, rarità) → StyleBoxFlat senza fondo, così si vede quello della rarità

var item: ItemData
var on_hud := false                    ## sopra il mondo: fondo a vetro scuro (HudSlot) invece dello slot da pannello
var drag_index := -1                   ## >= 0: si trascina (dito o mouse) su un altro slot con drag_index
var accepts: Callable                  ## slot d'equipaggiamento: accetta la casella dello zaino trascinata se accepts.call(indice)
var drag_out := false                  ## slot d'equipaggiamento: si trascina su una casella dello zaino per toglierlo

signal item_dropped(from: int)         ## un altro slot è stato lasciato qui sopra
signal equip_dropped(from: ItemSlot)   ## uno slot d'equipaggiamento (drag_out) è stato lasciato qui sopra
signal drag_failed                     ## trascinato da qui e lasciato dove non si può: l'oggetto resta dov'era
signal long_pressed                    ## pressione lunga (scheda aperta, o `long_press`): il rilascio che segue non è un tocco

const LONG_PRESS_MS := 500             ## pressione lunga su uno slot con un oggetto = scheda dell'oggetto (ItemTooltip)
const VIBRATE_MS := 20
var tooltip := true                    ## spento dove la pressione lunga fa altro (slot rapidi dell'HUD)
var long_press := false                ## senza scheda la pressione lunga avvisa lo stesso (long_pressed)
static var _sheet: ItemTooltip         ## una scheda sola per tutto il gioco, in un suo CanvasLayer sopra i pannelli
static var _sheet_owner: ItemSlot      ## la casella che ha aperto la scheda
var _press_token := 0                  ## cambia a ogni rilascio o trascinamento: annulla la pressione lunga in corso
var _down := false                     ## il dito è sulla casella

const TICK_ON := preload("res://assets/ui/icons/ui_tick_on_base_icon_v01.svg")
const TICK_OFF := preload("res://assets/ui/icons/ui_tick_off_base_icon_v01.svg")
const TICK_SIZE := 22.0
const BETTER := preload("res://assets/ui/icons/ui_better_base_icon_v01.svg")
const BETTER_SIZE := 24.0

const ICON_SPILL := Vector4(2, 4, 2, 0)   ## icona un po' più grande dello slot: sporge di 2 px ai lati e 4 in alto (sinistra, alto, destra, basso)
const ICON_STATES := [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_hover_pressed_color", &"icon_focus_color", &"icon_disabled_color"]

const GHOST := Color(0, 0, 0, 0.3)     ## la sagoma di cosa ci va, in uno slot d'equipaggiamento vuoto
const GHOST_INSET := 0.12
const RIM := preload("res://game/ui/hud/icon_rim.tres")   ## sull'HUD: un filo chiaro attorno all'icona, se no una lama scura si perde nel vetro
const WIDE := 1400.0                   ## larghezza dello schermo (punti) da cui uno zaino grande sta su 7 colonne

const BUMP_SCALE := 1.1                ## rimbalzo quando un oggetto arriva nello slot
const BUMP_TIME := 0.12

## Usura di attrezzi, armi e vestiti: filo in basso, lungo quanto resta (canvas «InventarioD»); sotto WORN diventa rosso.
const WEAR_SIDE := 10.0
const WEAR_BOTTOM := 7.0
const WEAR_HEIGHT := 4.0
const WORN := 0.25
const WEAR_COLOR := Color("9cc27a")
const WORN_COLOR := Color("e0705a")

var ghost: Texture2D                   ## slot d'equipaggiamento vuoto: l'icona di cosa ci va, disegnata come sagoma scura
var condition := 1.0                   ## quota di vita rimasta (1 = nuovo, o oggetto che non si consuma: niente filo)
var _quantity: Label
var _rarity: ColorRect
var _tick: TextureRect                 ## pallino della selezione multipla dello Zaino (docs/ui.md → «Distruggere oggetti»)
var _better: TextureRect               ## freccia in su: dà più Forza di quello che si porta adesso (show_better)
var _is_better := false
var _drop_hint: Panel                  ## acceso mentre si trascina un oggetto che questo slot accetta (variante SlotDropTarget)
var _dragging := false                 ## il trascinamento in corso è partito da qui
var _bump: Tween


func _init() -> void:
	focus_mode = Control.FOCUS_NONE        # le frecce restano al movimento
	expand_icon = true
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clip_text = true
	for state in ICON_STATES:                 # l'icona la disegna _draw, più grande dello slot
		add_theme_color_override(state, Color(1, 1, 1, 0))
	if not _rarity_material:
		_rarity_material = ShaderMaterial.new()
		_rarity_material.shader = preload("res://game/ui/inventory/rarity_slot.gdshader")
	_rarity = ColorRect.new()
	_rarity.material = _rarity_material
	_rarity.show_behind_parent = true       # sotto al bordo e all'icona del pulsante
	_rarity.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rarity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rarity.visible = false
	add_child(_rarity)
	_drop_hint = Panel.new()
	_drop_hint.theme_type_variation = &"SlotDropTarget"
	_drop_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drop_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop_hint.visible = false
	add_child(_drop_hint)
	_tick = TextureRect.new()
	_tick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tick.position = Vector2(6, 6)
	_tick.size = Vector2(TICK_SIZE, TICK_SIZE)
	_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick.visible = false
	add_child(_tick)
	_better = TextureRect.new()
	_better.texture = BETTER
	_better.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_better.position = Vector2(5, 5)
	_better.size = Vector2(BETTER_SIZE, BETTER_SIZE)
	_better.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_better.visible = false
	add_child(_better)
	_quantity = Label.new()
	_quantity.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
	_quantity.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quantity.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_quantity.theme_type_variation = &"NameLabel"
	_quantity.add_theme_font_size_override(&"font_size", 19)
	_quantity.add_theme_constant_override(&"outline_size", 5)
	_quantity.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	_quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quantity)


## Colonne della griglia dello zaino: 5 fino a `few` caselle; oltre 6, o 7 dove lo schermo è largo (meno righe, caselle più grandi).
static func bag_columns(count: int, width: float, few := 25) -> int:
	return 5 if count <= few else 7 if width >= WIDE else 6


func _ready() -> void:
	if on_hud:
		material = RIM


func icon_rect() -> Rect2:
	return Rect2(-ICON_SPILL.x, -ICON_SPILL.y, size.x + ICON_SPILL.x + ICON_SPILL.z, size.y + ICON_SPILL.y + ICON_SPILL.w)


func _draw() -> void:
	if ghost and not item:
		draw_texture_rect(ghost, Rect2(Vector2.ZERO, size).grow(-size.x * GHOST_INSET), false, GHOST)
	if icon:
		draw_texture_rect(icon, icon_rect(), false)
	if item and condition < 0.995:
		var track := Rect2(WEAR_SIDE, size.y - WEAR_BOTTOM - WEAR_HEIGHT, size.x - WEAR_SIDE * 2.0, WEAR_HEIGHT)
		draw_rect(track, Color(0, 0, 0, 0.55))
		draw_rect(Rect2(track.position, Vector2(maxf(track.size.x * condition, 2.0), WEAR_HEIGHT)), WORN_COLOR if condition < WORN else WEAR_COLOR)


## Inizio e fine di ogni trascinamento arrivano a tutti i nodi: si accendono solo gli slot d'equipaggiamento
## che accettano l'oggetto (le caselle dello zaino accettano tutto, non serve indicarle).
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_press_token += 1
		if _sheet:
			_sheet.hide()
		_drop_hint.visible = accepts.is_valid() and is_visible_in_tree() and _can_drop_data(Vector2.ZERO, get_viewport().gui_get_drag_data())
	elif what == NOTIFICATION_DRAG_END:
		_drop_hint.visible = false
		if _dragging and not get_viewport().gui_is_drag_successful():
			drag_failed.emit()
		_dragging = false
	elif what == NOTIFICATION_EXIT_TREE and _sheet_owner == self:   # casella rifatta col dito ancora giù (es. Crafting a barra finita)
		_sheet.hide()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and _down and not is_visible_in_tree():
		disabled = true    # pannello chiuso col dito ancora giù (Indietro, morte): nascosta non emette più button_up,
		disabled = false   # spenta un attimo sì, e chi la ascolta chiude la scheda


## Piccolo rimbalzo quando un oggetto arriva qui, insieme al suono (docs/ui.md → "Suoni dello Zaino").
## Solo la scala: la griglia non si sposta.
func bump() -> void:
	if _bump:
		_bump.kill()
	pivot_offset = size / 2
	scale = Vector2.ONE * BUMP_SCALE
	_bump = create_tween()
	_bump.tween_property(self, ^"scale", Vector2.ONE, BUMP_TIME).from(Vector2.ONE * BUMP_SCALE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Drag & drop integrato di Godot: col tocco funziona perché il tocco emula il mouse (default del progetto).
func _get_drag_data(_at: Vector2) -> Variant:
	if (drag_index < 0 and not drag_out) or item == null:
		return null
	var preview := TextureRect.new()
	preview.texture = icon
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = size
	preview.position = -size / 2
	preview.modulate.a = 0.8
	var anchor := Control.new()             # il preview segue il dito con l'icona centrata
	anchor.add_child(preview)
	set_drag_preview(anchor)
	_dragging = true
	return drag_index if drag_index >= 0 else self


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if data is ItemSlot:
		return drag_index >= 0
	if not data is int:
		return false
	return accepts.call(data) if accepts.is_valid() else drag_index >= 0


func _drop_data(_at: Vector2, data: Variant) -> void:
	if data is ItemSlot:
		equip_dropped.emit(data)
	else:
		item_dropped.emit(data)


## `left` = quota di vita rimasta (Inventory.Slot.condition, Player.held_condition, Equipment.condition).
func show_item(new_item: ItemData, quantity: int, selected: bool, left := 1.0) -> void:
	item = new_item
	condition = left
	queue_redraw()
	disabled = item == null
	icon = item.icon if item else null
	text = item.display_name if item and not item.icon else ""
	_quantity.text = str(quantity) if quantity > 1 else ""
	_quantity.add_theme_font_size_override(&"font_size", 22)   # nei pannelli F i testi sono più grandi
	if selected and item:
		theme_type_variation = &"HudSlotSelected" if on_hud else &"SlotSelected"
	else:
		theme_type_variation = &"HudSlot" if on_hud else &"Slot"
	_show_rarity(item.rarity if item else ItemData.Rarity.COMMON, selected)


## Selezione multipla: -1 = niente pallino, 0 = pallino vuoto, 1 = spuntato.
func show_tick(state: int) -> void:
	_tick.visible = state >= 0
	_tick.texture = TICK_ON if state == 1 else TICK_OFF
	_better.visible = _is_better and not _tick.visible


## Freccia in alto a sinistra: il pezzo dà più Forza di quello che si porta (ItemTooltip.is_better). Sotto una spunta non si vede.
func show_better(on: bool) -> void:
	_is_better = on
	_better.visible = on and not _tick.visible


func _show_rarity(rarity: ItemData.Rarity, selected: bool) -> void:
	_rarity.visible = rarity != ItemData.Rarity.COMMON and not on_hud   # sull'HUD niente fondo: solo il filo colorato
	for style in STYLES:
		remove_theme_stylebox_override(style)
	if rarity == ItemData.Rarity.COMMON:
		return
	var key: StringName = RARITY_KEYS[rarity]
	if on_hud:
		var hud_key := "hud:%s:%d" % [theme_type_variation, rarity]
		if not _rarity_styles.has(hud_key):
			var flat := get_theme_stylebox(&"normal").duplicate() as StyleBoxFlat
			if not selected:
				flat.border_color = get_theme_color(StringName(key + "_line"), &"Rarity")
			_rarity_styles[hud_key] = flat
		for style in STYLES:
			add_theme_stylebox_override(style, _rarity_styles[hud_key])
		return
	_rarity.color = get_theme_color(key, &"Rarity")
	var cache_key := "%s:%d" % [theme_type_variation, rarity]
	if not _rarity_styles.has(cache_key):
		var box := get_theme_stylebox(&"frame_selected" if selected else &"frame", &"Rarity").duplicate() as StyleBoxTexture
		if not selected:
			box.modulate_color = get_theme_color(StringName(key + "_line"), &"Rarity")
		_rarity_styles[cache_key] = box
	for style in STYLES:
		add_theme_stylebox_override(style, _rarity_styles[cache_key])


## Scheda dell'oggetto: tenendo premuto mezzo secondo uno slot con un oggetto, ovunque (Zaino, Crafting, Bottino,
## Baule, Stazioni); resta finché il dito è giù, si chiude al rilascio o se parte un trascinamento.
func _on_down() -> void:
	_down = true
	_press_token += 1
	if not (tooltip or long_press) or item == null:
		return
	var token := _press_token
	await get_tree().create_timer(LONG_PRESS_MS / 1000.0).timeout
	if token != _press_token or item == null or not is_visible_in_tree() or get_viewport().gui_is_dragging():
		return
	if tooltip:
		sheet().show_for(item, self)
		_sheet_owner = self
	Haptics.buzz(VIBRATE_MS)
	long_pressed.emit()


func _on_up() -> void:
	_down = false
	_press_token += 1
	if _sheet:
		_sheet.hide()


## La scheda condivisa, creata la prima volta (anche per le prove headless, e per chi non è una casella: la mappa del mondo).
static func sheet() -> ItemTooltip:
	if not is_instance_valid(_sheet):
		var layer := CanvasLayer.new()
		layer.layer = 100
		(Engine.get_main_loop() as SceneTree).root.add_child(layer)
		_sheet = ItemTooltip.new()
		_sheet.theme = preload("res://game/ui/theme/ui_theme.tres")
		layer.add_child(_sheet)
	return _sheet
