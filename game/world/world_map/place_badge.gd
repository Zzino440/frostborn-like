class_name PlaceBadge
extends Control
## Segnalino di un luogo sulla mappa del mondo (canvas «Mappa del mondo – segnalini, targhe e Torna»): medaglione con
## l'icona del tipo di luogo e l'anello nel colore della difficoltà, targa col nome sotto. A sinistra del medaglione una targhetta
## dice lo stato (`_state`): il lucchetto dove un re chiude ancora la terra (Progress.is_open), i sigilli di un tumulo, «In
## arrivo» per i luoghi non ancora costruiti. Sotto la targa non sta niente: finiva sopra i luoghi vicini. Sta nella UI: world_map.gd lo mette ogni frame sopra il luogo, sempre della stessa misura.
## Dove è rimasto un sacco del PG (DeathSacks) c'è il suo tondino azzurro appeso al medaglione.
## Dove si trova quello che manca (Saga.places_to_mark) c'è un segno azzurro pieno dall'altra parte (`mark_wanted`).
## Dove si fanno le richieste dei corvi c'è il corvo con quante sono, a destra sopra la targa (`mark_ravens`). Un presagio (Omens)
## sta al posto dello stato, col suo segno; le tacche della terra (Notches) sono in fila sul bordo basso della targa.
## Stati: normale, spento (In arrivo), selezionato (alone crema), «sei qui» (medaglione più grande con l'elmo).

const ICONS := [preload("res://assets/ui/map/map_house.svg"), preload("res://assets/ui/map/map_tree.svg"),
		preload("res://assets/ui/map/map_rock.svg"), preload("res://assets/third_party/game_icons/dungeon_gate.svg")]   ## per PlaceData.Kind
const HELMET := preload("res://assets/ui/icons/ui_helmet_base_icon_v01.svg")
const SACK := preload("res://data/map_icons/map_icon_sack.tres")
const SEAL := preload("res://assets/ui/map/map_seal.svg")
const LOCK := preload("res://assets/ui/icons/ui_lock_base_icon_v01.svg")
const FIRE := preload("res://assets/third_party/game_icons/campfire.svg")
const READY := Color("8fe0a0")
const BRONZE := Color("c9ab74")
const CREAM := Color("e9dfc6")
const ICE := Color("8fd6f2")
const SIZE := 52.0
const SIZE_HERE := 64.0
const OMEN := Color("c3a6ec")
const TICK := 3.0               ## una tacca sulla targa: quanto è alta, e quanto dista dalla prossima
const EDGE := 48.0              ## pixel: un luogo appena fuori dallo schermo tiene il segnalino sul bordo, più lontano no (lì si ammucchierebbero)

var place: PlaceData

var _medal := Panel.new()
var _icon := TextureRect.new()
var _plaque := Label.new()
var _state: Label                    ## la scritta della targhetta dello stato, se c'è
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
	if open and data.kind == PlaceData.Kind.BARROW:
		var words := BarrowCard.state(data).split(" ")   # «Sigilli 1/3», «Porta aperta», «Sigilli 3/3 · Focolare 5/6»
		var fire := words.size() > 2 and Progress.seals_counted(data) == Progress.seals_needed(data)   # coi sigilli in mano conta il fuoco
		var word := words[-1] if fire else words[1]
		_state = _chip(FIRE if fire else SEAL if "/" in word else null, word, READY if BarrowCard.ready_to_open(data) else BRONZE, true)
	elif not open:
		_state = _chip(LOCK if data.is_open() else null, "" if data.is_open() else "in arrivo", BRONZE, true)
	var omen: OmenData = Seasons.omens.at(data)
	if omen:
		_chip(omen.icon, "", OMEN, true).get_parent().get_parent().name = "Omen"
	if Notches.shown(data):
		_plaque.draw.connect(_draw_notches)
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
	if Notches.shown(place):
		sb.content_margin_bottom += TICK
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


func _draw_notches() -> void:
	var many := Saga.notches.all().size()
	var done := Saga.notches.count(place)
	var wide := (_plaque.size.x - 16.0 - TICK * (many - 1)) / many
	for i in many:
		_plaque.draw_rect(Rect2(8.0 + i * (wide + TICK), _plaque.size.y - TICK - 3.0, wide, TICK),
				(CREAM if done == many else BRONZE) if i < done else Color(1, 1, 1, 0.16))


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
	_chip(Ravens.ICON, str(count), CREAM).get_parent().get_parent().name = "Ravens"


## Targhetta appesa al fondo del medaglione, a destra o a sinistra: un'icona, una scritta corta, o tutte e due.
func _chip(texture: Texture2D, text: String, color: Color, left := false) -> Label:
	var mark := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.063, 0.082, 0.102, 0.95)
	style.set_border_width_all(2)
	style.border_color = color
	style.set_corner_radius_all(13)
	style.content_margin_left = 6.0
	style.content_margin_right = 8.0 if text else 6.0
	mark.add_theme_stylebox_override(&"panel", style)
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT if left else PRESET_BOTTOM_RIGHT)
	mark.grow_horizontal = GROW_DIRECTION_BEGIN if left else GROW_DIRECTION_END
	mark.offset_left = 10.0 if left else -10.0
	mark.offset_right = mark.offset_left
	mark.offset_top = -36.0
	mark.offset_bottom = -10.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	if texture:
		var icon := TextureRect.new()
		icon.texture = texture
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = &"NameLabel"
	label.add_theme_font_size_override(&"font_size", 19)
	label.text = text
	label.visible = text != ""
	label.mouse_filter = MOUSE_FILTER_IGNORE
	if color == READY:
		label.add_theme_color_override(&"font_color", READY)
	row.add_child(label)
	mark.add_child(row)
	_medal.add_child(mark)
	return label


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


## Il punto in basso al centro del segnalino sta su `at` (pixel dello schermo), tenuto dentro lo schermo e fuori dai riquadri `taken` (il titolo in alto, «Torna» in basso); un luogo ben fuori dallo schermo non si mostra.
func place_at(at: Vector2, taken: Array[Rect2] = []) -> void:
	var screen := get_viewport_rect().size
	visible = Rect2(Vector2.ZERO, screen).grow(EDGE).has_point(at)
	if not visible:
		return
	var half := _box.size.x * 0.5
	position = Vector2(clampf(at.x, half + 8.0, screen.x - half - 8.0), clampf(at.y, _box.size.y + 8.0, screen.y - 8.0))
	for rect in taken:
		if rect.grow(4.0).intersects(Rect2(position - Vector2(half, _box.size.y), _box.size)):
			position.y = rect.end.y + 4.0 + _box.size.y if rect.position.y < screen.y * 0.5 else rect.position.y - 4.0
	_box.position = Vector2(-half, -_box.size.y)
