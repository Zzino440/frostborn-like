extends PanelContainer
## Scheda del ritorno (docs/ui.md → «Scheda del ritorno»): rientrando nella base dopo un viaggio dice cosa si è portato a casa
## (i pezzi migliori, la Fama, i nemici, i sigilli, le tacche) e, al massimo tre righe da toccare, cosa si può fare adesso: le stazioni,
## l'orto e la catasta da svuotare (due o più: «Ritira tutto»), quello che si è rovinato da riparare (o il banco per farlo), un pezzo migliore di quello
## che si ha addosso, il focolare da alzare, e quello a cui manca meno, con cosa manca e dove si prende. Resta HOLD s; un tocco o
## un colpo preso la chiudono.
## Il viaggio comincia al primo luogo fuori dalla base (`leave`, dall'HUD: anche riaprendo il gioco in una zona) e somma anche
## più terre di fila; «Torna» dalla mappa del mondo non lo tocca. Viaggio vuoto = niente scheda; dopo una morte parla solo la schermata della morte. Aprendo il gioco nella base con
## qualcosa di pronto, la stessa scheda («Mentre eri via») con le sole stazioni.

const HOLD := 8.0
const FADE := 0.3
const TOP := 100.0                     ## sotto i pulsanti in alto; con più avvisi scende
const GAP := 10.0
const LOOK := 0.3                      ## ogni quanto guarda se si può mostrare (s)
const PATIENCE := 45.0                 ## se dopo tanto la strada non è libera, non serve più
const FINDS := 6
const LINES := 3
const SLOT := 56.0
const FIRE := preload("res://assets/ui/icons/ui_fire.tres")
const MEND_SOUND := preload("res://game/ui/crafting/craft_done.tres")

var finds: Dictionary[ItemData, int] = {}
var fame := 0
var kills := 0
var seals := 0
var notches := 0                       ## tacche nuove delle terre (Notches)
var promised := -1                     ## Fama di un giuramento mantenuto, già dentro `fame` (-1 = nessuno)

var _player: Node
var _away := false                     ## in viaggio: si conta
var _opened := false                   ## la base si è già vista in questa sessione
var _seals_had := 0
var _asked := 0                        ## cambia a ogni luogo e a ogni morte: la scheda in attesa non serve più
var _tween: Tween

@onready var _toasts: ItemToasts = get_node_or_null(^"../../ItemToasts")
@onready var _announcer: Control = get_node_or_null(^"../../Announcer")


func _ready() -> void:
	hide()
	gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and click.pressed:
			close())
	if _toasts:
		_toasts.stacked.connect(_make_room)


func bind(player: Node) -> void:
	_player = player
	_seals_had = _seal_count()
	player.health.damaged.connect(func(_amount: float, _from: Vector3) -> void: close())   # c'è altro da guardare
	GameEvents.gathered.connect(_on_found)
	GameEvents.looted.connect(_on_found)
	GameEvents.enemy_killed.connect(func(_data: Resource, _enemy: Node3D) -> void: kills += int(_away))
	Progress.fame_gained.connect(_on_fame)
	Progress.seals_changed.connect(func() -> void:
		var now := _seal_count()
		seals += maxi(now - _seals_had, 0) if _away else 0
		_seals_had = now)
	Hearth.oaths.kept.connect(func(more: int) -> void: promised = more)
	Saga.notches.carved.connect(func(_place: PlaceData, _notch: NotchData) -> void: notches += int(_away))
	GameEvents.place_entered.connect(_on_place_entered)
	GameEvents.player_died.connect(func(_place: Resource) -> void:
		_forget()
		_opened = true)


func _on_found(item: ItemData, quantity: int) -> void:
	if _away:
		finds[item] = finds.get(item, 0) + quantity


func _on_fame(amount: int, _reason: String) -> void:
	fame += amount if _away else 0


## Via dalla base: da qui si conta. Già in viaggio, si continua.
func leave() -> void:
	if not _away:
		_forget()
		_away = true
		_seals_had = _seal_count()


func _on_place_entered(place: PlaceData) -> void:
	_asked += 1
	close()
	if place.difficulty != PlaceData.Difficulty.NONE:
		leave()
		return
	var trip := _away and has_news()
	var first := not _opened
	_away = false
	_opened = true
	if trip or (first and not _stations().is_empty()):
		_show_when_calm(trip)
	else:
		_forget()


## C'è qualcosa da raccontare.
func has_news() -> bool:
	return not finds.is_empty() or fame > 0 or kills > 0 or seals > 0


func _forget() -> void:
	_asked += 1
	_away = false
	finds = {}
	fame = 0
	kills = 0
	seals = 0
	notches = 0
	promised = -1


