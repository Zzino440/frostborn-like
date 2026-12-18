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

const TICK_ON := preload("res://assets/ui/icons/ui_tick_on_base_icon_v01.svg")
const TICK_OFF := preload("res://assets/ui/icons/ui_tick_off_base_icon_v01.svg")
const TICK_SIZE := 22.0

const BUMP_SCALE := 1.1                ## rimbalzo quando un oggetto arriva nello slot
const BUMP_TIME := 0.12

var _quantity: Label
var _rarity: ColorRect
var _tick: TextureRect                 ## pallino della selezione multipla dello Zaino (docs/ui.md → «Distruggere oggetti»)
var _drop_hint: Panel                  ## acceso mentre si trascina un oggetto che questo slot accetta (variante SlotDropTarget)
var _dragging := false                 ## il trascinamento in corso è partito da qui
var _bump: Tween


func _init() -> void:
	focus_mode = Control.FOCUS_NONE        # le frecce restano al movimento
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clip_text = true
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
	_quantity = Label.new()
	_quantity.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
	_quantity.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quantity.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_quantity.theme_type_variation = &"NameLabel"
	_quantity.add_theme_font_size_override(&"font_size", 16)
	_quantity.add_theme_constant_override(&"outline_size", 5)
	_quantity.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	_quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quantity)


## Inizio e fine di ogni trascinamento arrivano a tutti i nodi: si accendono solo gli slot d'equipaggiamento
## che accettano l'oggetto (le caselle dello zaino accettano tutto, non serve indicarle).
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_drop_hint.visible = accepts.is_valid() and is_visible_in_tree() and _can_drop_data(Vector2.ZERO, get_viewport().gui_get_drag_data())
	elif what == NOTIFICATION_DRAG_END:
		_drop_hint.visible = false
		if _dragging and not get_viewport().gui_is_drag_successful():
			drag_failed.emit()
		_dragging = false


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


func show_item(new_item: ItemData, quantity: int, selected: bool) -> void:
	item = new_item
	disabled = item == null
	icon = item.icon if item else null
	text = item.display_name if item and not item.icon else ""
	_quantity.text = str(quantity) if quantity > 1 else ""
	if selected and item:
		theme_type_variation = &"HudSlotSelected" if on_hud else &"SlotSelected"
	else:
		theme_type_variation = &"HudSlot" if on_hud else &""
	_show_rarity(item.rarity if item else ItemData.Rarity.COMMON, selected)


## Selezione multipla: -1 = niente pallino, 0 = pallino vuoto, 1 = spuntato.
func show_tick(state: int) -> void:
	_tick.visible = state >= 0
	_tick.texture = TICK_ON if state == 1 else TICK_OFF


func _show_rarity(rarity: ItemData.Rarity, selected: bool) -> void:
	_rarity.visible = rarity != ItemData.Rarity.COMMON
	for style in STYLES:
		remove_theme_stylebox_override(style)
	if not _rarity.visible:
		return
	var key: StringName = RARITY_KEYS[rarity]
	_rarity.color = get_theme_color(key, &"Rarity")
	var cache_key := "%s:%d" % [theme_type_variation, rarity]
	if not _rarity_styles.has(cache_key):
		var box := get_theme_stylebox(&"frame_selected" if selected else &"frame", &"Rarity").duplicate() as StyleBoxTexture
		if not selected:
			box.modulate_color = get_theme_color(StringName(key + "_line"), &"Rarity")
		_rarity_styles[cache_key] = box
	for style in STYLES:
		add_theme_stylebox_override(style, _rarity_styles[cache_key])
