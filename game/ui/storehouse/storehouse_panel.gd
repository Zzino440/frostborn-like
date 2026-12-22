extends ScreenPanel
## Schermata Magazzino (docs/ui.md → «Magazzino»): tutto quello che c'è nei bauli della base, sommato per oggetto e diviso per
## tipo (Supplies.Type). Un tocco sceglie, la scheda a destra dice cos'è e quanti ce ne sono e lo rimanda nello zaino, una pila
## o tutto; doppio tocco = una pila. «Deposita» manda ai bauli le risorse dello zaino. In alto «Ritira tutto» e «Rimetti al lavoro» per le stazioni.
## Si apre solo da casa, dallo Zaino o
## dall'icona dell'HUD (storehouse_button.gd). I bauli restano oggetti veri: posti e limite sono i loro.

const TILE := 98.0                      ## sette per riga a 1280, con la barra di scorrimento accanto
const DOUBLE_TAP := 0.4
const MANY := 2                         ## stazioni da cui i due pulsanti in alto servono a qualcosa
const NO_CHEST := "Nessun baule nella base.\nCreane uno dal Crafting e mettilo su un pavimento con Costruisci: quello che ci metti si vede qui."
const EMPTY := "I bauli sono vuoti.\n«Deposita» manda qui le risorse che hai nello zaino."
const AWAY := "Il magazzino è a casa: si apre dentro il recinto."

## Suono di posa per famiglia di oggetto, come lo Zaino e il Baule.
@export var place_sounds: Dictionary[ItemData.Sound, AudioStream] = {}
@export var reject_sound: AudioStream

var _items: Array[ItemData] = []       ## cosa si vede, nell'ordine delle caselle
var _slots: Array[ItemSlot] = []
var _selected: ItemData
var _selected_at := -1.0


func _ready() -> void:
	super()
	%Pile.pressed.connect(func() -> void: _take(_selected.max_stack))
	%All.pressed.connect(func() -> void: _take(int(Supplies.stored(_player).get(_selected, 0))))
	%Stash.pressed.connect(stash)
	%Collect.pressed.connect(_collect)
	%Restart.pressed.connect(_restart)
	var tick := Timer.new()                # le stazioni finiscono anche mentre si guarda
	tick.autostart = true
	tick.timeout.connect(func() -> void:
		if is_visible_in_tree():
			_show_work())
	add_child(tick)


func _bound() -> void:
	_player.inventory.changed.connect(refresh)


func _refresh() -> void:
	var here := Supplies.stored(_player)
	var room := Supplies.room(_player)
	%Room.visible = room.y > 0
	%Room.text = "%d / %d posti" % [room.x, room.y]
	%Room.add_theme_color_override(&"font_color", Color("e0705a") if room.x == room.y else Color("c9d2d8"))
	_show_items(here)
	_show_work()
	%Empty.visible = here.is_empty()
	%Scroll.visible = not here.is_empty()
	%Empty.text = AWAY if not Supplies.at_home(_player) else NO_CHEST if room.y == 0 else EMPTY
	_show_card(here)
	var slots: Array = _player.inventory.slots
	%Bag.text = "Nello zaino %d / %d slot" % [slots.reduce(func(n: int, s: Inventory.Slot) -> int: return n + int(not s.is_empty()), 0), slots.size()]
	var to_go := Supplies.to_stash(_player)
	%Stash.disabled = to_go == 0 or room.y == 0
	%Stash.text = "Deposita %d %s" % [to_go, "risorsa" if to_go == 1 else "risorse"] if to_go > 0 else "Deposita le risorse"


## Una sezione per tipo; se gli oggetti sono gli stessi di prima si riscrivono solo le quantità (il dito può essere su una casella).
func _show_items(here: Dictionary[ItemData, int]) -> void:
	var types := Supplies.by_type(here)
	var items: Array[ItemData] = []
	for type: Supplies.Type in types:
		items.append_array(types[type])
	if _selected not in items:
		_selected = items[0] if items else null
	if items != _items:
		_items = items
		_slots.clear()
		for child in %Sections.get_children():
			%Sections.remove_child(child)
			child.queue_free()
		for type: Supplies.Type in types:
			if types[type]:
				_add_section(Supplies.TYPE_NAMES[type], types[type])
	for i in _items.size():
		_slots[i].show_item(_items[i], here[_items[i]], _items[i] == _selected, _best(_items[i]))


