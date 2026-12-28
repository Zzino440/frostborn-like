class_name WoodcutterCard
extends VBoxContainer
## Quello che fa Bersi, nella sua scheda (FolkPanel, docs/folk.md): la catasta da ritirare, il cibo che gli si può dare, i due
## pezzi che lo aiutano. Il cibo è una gentilezza, non un compito: senza lavora più piano e la scheda lo dice senza allarmi.

const HUT: BuildPieceData = preload("res://data/build/build_woodcutter.tres")
const RECIPE := "res://data/recipes/recipe_build_woodcutter.tres"
const HELPERS: Array[BuildPieceData] = [preload("res://data/build/build_chopping_block.tres"), preload("res://data/build/build_woodshed.tres")]
const HELPS: Array[String] = ["Spacca più in fretta", "%d legni in più sulla catasta" % Woodcutter.SHED]
const FOODS: Array[ItemData] = [
	preload("res://data/items/resources/res_meat_wolf.tres"), preload("res://data/items/consumables/con_meat_roast.tres"),
	preload("res://data/items/consumables/con_broth_bone.tres"), preload("res://data/items/consumables/con_stew_hunter.tres"),
	preload("res://data/items/consumables/con_smoked_meat.tres"),
]

signal took                            ## legna presa: il suono è della scheda
signal ate

var _player: Node
var _huts: Array[Woodcutter] = []      ## un capanno, o due dal focolare 5: una catasta a testa
var _counts: Array[Label] = []
var _bars: Array[ProgressBar] = []
var _nexts: Array[Label] = []


func _init(player: Node) -> void:
	_player = player
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 14)
	_huts = Homestead.huts()
	if _huts.is_empty():
		add_child(_no_hut())
		return
	var piles := HBoxContainer.new()
	piles.add_theme_constant_override(&"separation", 14)
	add_child(piles)
	for hut in _huts:
		var pile := _pile(hut)
		pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piles.add_child(pile)
	add_child(_food())
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	add_child(row)
	for i in HELPERS.size():
		row.add_child(_helper(HELPERS[i], HELPS[i], _huts[0]))
	var tick := Timer.new()
	tick.autostart = true
	tick.timeout.connect(_tell_time)
	add_child(tick)
	_tell_time()


