extends ScreenPanel
## La scheda di chi vive al focolare e non commercia (docs/folk.md): a sinistra chi parla, a destra quello che fa per te. Hallbera
## il cesto, Odd il filo dell'arma, Ingunn i rimedi e le rune, Bersi la catasta (WoodcutterCard). Si apre parlando con loro (Person).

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
	Homestead.changed.connect(refresh)
	Saga.changed.connect(refresh)
	Progress.changed.connect(refresh)
	_player.inventory.changed.connect(refresh)
	_player.held_changed.connect(refresh.unbind(1))


## Chi ha parlato (Person): una riga nuova ogni volta che la si va a trovare.
func tell(data: PersonData) -> void:
	_data = data
	_asking = false
	_side.tell(data, Folk.talk(data))
	refresh()


func _refresh() -> void:
	if not _data:
		return
	%Title.text = Folk.full_name(_data)
	for child in _service.get_children():
		_service.remove_child(child)
		child.queue_free()
	match _data.id:
		Homestead.WOODCUTTER:
			var card := WoodcutterCard.new(_player)
			card.took.connect(func() -> void:
				%TakeSound.play()
				refresh())             # lo zaino avvisa prima che la catasta sia vuota
			card.ate.connect(%EatSound.play)
			_service.add_child(card)
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		Folk.HUNTER:
			_service.add_child(_gift("Nel cesto", "Quello che ha preso mentre eri via.", "Il cesto è vuoto. Al tuo prossimo ritorno ci sarà qualcosa."))
		Folk.SMITH:
			_service.add_child(_blade())
			_service.add_child(HomeParts.fact(FORGE_ICON, "Alla fucina", "Finché c'è lui, la fucina lavora il %d%% più in fretta." % roundi(100.0 * (1.0 - Folk.HELP))))
		Folk.HEALER:
			_service.add_child(_gift("Rimedi", "Preparati per il prossimo viaggio.", "Niente di pronto. Le erbe seccano mentre sei via."))
			_service.add_child(_runes())


# --- cesto e rimedi -------------------------------------------------------

func _gift(title: String, text: String, empty: String) -> Control:
	var gift: Dictionary = Folk.gifts.get(_data.id, {})
	var box := HomeParts.section(title)
	box.add_child(HomeParts.wrapped(empty if gift.is_empty() else text))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	box.add_child(row)
	for item: ItemData in gift:
		row.add_child(HomeParts.cell(item, gift[item], item.display_name))
	var take := HomeParts.button("Prendi tutto", &"AccentButton", not gift.is_empty())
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
	var box := HomeParts.section("Il filo")
	box.add_child(HomeParts.wrapped("L'arma che hai in mano fa più male fino alla fine del prossimo viaggio."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	box.add_child(row)
	if weapon:
		row.add_child(HomeParts.cell(weapon, 1, weapon.display_name))
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		var now: float = weapon.attack.damage * _player.stats.factor(StatModifier.Stat.WEAPON_DAMAGE)
		var bare: float = now - weapon.attack.damage * (Folk.SHARP if done else 0.0)
		words.add_child(HomeParts.label("Danno %d" % roundi(now) if done else "Danno %d → %d" % [roundi(bare), roundi(bare + weapon.attack.damage * Folk.SHARP)],
				&"TitleLabel", HomeParts.GREEN if done else Color.TRANSPARENT))
		words.add_child(HomeParts.label("Affilata: +%d%%" % roundi(Folk.SHARP * 100.0) if done else "+%d%% per un viaggio" % roundi(Folk.SHARP * 100.0), &"DimLabel"))
		if not done:
			var have := Supplies.count(Folk.IRON, _player)
			row.add_child(HomeParts.cell(Folk.IRON, 1, "%d / %d" % [mini(have, 999), Folk.SHARP_COST], &"NameLabel" if have >= Folk.SHARP_COST else &"MissingLabel"))
	var act := HomeParts.button("È affilata" if done else ("Affila" if why == "" else why), &"AccentButton", why == "")
	act.pressed.connect(func() -> void:
		if Folk.sharpen(_player):
			%SharpenSound.play())
	box.add_child(act)
	return box.get_parent()


# --- rune -----------------------------------------------------------------

## Come dal focolare: gratis, due tocchi, poi si apre la schermata Eroe per sceglierle di nuovo.
func _runes() -> Control:
	var count := Progress.carved.size()
	var panel := HomeParts.fact(RUNE_ICON, "Le rune", "Se una scelta non ti somiglia più, si ricomincia. Non costa niente." if count > 0 else "Quando ne avrai incise, qui si può sempre ricominciare.")
	if count > 0:
		var again := HomeParts.button("Sì, da capo" if _asking else "Ripensa le rune (%d)" % count, &"DangerButton" if _asking else &"SecondaryButton", true)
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
