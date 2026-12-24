class_name PlaceBadge
extends Control
## Segnalino di un luogo sulla mappa del mondo (canvas «Mappa del mondo – segnalini, targhe e Torna»): medaglione con
## l'icona del tipo di luogo e l'anello nel colore della difficoltà, targa col nome sotto, «Chiuso» per i luoghi che un
## re tiene ancora (Progress.is_open) e «In arrivo» per quelli non ancora costruiti. Sta nella UI: world_map.gd lo mette ogni frame sopra il luogo, sempre della stessa misura.
## Dove è rimasto un sacco del PG (DeathSacks) c'è il suo tondino azzurro appeso al medaglione.
## Dove si trova quello che manca (Saga.places_to_mark) c'è un segno azzurro pieno dall'altra parte (`mark_wanted`).
## Dove si fanno le richieste dei corvi c'è il corvo con quante sono, a destra sopra la targa (`mark_ravens`).
## Stati: normale, spento (In arrivo), selezionato (alone crema), «sei qui» (medaglione più grande con l'elmo).

const ICONS := [preload("res://assets/ui/map/map_house.svg"), preload("res://assets/ui/map/map_tree.svg"),
		preload("res://assets/ui/map/map_rock.svg"), preload("res://assets/third_party/game_icons/dungeon_gate.svg")]   ## per PlaceData.Kind
const HELMET := preload("res://assets/ui/icons/ui_helmet_base_icon_v01.svg")
const SACK := preload("res://data/map_icons/map_icon_sack.tres")
const BRONZE := Color("c9ab74")
const CREAM := Color("e9dfc6")
const ICE := Color("8fd6f2")
const SIZE := 52.0
const SIZE_HERE := 64.0
const EDGE := 48.0              ## pixel: un luogo appena fuori dallo schermo tiene il segnalino sul bordo, più lontano no (lì si ammucchierebbero)

var place: PlaceData

var _medal := Panel.new()
var _icon := TextureRect.new()
var _plaque := Label.new()
var _soon := Label.new()
var _box := VBoxContainer.new()
var _style := StyleBoxFlat.new()


func _init(data: PlaceData) -> void:
	place = data
	mouse_filter = MOUSE_FILTER_IGNORE   # i tocchi passano al plastico (world_map.gd sceglie il luogo)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.add_theme_constant_override(&"separation", -10)   # la targa copre il fondo del medaglione
	add_child(_box)

	_style.bg_color = Color(0.063, 0.082, 0.102, 0.92)
	_style.set_border_width_all(4)
	_style.border_color = BRONZE if data.difficulty == PlaceData.Difficulty.NONE else data.color()
	_style.set_corner_radius_all(40)
	_style.shadow_color = Color(0, 0, 0, 0.45)
	_style.shadow_size = 4
	_style.shadow_offset = Vector2(0, 2)
	_medal.add_theme_stylebox_override(&"panel", _style)
	_medal.mouse_filter = MOUSE_FILTER_IGNORE
	_medal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(_medal)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	_medal.add_child(_icon)
	if DeathSacks.has(data):
		_medal.add_child(_sack_mark())

	_plaque.theme_type_variation = &"PlaqueLabel"
	_plaque.text = data.title
	_plaque.uppercase = true
	_plaque.add_theme_font_size_override(&"font_size", 19)
	_plaque.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_plaque.mouse_filter = MOUSE_FILTER_IGNORE
	_box.add_child(_plaque)

	var open := Progress.is_open(data)
	var barrow := open and data.kind == PlaceData.Kind.BARROW
	_soon.text = BarrowCard.state(data) if barrow else "Chiuso" if data.is_open() else "In arrivo"
	_soon.uppercase = true
	_soon.theme_type_variation = &"DimLabel"
	_soon.add_theme_font_size_override(&"font_size", 19)
	_soon.add_theme_color_override(&"font_color", Color("f1ede4"))
	_soon.add_theme_color_override(&"font_outline_color", Color(0.03, 0.035, 0.045, 0.9))
	_soon.add_theme_constant_override(&"outline_size", 6)
	_soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_soon.mouse_filter = MOUSE_FILTER_IGNORE
	_soon.visible = not open or barrow
	if barrow and BarrowCard.ready_to_open(data):
		_soon.add_theme_color_override(&"font_color", Color("8fe0a0"))
	_plaque.add_child(_soon)   # appeso sotto la targa, fuori dalla colonna (che sovrappone targa e medaglione)
	if not open:
		_medal.modulate = Color(0.8, 0.8, 0.8)
		_icon.modulate.a = 0.6
		_plaque.add_theme_color_override(&"font_color", Color("a9b4b8"))
	set_state(false, false)


## Rombo della difficoltà a sinistra del nome (come sul canvas): serve il tema, quindi qui e non in _init.
func _ready() -> void:
	if place.difficulty == PlaceData.Difficulty.NONE:
		return
	var sb := _plaque.get_theme_stylebox(&"normal").duplicate() as StyleBox
	var left := sb.content_margin_left
	sb.content_margin_left = left + 12.0
	_plaque.add_theme_stylebox_override(&"normal", sb)
	var gem := Panel.new()
	var gs := StyleBoxFlat.new()
	gs.bg_color = place.color()
	gs.set_border_width_all(1)
	gs.border_color = Color("07090b")
	gem.add_theme_stylebox_override(&"panel", gs)
	gem.mouse_filter = MOUSE_FILTER_IGNORE
	gem.size = Vector2(9, 9)
	gem.pivot_offset = Vector2(4.5, 4.5)
	gem.rotation_degrees = 45.0
	if not Progress.is_open(place):
		gem.modulate = Color(0.8, 0.8, 0.8, 0.8)
	_plaque.add_child(gem)
	var put := func() -> void:
		gem.position = Vector2(left - 10.5, (_plaque.size.y + sb.content_margin_top - sb.content_margin_bottom) * 0.5 - 4.5)
	_plaque.resized.connect(put)
	_box.reset_size()
	put.call()


