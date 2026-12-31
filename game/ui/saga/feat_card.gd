class_name FeatCard
extends PanelContainer
## Un'impresa nella lista: segno del metallo già preso, cosa si conta, a che punto è, i tre gradini, il premio del prossimo e quello
## che lascia l'oro (preso l'oro, resta scritto quello che vale).

const METALS: Array[Color] = [Color("c98a55"), Color("d3dde3"), Color("f2c75e")]   ## bronzo, argento, oro
const NONE := Color(1.0, 1.0, 1.0, 0.45)
const ICON_SIDE := 56.0


## I tre gradini, come tre borchie: piene quelle prese. Una nuova cade dall'alto e si pianta (`strike`).
class Studs extends Control:
	const RADIUS := 8.0
	const GAP := 24.0
	const FALL := 0.12
	var shown := 0
	var _ink := Ink.new()
	var _high := 0.0:                  ## quella che cade: 1 = in alto, 0 = piantata
		set(value):
			_high = value
			queue_redraw()
	var _ring := 1.0:                  ## l'onda del colpo, da 0 a 1
		set(value):
			_ring = value
			queue_redraw()

	func _init(count: int) -> void:
		shown = count
		custom_minimum_size = Vector2(GAP * 2.0 + RADIUS * 2.0, RADIUS * 2.0 + 2.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in METALS.size():
			var center := Vector2(RADIUS + i * GAP, size.y * 0.5)
			var falling := i == shown and _high > 0.0
			if i < shown or falling:
				var radius := RADIUS * (1.0 + 2.2 * _high) if falling else RADIUS
				_ink.arc(center, radius * 0.5, radius, 0.0, 1.0, Color(METALS[i], 1.0 - 0.8 * _high) if falling else METALS[i])
				_ink.arc(center - Vector2.ONE * radius * 0.3, radius * 0.15, radius * 0.3, 0.0, 1.0, Color(1.0, 1.0, 1.0, 0.55))
			else:
				_ink.arc(center, RADIUS - 1.0, 2.0, 0.0, 1.0, Color(METALS[i], 0.5))
			if i == shown - 1 and _ring < 1.0:
				_ink.arc(center, RADIUS + 22.0 * _ring, 3.0, 0.0, 1.0, Color(METALS[i], 0.9 * (1.0 - _ring)))
		_ink.draw(self)

	func strike() -> void:
		var tween := create_tween()
		tween.tween_property(self, ^"_high", 0.0, FALL).from(1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void: shown += 1)
		tween.tween_property(self, ^"_ring", 1.0, 0.45).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


var id: StringName
var studs: Studs
var _icon: TextureRect


## `seen` = gradini già visti: le borchie degli altri arrivano con `strike`.
func _init(feat: FeatData, seen: int) -> void:
	id = feat.id
	theme_type_variation = &"DetailPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var feats: Feats = Saga.feats
	var taken := feats.steps(feat)
	var over := taken == feat.goals.size()
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	add_child(row)
	_icon = _picture(feat.icon, ICON_SIDE)
	_icon.modulate = METALS[seen - 1] if seen > 0 else NONE
	row.add_child(_icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 3)
	row.add_child(words)

	var head := HBoxContainer.new()
	words.add_child(head)
	head.add_child(_label(feat.title, &"NameLabel", true))
	studs = Studs.new(seen)
	head.add_child(studs)

	var middle := HBoxContainer.new()
	words.add_child(middle)
	middle.add_child(_label(feat.text, &"DimLabel", true))
	middle.add_child(_label(str(feats.count(feat)) if over else "%d / %d" % [mini(feats.count(feat), feats.goal(feat)), feats.goal(feat)],
			&"DimLabel" if over else &"AccentLabel", false))
	if over:
		if feat.gives:
			words.add_child(_prize(feat.gives))
		return
	var last := HBoxContainer.new()
	last.add_theme_constant_override(&"separation", 10)
	words.add_child(last)
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"CraftProgress"
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8.0
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = feats.goal(feat)
	bar.value = feats.count(feat)
	last.add_child(bar)
	last.add_child(_label("+%d Fama" % Feats.FAME[taken], &"SectionLabel", false))
	words.add_child(_prize("Oro · %s" % feat.prize()))


## Si pianta la borchia dopo: al colpo la scheda sussulta e il segno prende il metallo nuovo.
func strike() -> void:
	var metal := METALS[studs.shown]
	studs.strike()
	pivot_offset = size * 0.5
	var tween := create_tween()
	tween.tween_interval(Studs.FALL)
	tween.tween_property(self, ^"scale", Vector2.ONE, 0.3).from(Vector2.ONE * 0.97).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, ^"modulate", Color.WHITE, 0.5).from(Color(1.45, 1.42, 1.3))
	tween.parallel().tween_property(_icon, ^"modulate", metal, 0.3)


func _prize(text: String) -> Label:
	var label := _label(text, &"DimLabel", true)
	label.add_theme_color_override(&"font_color", METALS[-1])
	return label


func _label(text: String, variation: StringName, wide: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	if wide:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.custom_minimum_size.x = 1.0
	return label


func _picture(texture: Texture2D, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.custom_minimum_size = Vector2.ONE * side
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return picture