func _add_section(title: String, items: Array) -> void:
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"SectionLabel"
	%Sections.add_child(label)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	%Sections.add_child(grid)
	for item: ItemData in items:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(TILE, TILE)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS   # il dito che trascina fa scorrere l'elenco
		slot.pressed.connect(_tap.bind(item))
		grid.add_child(slot)
		_slots.append(slot)


## Il filo dell'usura: di più pezzi uguali si vede il più intero, che è quello che si prende per primo.
func _best(item: ItemData) -> float:
	var best := 0.0
	if not item.wears_out():
		return 1.0
	for loot in Supplies.chests(_player):
		for slot in loot.inventory.slots:
			if slot.item == item:
				best = maxf(best, slot.condition())
	return best


func _show_card(here: Dictionary[ItemData, int]) -> void:
	%Card.visible = _selected != null
	%CardSpace.visible = _selected == null
	if not _selected:
		return
	var count: int = here[_selected]
	var carried: int = _player.inventory.get_item_count(_selected)
	%Icon.texture = _selected.icon
	%ItemName.text = _selected.display_name
	%Counts.text = "%d nei bauli%s" % [count, "  ·  %d addosso" % carried if carried else ""]
	%Description.text = _selected.description
	%Pile.visible = count > _selected.max_stack
	%Pile.text = "Prendi una pila (%d)" % _selected.max_stack if _selected.max_stack > 1 else "Prendi uno"
	%All.text = "Prendi" if count == 1 else "Prendi tutto (%d)" % count


## Primo tocco: sceglie; secondo entro DOUBLE_TAP: ne prende una pila.
func _tap(item: ItemData) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if item == _selected and now - _selected_at <= DOUBLE_TAP:
		_selected_at = -1.0
		_take(item.max_stack)
		return
	_selected = item
	_selected_at = now
	refresh()


func _take(quantity: int) -> void:
	var item := _selected
	if not item:
		return
	var asked := mini(quantity, int(Supplies.stored(_player).get(item, 0)))
	var taken := Supplies.fetch(item, quantity, _player)
	_play(place_sounds.get(item.sound_family()) if taken > 0 else reject_sound)
	if taken < asked:
		GameEvents.notice.emit(item.icon, "Zaino pieno", "%d %s nei bauli" % [asked - taken, "resta" if asked - taken == 1 else "restano"])
	refresh()


func stash() -> void:
	_play(place_sounds.get(ItemData.Sound.MATERIAL) if Supplies.stash_and_tell(_player) > 0 else reject_sound)
	refresh()


## Le stazioni si guardano da qui: quello che è pronto e quelle ferme che possono riprendere. Con una stazione sola si va da lei.
func _show_work() -> void:
	var many := Supplies.stations(_player).size() >= MANY
	var ready := Supplies.waiting(_player) if many else 0
	var idle := Supplies.to_restart(_player) if many else 0
	%Collect.visible = ready > 0
	%Collect.text = "Ritira tutto (%d)" % ready
	%Restart.visible = idle > 0
	%Restart.text = "Rimetti al lavoro (%d)" % idle


func _collect() -> void:
	_play(place_sounds.get(ItemData.Sound.MATERIAL) if Supplies.collect_all_and_tell(_player) > 0 else reject_sound)
	refresh()


func _restart() -> void:
	var done := Supplies.restart_all(_player)
	_play(place_sounds.get(ItemData.Sound.TOOL) if done > 0 else reject_sound)
	if done > 0:
		GameEvents.notice.emit(Supplies.ICON, "Al lavoro", "Una stazione è ripartita" if done == 1 else "%d stazioni sono ripartite" % done)
	refresh()


func _play(stream: AudioStream) -> void:
	if stream:
		%ItemSound.stream = stream
		%ItemSound.play()
