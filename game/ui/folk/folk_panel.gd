extends ScreenPanel
## La scheda di chi vive al focolare e non commercia (docs/folk.md): a sinistra chi parla, a destra quello che fa per te. Hallbera
## il cesto, Odd il filo dell'arma, Ingunn i rimedi e le rune. Si apre parlando con loro (Person).

const AMBER := Color("e3a24a")
const GREEN := Color("9cc27a")
const SLOT := 92.0
const BUTTON := 68.0
const FORGE_ICON := preload("res://assets/third_party/game_icons/anvil_impact.svg")
const RUNE_ICON := preload("res://assets/third_party/game_icons/rune_stone.svg")

var _data: PersonData
var _side := PersonSide.new()
var _service := VBoxContainer.new()
var _asking := false                  ## «Ripensa le rune» toccato una volta: aspetta la conferma


func _ready() -> void:
	super()
	%Body.add_child(_side)
	_service.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_service.add_theme_constant_override(&"separation", 16)
	%Body.add_child(_service)


func _bound() -> void:
	Folk.changed.connect(refresh)
	Progress.changed.connect(refresh)
	_player.inventory.changed.connect(refresh)
	_player.held_changed.connect(refresh.unbind(1))


## Chi ha parlato (Person): una riga nuova ogni volta che la si va a trovare.
func tell(data: PersonData) -> void:
	_data = data
	_asking = false
	_side.tell(data, Folk.line(data))
	refresh()


func _refresh() -> void:
	if not _data:
		return
	%Title.text = "%s, %s" % [_data.display_name, _data.role]
	for child in _service.get_children():
		_service.remove_child(child)
		child.queue_free()
	match _data.id:
		Folk.HUNTER:
			_service.add_child(_gift("Nel cesto", "Quello che ha preso mentre eri via.", "Il cesto è vuoto. Al tuo prossimo ritorno ci sarà qualcosa."))
		Folk.SMITH:
			_service.add_child(_blade())
			_service.add_child(_fact(FORGE_ICON, "Alla fucina", "Finché c'è lui, la fucina lavora il %d%% più in fretta." % roundi(100.0 * (1.0 - Folk.HELP))))
		Folk.HEALER:
			_service.add_child(_gift("Rimedi", "Preparati per il prossimo viaggio.", "Niente di pronto. Le erbe seccano mentre sei via."))
			_service.add_child(_runes())


# --- cesto e rimedi -------------------------------------------------------

func _gift(title: String, text: String, empty: String) -> Control:
	var gift: Dictionary = Folk.gifts.get(_data.id, {})
	var box := _section(title)
	box.add_child(_wrapped(empty if gift.is_empty() else text))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	box.add_child(row)
	for item: ItemData in gift:
		row.add_child(_cell(item, gift[item], item.display_name))
	var take := _button("Prendi tutto", &"AccentButton", not gift.is_empty())
	take.pressed.connect(func() -> void:
		%TakeSound.play()
		Folk.take_gift(_data.id, _player))
	box.add_child(take)
	return box.get_parent()


# --- il filo dell'arma ----------------------------------------------------

func _blade() -> Control:
	var weapon: ItemData = _player.held if _player.held and _player.held.attack else null
	var why := Folk.can_sharpen(_player)
	var done := weapon != null and weapon.id == Folk.sharp
	var box := _section("Il filo")
	box.add_child(_wrapped("L'arma che hai in mano fa più male fino alla fine del prossimo viaggio."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	box.add_child(row)
	if weapon:
		row.add_child(_cell(weapon, 1, weapon.display_name))
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		var now: float = weapon.attack.damage * _player.stats.factor(StatModifier.Stat.WEAPON_DAMAGE)
		var bare: float = now - weapon.attack.damage * (Folk.SHARP if done else 0.0)
		words.add_child(_label("Danno %d" % roundi(now) if done else "Danno %d → %d" % [roundi(bare), roundi(bare + weapon.attack.damage * Folk.SHARP)],
				&"TitleLabel", GREEN if done else Color.TRANSPARENT))
		words.add_child(_label("Affilata: +%d%%" % roundi(Folk.SHARP * 100.0) if done else "+%d%% per un viaggio" % roundi(Folk.SHARP * 100.0), &"DimLabel"))
		if not done:
			var have := Supplies.count(Folk.IRON, _player)
			row.add_child(_cell(Folk.IRON, 1, "%d / %d" % [mini(have, 999), Folk.SHARP_COST], &"NameLabel" if have >= Folk.SHARP_COST else &"MissingLabel"))
	var act := _button("È affilata" if done else ("Affila" if why == "" else why), &"AccentButton", why == "")
	act.pressed.connect(func() -> void:
		if Folk.sharpen(_player):
			%SharpenSound.play())
	box.add_child(act)
	return box.get_parent()


# --- rune -----------------------------------------------------------------

## Come dal focolare: gratis, due tocchi, poi si apre la schermata Eroe per sceglierle di nuovo.
func _runes() -> Control:
	var count := Progress.carved.size()
	var panel := _fact(RUNE_ICON, "Le rune", "Se una scelta non ti somiglia più, si ricomincia. Non costa niente." if count > 0 else "Quando ne avrai incise, qui si può sempre ricominciare.")
	if count > 0:
		var again := _button("Sì, da capo" if _asking else "Ripensa le rune (%d)" % count, &"DangerButton" if _asking else &"SecondaryButton", true)
		again.custom_minimum_size.x = 250.0
		again.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		again.pressed.connect(_on_rethink)
		panel.get_child(0).add_child(again)
	return panel


func _on_rethink() -> void:
	if not _asking:
		_asking = true
		refresh()
		return
	Progress.forget_runes()
	get_tree().current_scene.get_node(^"Hud").open_panel(&"HeroPanel")


# --- pezzi ----------------------------------------------------------------

## Riquadro grande con un titolo; restituisce la colonna, il riquadro è suo padre.
func _section(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	panel.add_child(box)
	box.add_child(_label(title, &"TitleLabel"))
	return box


## Riquadro basso: icona, titolo e una frase, in fila.
func _fact(icon: Texture2D, title: String, text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DetailPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	panel.add_child(row)
	var picture := TextureRect.new()
	picture.texture = icon
	picture.custom_minimum_size = Vector2(56.0, 56.0)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.modulate = AMBER
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	words.add_child(_label(title, &"SectionLabel"))
	words.add_child(_wrapped(text))
	return panel


func _cell(item: ItemData, quantity: int, text: String, variation := &"NameLabel") -> Control:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = 132.0
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(SLOT, SLOT)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cell.add_child(slot)
	slot.ready.connect(slot.show_item.bind(item, quantity, false))   # i colori della rarità vengono dal tema
	var label := _label(text, variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(label)
	return cell


func _button(text: String, variation: StringName, on: bool) -> Button:
	var button := Button.new()
	button.theme_type_variation = variation
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = BUTTON
	button.text = text
	button.disabled = not on
	return button


func _wrapped(text: String) -> Label:
	var label := _label(text, &"Label")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _label(text: String, variation: StringName, color := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color != Color.TRANSPARENT:
		label.add_theme_color_override(&"font_color", color)
	return label
