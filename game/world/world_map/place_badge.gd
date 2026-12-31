class_name PlaceBadge
extends Control
## Segnalino di un luogo sulla mappa del mondo (canvas «Mappa del mondo – segnalini, targhe e Torna»): medaglione con
## l'icona del tipo di luogo e l'anello nel colore della difficoltà, targa col nome sotto; anello, segni e tacche sono disegnati con
## `Ink`. A sinistra del medaglione una targhetta
## dice lo stato (`_state`): il lucchetto dove un re chiude ancora la terra (Progress.is_open), i sigilli di un tumulo, «In
## arrivo» per i luoghi non ancora costruiti. Sotto la targa non sta niente: finiva sopra i luoghi vicini. Sta nella UI: world_map.gd lo mette ogni frame sopra il luogo, sempre della stessa misura.
## Dove è rimasto un sacco del PG (DeathSacks) c'è il suo tondino azzurro appeso al medaglione.
## Dove si trova quello che manca (Saga.places_to_mark) c'è un segno azzurro pieno dall'altra parte (`mark_wanted`).
## Dove si fanno le richieste dei corvi c'è il corvo con quante sono, a destra sopra la targa (`mark_ravens`). Un presagio (Omens)
## sta al posto dello stato, col suo segno; le tacche della terra (Notches) sono in fila sul bordo basso della targa.
## Stati: normale, spento (In arrivo), selezionato (secondo anello bianco), «sei qui» (medaglione più grande con l'elmo).

const ICONS := [preload("res://assets/ui/icons/ui_house.tres"), preload("res://assets/ui/icons/ui_pine.tres"),
		preload("res://assets/ui/icons/ui_rock.tres"), preload("res://assets/ui/icons/ui_gate.tres")]   ## per PlaceData.Kind
const HELMET := preload("res://assets/ui/icons/ui_hero.tres")
const SACK := preload("res://data/map_icons/map_icon_sack.tres")
const SEAL := preload("res://assets/ui/icons/ui_seal.tres")
const LOCK := preload("res://assets/ui/icons/ui_lock.tres")
const FIRE := preload("res://assets/ui/icons/ui_fire.tres")
const GLOW := preload("res://assets/ui/kit/kit_glow.tres")
const GEM := preload("res://assets/ui/kit/kit_gem.tres")
const SIZE := 52.0
const SIZE_HERE := 64.0
const OMEN := Color("c3a6ec")
const TICK := 3.0               ## una tacca sulla targa: quanto è alta, e quanto dista dalla prossima
const EDGE := 48.0              ## pixel: un luogo appena fuori dallo schermo tiene il segnalino sul bordo, più lontano no (lì si ammucchierebbero)

var place: PlaceData

var _ink := Ink.new()
var _medal := Control.new()
var _icon := TextureRect.new()
var _plaque := Label.new()
var _state: Label                    ## la scritta della targhetta dello stato, se c'è
var _box := VBoxContainer.new()
var _selected := false


func _init(data: PlaceData) -> void:
	place = data
	mouse_filter = MOUSE_FILTER_IGNORE   # i tocchi passano al plastico (world_map.gd sceglie il luogo)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.add_theme_constant_override(&"separation", -10)   # la targa copre il fondo del medaglione
	add_child(_box)

	_medal.draw.connect(_draw_medal)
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
		_state = _chip(FIRE if fire else SEAL if "/" in word else null, word, Ink.ICE if BarrowCard.ready_to_open(data) else Ink.TEXT, true)
	elif not open:
		_state = _chip(LOCK if data.is_open() else null, "" if data.is_open() else "in arrivo", Ink.TEXT, true)
	var omen: OmenData = Seasons.omens.at(data)
	if omen:
		_chip(omen.icon, "", OMEN, true).get_parent().get_parent().name = "Omen"
	_plaque.draw.connect(_draw_plaque)
	if not open:
		_medal.modulate = Color(0.8, 0.8, 0.8)
		_icon.modulate.a = 0.6
		_plaque.add_theme_color_override(&"font_color", Ink.FAINT)
	set_state(false, false)


## Posto per il rombo della difficoltà a sinistra del nome (come sul canvas): serve il tema, quindi qui e non in _init.
func _ready() -> void:
	if place.difficulty == PlaceData.Difficulty.NONE:
		return
	var sb := _plaque.get_theme_stylebox(&"normal").duplicate() as StyleBox
	sb.content_margin_left += 12.0
	_plaque.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT   # al centro non terrebbe conto del rombo
	if Notches.shown(place):
		sb.content_margin_bottom += TICK
	_plaque.add_theme_stylebox_override(&"normal", sb)
	_box.reset_size()