## Prima finiscono caricamento, annunci e cartelli: la scheda è l'ultima a parlare.
func _show_when_calm(trip: bool) -> void:
	var mine := _asked
	var waited := 0.0
	while waited < 0.6 or not _is_calm():
		await get_tree().create_timer(LOOK).timeout
		waited += LOOK
		if mine != _asked:
			return
		if waited > PATIENCE:
			_forget()
			return
	if not trip and _stations().is_empty():    # svuotate mentre si aspettava
		_forget()
		return
	_fill(trip)
	_forget()
	modulate.a = 0.0
	show()
	reset_size()
	_make_room()
	pivot_offset = Vector2(size.x * 0.5, 0.0)
	_restart()
	_tween.set_parallel().tween_property(self, ^"modulate:a", 1.0, FADE)
	_tween.tween_property(self, ^"scale", Vector2.ONE, FADE).from(Vector2(0.96, 0.96)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_interval(HOLD)
	_tween.chain().tween_callback(close)


func _is_calm() -> bool:
	var tree := get_tree()
	var loading := tree.current_scene.get_node_or_null(^"LoadingScreen") as CanvasLayer if tree.current_scene else null
	return is_inside_tree() and (get_parent() as Control).is_visible_in_tree() and not (loading and loading.visible) \
			and not get_viewport().disable_3d and not tree.paused and not tree.has_group(&"overlay") and not Raid.running(tree) \
			and not (_announcer and _announcer.is_busy())


func close() -> void:
	if not visible:
		return
	_restart()
	_tween.tween_property(self, ^"modulate:a", 0.0, FADE)
	_tween.tween_callback(hide)


func _restart() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


func _make_room() -> void:
	position.y = maxf(TOP, _toasts.bottom() + GAP) if _toasts else TOP


# --- cosa dice ------------------------------------------------------------

func _fill(trip: bool) -> void:
	for box: Node in [%Finds, %Deeds, %Lines]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	%Title.text = "Di nuovo a casa" if trip else "Mentre eri via"
	for part: Control in [%Fame, %Level, %Bar, %Trip]:
		part.visible = trip
	if trip:
		%Fame.text = "+%d Fama" % fame
		%Fame.visible = fame > 0
		%Level.text = "Liv. %d" % Progress.level
		var share := clampf(float(Progress.fame) / Progress.cost(), 0.0, 1.0)
		%Bar.value = maxf(share - float(fame) / Progress.cost(), 0.0)
		%Bar.create_tween().tween_property(%Bar, ^"value", share, 0.9).set_delay(FADE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		for item in best_finds():
			var slot := ItemSlot.new()
			slot.custom_minimum_size = Vector2(SLOT, SLOT)
			slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			%Finds.add_child(slot)
			slot.show_item(item, finds[item], false)
		if kills > 0:
			_add_deed("1 nemico" if kills == 1 else "%d nemici" % kills)
		if seals > 0:
			_add_deed("1 sigillo" if seals == 1 else "%d sigilli" % seals)
		if notches > 0:
			_add_deed("1 tacca" if notches == 1 else "%d tacche" % notches)
		if promised >= 0:
			_add_deed("Giuramento +%d" % promised)
		%Trip.visible = %Finds.get_child_count() + %Deeds.get_child_count() > 0
	var lines := _station_lines()
	if trip:
		if lines.size() == LINES:              # tutte stazioni: un posto a quello che si può fare
			lines.append_array(_next_steps())
			lines = lines.slice(0, 1) + lines.slice(LINES) + lines.slice(1, LINES)
		else:
			lines.append_array(_next_steps())
	for line in lines.slice(0, LINES):
		%Lines.add_child(_line(line))


## I pezzi migliori: prima la rarità, poi la quantità.
func best_finds() -> Array[ItemData]:
	var out := finds.keys()
	out.sort_custom(func(a: ItemData, b: ItemData) -> bool:
		return [a.rarity, finds[a], a.id] > [b.rarity, finds[b], b.id])
	return Array(out.slice(0, FINDS), TYPE_OBJECT, &"Resource", ItemData)


func _add_deed(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"NameLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	%Deeds.add_child(label)


## Una riga: {icon, text, action}.
func _line(line: Dictionary) -> Button:
	var button := RoomyButton.new()
	button.theme_type_variation = &"SecondaryButton"
	button.custom_minimum_size.y = 44.0
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_constant_override(&"icon_max_width", 36)
	button.icon = line.icon
	button.text = line.text
	button.pressed.connect(func() -> void:
		close()
		line.action.call())
	return button


## Stazioni con qualcosa di pronto. Si leggono le uscite: il lavoro finito a base scarica non fa segnali.
func _stations() -> Array[CraftingStation]:
	var out: Array[CraftingStation] = []
	var plot := get_tree().get_first_node_in_group(&"base_plot") as BasePlot
	if plot:
		for node: Node in plot.stations.values():
			if node is CraftingStation and node.ready_slot():
				out.append(node)
	return out


## Con due o più da svuotare la prima riga le svuota tutte (Supplies.collect_all_and_tell); poi una riga per ognuna.
func _station_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ready := _stations()
	if ready.size() > 1:
		out.append({icon = Supplies.ICON, text = "Ritira tutto: %d pezzi pronti" % Supplies.waiting(_player),
				action = func() -> void: Supplies.collect_all_and_tell(_player)})
	for station in ready.slice(0, LINES - out.size()):
		var slot: Inventory.Slot = station.ready_slot()
		out.append({icon = slot.item.icon, text = "%s: %s ×%d" % [station.title, slot.item.display_name, slot.quantity],
				action = station.get_node(^"Sign").hop})
	return out


func _next_steps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if Mending.is_urgent(_player):
		out.append({icon = Mending.ICON, text = "Ripara tutto: %s" % Mending.words(Mending.cost(Mending.due(_player))), action = func() -> void:
			if Mending.mend_all_and_tell(_player):
				_player.sound_at(MEND_SOUND, _player.global_position)})
	var bench := Mending.bench_to_make(_player)
	if bench:
		out.append({icon = bench.result.icon, text = "Roba consumata: serve un\n%s" % bench.result.display_name.to_lower(), action = _open_recipe.bind(bench)})
	var recipe := better_recipe()
	if recipe:
		out.append({icon = recipe.result.icon, text = "Si può creare: %s" % recipe.result.display_name, action = _open_recipe.bind(recipe)})
	if Hearth.can_raise() and Hearth.can_pay(_player):
		out.append({icon = FIRE, text = "Il focolare può salire: %s" % Hearth.next().title, action = func() -> void: owner.open_panel(&"HearthPanel")})
	var missing: Resource = Saga.pinned if Saga.pin_state().get("item") else nearest_missing()
	if missing:
		var state: Dictionary = Saga.state_of(missing)
		out.append({icon = state.icon, text = "%s: ti manca\n%s ×%d%s" % [state.title, state.item.display_name, state.need - state.have,
				" · %s" % state.hint if state.hint else ""], action = _pin.bind(missing)})
	return out


## Fra i pezzi migliori che si sanno già fare e il gradino del focolare, quello a cui manca meno; null = nessuno.
func nearest_missing() -> Resource:
	var wanted: Array[Resource] = []
	wanted.assign(RecipeBook.by_hand().filter(func(recipe: RecipeData) -> bool:
		return _gain(recipe.result) > 0 and owner.get_node(^"%CraftingPanel").why_closed(recipe) == ""))
	if Hearth.can_raise():
		wanted.append(Hearth.next())
	return Saga.nearest(wanted)


## Segnato: da qui il segnalatore conta cosa manca e la mappa del mondo dice dove andare.
func _pin(thing: Resource) -> void:
	Saga.tracker_open = true
	Saga.pin(thing)


func _open_recipe(recipe: RecipeData) -> void:
	var panel: Control = owner.open_panel(&"CraftingPanel")
	await get_tree().process_frame             # il pannello si dispone al fotogramma dopo, e può scegliere lui una ricetta
	panel.open_recipe(recipe)


## La ricetta che dà più Forza di quello che si ha addosso o in mano e che si può fare adesso; null = nessuna.
func better_recipe() -> RecipeData:
	var best: RecipeData = null
	var most := 0
	var crafting: Node = owner.get_node(^"%CraftingPanel")
	for recipe in RecipeBook.by_hand():
		var gain := _gain(recipe.result)
		if gain > most and crafting.why_closed(recipe) == "" and Crafting.check_for(recipe, _player) == Crafting.Check.OK:
			best = recipe
			most = gain
	return best


func _gain(item: ItemData) -> int:
	if Hearth.owned(item, _player) > 0:        # ce l'ha già, addosso o in un baule: basta metterselo
		return 0
	if item.can_wear():
		var worn: ItemData = _player.equipment.get_item(item.slot)
		return item.power - (worn.power if worn else 0)
	if item.can_equip():
		var now: int = _player.held.power if _player.held else 0
		for slot: Inventory.Slot in _player.inventory.slots:
			if slot.item and slot.item.can_equip():
				now = maxi(now, slot.item.power)
		return item.power - now
	return 0


func _seal_count() -> int:
	return Progress.seals.values().reduce(func(sum: int, n: Variant) -> int: return sum + int(n), 0)
