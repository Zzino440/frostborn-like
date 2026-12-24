class_name FeatCard
extends PanelContainer
## Un'impresa nella lista: segno del metallo già preso, cosa si conta, a che punto è, i tre gradini, il premio del prossimo e quello
## che lascia l'oro (preso l'oro, resta scritto quello che vale).

const METALS: Array[Color] = [Color("c98a55"), Color("d3dde3"), Color("f2c75e")]   ## bronzo, argento, oro
const NONE := Color(1.0, 1.0, 1.0, 0.45)
const ICON_SIDE := 56.0


## I tre gradini, come tre borchie: piene quelle prese.
class Studs extends Control:
	const RADIUS := 8.0
	const GAP := 24.0
	var taken := 0

	func _init(count: int) -> void:
		taken = count
		custom_minimum_size = Vector2(GAP * 2.0 + RADIUS * 2.0, RADIUS * 2.0 + 2.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in METALS.size():
			var center := Vector2(RADIUS + i * GAP, size.y * 0.5)
			if i < taken:
				draw_circle(center, RADIUS, METALS[i], true, -1.0, true)
				draw_circle(center - Vector2.ONE * RADIUS * 0.3, RADIUS * 0.3, Color(1.0, 1.0, 1.0, 0.55), true, -1.0, true)
			else:
				draw_circle(center, RADIUS - 1.0, Color(METALS[i], 0.5), false, 2.0, true)


func _init(feat: FeatData) -> void:
	theme_type_variation = &"DetailPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var feats: Feats = Saga.feats
	var taken := feats.steps(feat)
	var over := taken == feat.goals.size()
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	add_child(row)
	var icon := _picture(feat.icon, ICON_SIDE)
	icon.modulate = METALS[taken - 1] if taken > 0 else NONE
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 3)
	row.add_child(words)

	var head := HBoxContainer.new()
	words.add_child(head)
	head.add_child(_label(feat.title, &"NameLabel", true))
	head.add_child(Studs.new(taken))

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