## Ombra, fondo e anello; scelto, un secondo anello bianco tutto attorno.
func _draw_medal() -> void:
	var center := _medal.size * 0.5
	var radius := center.x
	_ink.picture(GLOW, Rect2(center, Vector2.ZERO).grow(radius * 1.5), Color(Ink.NIGHT, 0.75))
	_ink.arc(center, radius * 0.5, radius, 0.0, 1.0, Color(Ink.NIGHT, 0.9))
	_ink.arc(center, radius - 1.75, 3.5, 0.0, 1.0, place.color())
	if _selected:
		_ink.arc(center, radius + 4.0, 2.5, 0.0, 1.0, Ink.TEXT)
	_ink.draw(_medal)


## Il rombo della difficoltà a sinistra del nome e le tacche in fila sul bordo basso.
func _draw_plaque() -> void:
	if place.difficulty != PlaceData.Difficulty.NONE:
		var sb := _plaque.get_theme_stylebox(&"normal")
		_ink.gem(Vector2(sb.content_margin_left - 13.0, (_plaque.size.y + sb.content_margin_top - sb.content_margin_bottom) * 0.5), 6.0,
				place.color() if Progress.is_open(place) else place.color().darkened(0.3))
	if Notches.shown(place):
		var many := Saga.notches.all().size()
		var done := Saga.notches.count(place)
		var wide := (_plaque.size.x - 16.0 - TICK * (many - 1)) / many
		for i in many:
			_ink.bar(Rect2(8.0 + i * (wide + TICK), _plaque.size.y - TICK - 3.0, wide, TICK), 0.0,
					(Color.WHITE if done == many else Ink.ICE) if i < done else Color(1.0, 1.0, 1.0, 0.2))
	_ink.draw(_plaque)


func _sack_mark() -> Control:
	var mark := Control.new()
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.set_anchors_preset(PRESET_TOP_RIGHT)
	mark.offset_left = -16.0
	mark.offset_top = -12.0
	mark.offset_right = 14.0
	mark.offset_bottom = 18.0
	mark.draw.connect(func() -> void:
		var center := mark.size * 0.5
		_ink.arc(center, 7.5, 15.0, 0.0, 1.0, Color(Ink.NIGHT, 0.95))
		_ink.arc(center, 14.0, 2.0, 0.0, 1.0, SACK.color)
		_ink.picture(SACK.icon, Rect2(center, Vector2.ZERO).grow(10.0), SACK.color)
		_ink.draw(mark))
	return mark


## Losanga azzurra in alto a sinistra: qui si trova quello che manca a ciò che si è segnato, o lo chiede la saga.
func mark_wanted() -> void:
	var mark := TextureRect.new()
	mark.name = "Wanted"
	mark.texture = GEM
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.position = Vector2(-16, -16)
	mark.size = Vector2(40, 40)
	_medal.add_child(mark)


## Il corvo e quante delle sue richieste si fanno qui.
func mark_ravens(count: int) -> void:
	_chip(Ravens.ICON, str(count), Ink.TEXT).get_parent().get_parent().name = "Ravens"


## Targhetta appesa al fondo del medaglione, a destra o a sinistra: un'icona, una scritta corta, o tutte e due.
func _chip(texture: Texture2D, text: String, color: Color, left := false) -> Label:
	var mark := PanelContainer.new()
	mark.theme_type_variation = &"ChipPanel"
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
		icon.modulate = color
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = &"NameLabel"
	label.add_theme_font_size_override(&"font_size", 19)
	label.text = text
	label.visible = text != ""
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override(&"font_color", color)
	row.add_child(label)
	mark.add_child(row)
	_medal.add_child(mark)
	return label


## `here`: il PG è in questo luogo (elmo al posto dell'icona); `selected`: un secondo anello, bianco, attorno al medaglione.
func set_state(here: bool, selected: bool) -> void:
	var s := SIZE_HERE if here else SIZE
	_medal.custom_minimum_size = Vector2(s, s)
	_icon.texture = HELMET if here else ICONS[place.kind]
	var pad := s * (0.2 if here else 0.22)
	_icon.position = Vector2(pad, pad)
	_icon.size = Vector2(s - pad * 2, s - pad * 2)
	_selected = selected
	_medal.queue_redraw()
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