func _pile(hut: Woodcutter) -> Control:
	var box := HomeParts.section("", false)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	box.add_child(row)
	row.add_child(HomeParts.slot(Woodcutter.WOOD, 1))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 10)
	words.add_child(line)
	var title := HomeParts.label(("Catasta piena: aspetta te" if _huts.size() == 1 else "Piena") if hut.stock() >= hut.most() else "Sta spaccando", &"TitleLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var count := HomeParts.label("", &"TitleLabel", HomeParts.AMBER)
	line.add_child(count)
	var bar := HomeParts.bar(0.0, hut.most())
	words.add_child(bar)
	var next := HomeParts.label("", &"DimLabel")
	words.add_child(next)
	_counts.append(count)
	_bars.append(bar)
	_nexts.append(next)
	var take := HomeParts.button("Prendi la legna" if hut.stock() > 0 else "Niente da prendere", &"AccentButton", hut.stock() > 0)
	take.pressed.connect(func() -> void:
		var got := 0
		for i in hut.output.inventory.slots.size():   # con la tettoia i legni sono su due caselle
			got += Supplies.collect(hut.output, i, _player)
		if got > 0:
			took.emit())
	box.add_child(take)
	return box.get_parent()


## Ogni secondo cambiano solo questi tre: i pulsanti restano sotto il dito.
func _tell_time() -> void:
	for i in _huts.size():
		var hut := _huts[i]
		if not is_instance_valid(hut):
			continue
		_counts[i].text = "%d / %d" % [hut.stock(), hut.most()]
		_bars[i].value = hut.stock() + (hut.done if hut.stock() < hut.most() else 0.0)
		_nexts[i].text = "Riprende appena fai posto." if hut.stock() >= hut.most() else \
				("Un legno ogni %s, il prossimo fra %s." % [HomeParts.time(hut.wood_time()), HomeParts.time((1.0 - hut.done) * hut.wood_time())]
				+ (" Ogni tuo viaggio vale un'ora." if _huts.size() == 1 else ""))


# --- il cibo --------------------------------------------------------------

func _food() -> Control:
	var box := HomeParts.section("Qualcosa da mangiare")
	box.add_child(HomeParts.wrapped("Ha mangiato: va svelto per altri %d legni." % Homestead.fed if Homestead.fed > 0
			else "Se mangia va più svelto. Se no, lavora lo stesso."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	box.add_child(row)
	for food in FOODS:
		var have := Supplies.count(food, _player)
		var one := HomeParts.cell(food, have, "+%d legni" % Homestead.value_of(food), &"DimLabel", 120.0)
		var slot: ItemSlot = one.get_child(0)
		slot.name = food.id
		var can := have > 0 and Homestead.can_feed(food)
		one.modulate.a = 1.0 if can else 0.4
		slot.pressed.connect(func() -> void:
			if Homestead.feed(food, _player):
				ate.emit())
		row.add_child(one)
	box.add_child(_may_take())
	return box.get_parent()


func _may_take() -> Control:
	var out := HomeParts.button("Può prendere la carne cruda dai bauli (ne lascia %d)" % Homestead.MEAT_LEFT, &"ChoiceButton")
	out.custom_minimum_size.y = 64.0
	out.icon = HomeParts.TICK_ON if Homestead.takes_meat else HomeParts.TICK_OFF
	out.alignment = HORIZONTAL_ALIGNMENT_LEFT
	out.add_theme_constant_override(&"h_separation", 14)
	out.add_theme_constant_override(&"icon_max_width", 30)
	out.pressed.connect(func() -> void: Homestead.set_takes_meat(not Homestead.takes_meat))
	return out


# --- gli aiuti ------------------------------------------------------------

func _helper(piece: BuildPieceData, help: String, hut: Woodcutter) -> Control:
	var here: bool = hut.get_parent().has_piece(piece.id)
	var open := Hearth.allows(piece)
	var card := HomeParts.fact(Hearth.icon_of(piece), piece.display_name,
			help if here else (help + " · dal Crafting" if open else "Col " + Hearth.needs(piece).to_lower()), Color.WHITE)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if here:
		card.get_child(0).add_child(HomeParts.icon(HomeParts.TICK_ON, 30.0))
	elif not open:
		card.get_child(0).modulate.a = 0.6
	return card


# --- senza capanno --------------------------------------------------------

func _no_hut() -> Control:
	var item: ItemData = HUT.cost.keys()[0]
	var ready: bool = _player.inventory.get_item_count(item) > 0 or Supplies.count(item, _player) > 0
	var box := HomeParts.section("Gli serve un tetto")
	box.add_child(HomeParts.wrapped("Il capanno è pronto. Mettilo nella base: lui ci va da solo e comincia." if ready
			else "Col suo capanno spacca legna tutto il giorno, anche mentre sei via. Il capanno si crea dal Crafting."))
	var picture := HomeParts.icon(Hearth.icon_of(HUT), 180.0)
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(picture)
	if ready:
		var place := HomeParts.button("Mettilo nella base", &"AccentButton")
		place.pressed.connect(func() -> void:
			var hud := get_tree().current_scene.get_node(^"Hud")
			hud.close_panels()
			hud.open_panel(&"BuildPanel"))
		box.add_child(place)
		return box.get_parent()
	var recipe: RecipeData = load(RECIPE)
	var needs := HBoxContainer.new()
	needs.alignment = BoxContainer.ALIGNMENT_CENTER
	needs.add_theme_constant_override(&"separation", 14)
	box.add_child(needs)
	for part: ItemData in recipe.ingredients:
		var have := Supplies.count(part, _player)
		needs.add_child(HomeParts.cell(part, 1, "%d / %d" % [mini(have, 999), recipe.ingredients[part]],
				&"NameLabel" if have >= recipe.ingredients[part] else &"MissingLabel", 110.0))
	var pin := HomeParts.button("Segnato" if Saga.pinned == recipe else "Segna", &"SecondaryButton")
	pin.tooltip_text = "Tienilo sotto gli occhi mentre giochi"
	pin.pressed.connect(func() -> void: Saga.pin(null if Saga.pinned == recipe else recipe))
	box.add_child(pin)
	return box.get_parent()