func _sack_mark() -> Control:
	var mark := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.063, 0.082, 0.102, 0.95)
	style.set_border_width_all(2)
	style.border_color = SACK.color
	style.set_corner_radius_all(15)
	mark.add_theme_stylebox_override(&"panel", style)
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.set_anchors_preset(PRESET_TOP_RIGHT)
	mark.offset_left = -16.0
	mark.offset_top = -12.0
	mark.offset_right = 14.0
	mark.offset_bottom = 18.0
	var icon := TextureRect.new()
	icon.texture = SACK.icon
	icon.modulate = SACK.color
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.position = Vector2(5, 5)
	icon.size = Vector2(20, 20)
	mark.add_child(icon)
	return mark


## Segno azzurro in alto a sinistra: qui si trova quello che manca a ciò che si è segnato, o lo chiede la saga.
func mark_wanted() -> void:
	var mark := Panel.new()
	mark.name = "Wanted"
	var style := StyleBoxFlat.new()
	style.bg_color = ICE
	style.set_border_width_all(3)
	style.border_color = Color("07131a")
	style.set_corner_radius_all(12)
	mark.add_theme_stylebox_override(&"panel", style)
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.position = Vector2(-9, -7)
	mark.size = Vector2(24, 24)
	var dot := Panel.new()
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = Color("07131a")
	dot_style.set_corner_radius_all(4)
	dot.add_theme_stylebox_override(&"panel", dot_style)
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	dot.position = Vector2(8, 8)
	dot.size = Vector2(8, 8)
	mark.add_child(dot)
	_medal.add_child(mark)


## Il corvo e quante delle sue richieste si fanno qui.
func mark_ravens(count: int) -> void:
	var mark := PanelContainer.new()
	mark.name = "Ravens"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.063, 0.082, 0.102, 0.95)
	style.set_border_width_all(2)
	style.border_color = CREAM
	style.set_corner_radius_all(13)
	style.content_margin_left = 6.0
	style.content_margin_right = 8.0
	mark.add_theme_stylebox_override(&"panel", style)
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	mark.grow_horizontal = GROW_DIRECTION_END
	mark.offset_left = -10.0
	mark.offset_top = -36.0
	mark.offset_bottom = -10.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = Ravens.ICON
	icon.custom_minimum_size = Vector2(20, 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = &"NameLabel"
	label.add_theme_font_size_override(&"font_size", 19)
	label.text = str(count)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(label)
	mark.add_child(row)
	_medal.add_child(mark)


## `here`: il PG è in questo luogo (elmo al posto dell'icona); `selected`: alone crema attorno al medaglione.
func set_state(here: bool, selected: bool) -> void:
	var s := SIZE_HERE if here else SIZE
	_medal.custom_minimum_size = Vector2(s, s)
	_icon.texture = HELMET if here else ICONS[place.kind]
	var pad := s * (0.2 if here else 0.22)
	_icon.position = Vector2(pad, pad)
	_icon.size = Vector2(s - pad * 2, s - pad * 2)
	_style.shadow_color = Color(CREAM, 0.95) if selected else Color(0, 0, 0, 0.45)
	_style.shadow_size = 5 if selected else 4
	_style.shadow_offset = Vector2.ZERO if selected else Vector2(0, 2)
	_box.reset_size()


## La terra si è appena aperta: il medaglione si gonfia e torna al suo posto.
func light_up() -> void:
	_medal.pivot_offset = _medal.size * 0.5
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_medal, ^"scale", Vector2.ONE * 1.5, 0.5).from(Vector2.ONE * 0.6)
	tween.tween_property(_medal, ^"scale", Vector2.ONE, 0.6)


## Il punto in basso al centro del segnalino sta su `at` (pixel dello schermo), tenuto dentro lo schermo con la riga sotto la
## targa e fuori dai riquadri `taken` (il titolo in alto, «Torna» in basso); un luogo ben fuori dallo schermo non si mostra.
func place_at(at: Vector2, taken: Array[Rect2] = []) -> void:
	var screen := get_viewport_rect().size
	visible = Rect2(Vector2.ZERO, screen).grow(EDGE).has_point(at)
	if not visible:
		return
	var half := _box.size.x * 0.5
	var tail := _soon.size.y if _soon.visible else 0.0   # la scritta appesa sotto la targa
	position = Vector2(clampf(at.x, half + 8.0, screen.x - half - 8.0), clampf(at.y, _box.size.y + 8.0, screen.y - 8.0 - tail))
	for rect in taken:
		if rect.grow(4.0).intersects(Rect2(position - Vector2(half, _box.size.y), _box.size + Vector2(0.0, tail))):
			position.y = rect.end.y + 4.0 + _box.size.y if rect.position.y < screen.y * 0.5 else rect.position.y - 4.0 - tail
	_box.position = Vector2(-half, -_box.size.y)
	_soon.position = Vector2((_plaque.size.x - _soon.size.x) * 0.5, _plaque.size.y)
