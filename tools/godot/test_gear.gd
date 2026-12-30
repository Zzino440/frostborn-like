extends SceneTree
## Prova headless dell'equipaggiamento (docs/balance.md → «Quattro gradi di equipaggiamento», docs/ui.md → «Crafting»): Forza e
## statistiche dei quattro gradi, ricette chiuse dal livello o dalla stazione, miglioramento che prende il pezzo vecchio da
## addosso, dalla mano o dallo zaino, materiali dei bauli della base, «Nuova» e «Segna», materiali tutti con descrizione,
## posto e icona loro, attrezzi migliori più veloci.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_gear.gd
## Esce con 0 se tutto passa (riga finale `GEAR ok`), 1 altrimenti.

## Niente nomi di classe che usano gli autoload: con --script si compilano prima.
const SAVE := "user://test_gear/character.json"
const PIECES := ["helmet", "coat", "bracers", "trousers", "boots"]
const TIERS := {
	"hunter": [20, ["spear_bone"]],
	"studded": [40, ["sword_steel", "seax_iron", "axe_war"]],
	"explorer": [60, ["sword_raven", "bow_raven"]],
	"wolf": [80, ["hammer_smith", "staff_cinder"]],
}
const STOUT := {bulwark = 16.0 / 12.0, raven = 22.0 / 16.0, jarl = 28.0 / 20.0}   ## difesa del guerriero, su quella del cacciatore dello stesso grado
const SPOT_CHEST := 2

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _panel: Control
var _progress: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_progress = root.get_node("Progress")
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	var hud: Node = _main.get_node("Hud")
	_panel = hud.get_node("%CraftingPanel")

	_data()
	await _locked(hud)
	await _news_and_rows()
	await _upgrades()
	await _chests()
	await _tools()

	_panel.hide()
	save_game.save()
	var file := FileAccess.get_file_as_string(SAVE)
	_check(file.contains("recipe_wear_coat_hunter"), "le ricette già guardate stanno nel salvataggio")
	print("GEAR ok" if _fails == 0 else "GEAR %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## 1. Forza 20/40/60/80 con ogni arma del grado, difesa che cresce, modelli e icone tutti diversi, materiali completi.
func _data() -> void:
	var before := 0.0
	var pictures := {}
	for outfit in TIERS:
		for weapon in TIERS[outfit][1]:
			_wear(outfit, weapon)
			var power: int = _player.power() - _progress.level   # la Forza conta anche il livello di Fama
			_check(power == TIERS[outfit][0], "%s e %s: Forza %d" % [outfit, weapon, power])
		var defense: float = _player.stats.value(0)
		_check(defense > before, "%s: difesa %.1f (prima %.1f)" % [outfit, defense, before])
		before = defense
	var numbers := func() -> Array: return [_player.power()] + StatModifier.Stat.values().map(func(stat: int) -> float: return _player.stats.value(stat))
	for pair: Array in [["studded", "bulwark"], ["explorer", "raven"], ["wolf", "jarl"]]:   # vestiti dello stesso grado: cambia solo il tipo (docs/balance.md → «Armature per tipo»)
		_wear(pair[0], TIERS[pair[0]][1][-1])
		var first: Array = numbers.call()
		first[1 + StatModifier.Stat.WEAPON_DAMAGE] -= 0.05
		first[1 + StatModifier.Stat.DEFENSE] *= STOUT[pair[1]]
		first[1 + StatModifier.Stat.MAX_HEALTH] += 15.0
		first[1 + StatModifier.Stat.MOVE_SPEED] -= 0.06
		_wear(pair[1], TIERS[pair[0]][1][-1])
		var now: Array = numbers.call()
		_check(range(now.size()).all(func(i: int) -> bool: return is_equal_approx(now[i], first[i]) or absf(now[i] - first[i]) < 0.0001),
				"%s: Forza e statistiche di %s, più quelle del suo tipo" % [pair[1], pair[0]])
	for pair: Array in [["studded", "seer"], ["explorer", "stag"], ["wolf", "cinder"]]:   # il mago difende come il cacciatore: al posto del danno recupera prima urli e mosse
		_wear(pair[0], TIERS[pair[0]][1][-1])
		var hunter: Array = numbers.call()
		hunter[1 + StatModifier.Stat.WEAPON_DAMAGE] -= 0.05
		hunter[1 + StatModifier.Stat.GALDR_HASTE] += 0.1
		_wear(pair[1], TIERS[pair[0]][1][-1])
		var mage: Array = numbers.call()
		_check(range(mage.size()).all(func(i: int) -> bool: return absf(mage[i] - hunter[i]) < 0.0001), "%s: Forza e statistiche di %s, più quelle del suo tipo" % [pair[1], pair[0]])
	var same := PackedStringArray()
	var bare := PackedStringArray()
	for dir in ["resources", "wear", "weapons", "tools"]:
		for file in ResourceLoader.list_directory("res://data/items/%s/" % dir):
			var item: Resource = load("res://data/items/%s/%s" % [dir, file])
			if pictures.has(item.icon):
				same.append("%s = %s" % [item.id, pictures[item.icon]])
			pictures[item.icon] = item.id
			if item.description == "" or (dir == "resources" and item.found == "" and _recipes_of(item).is_empty()):
				bare.append(item.id)
	_check(same.is_empty(), "ogni oggetto ha la sua icona (%s)" % [same])
	_check(bare.is_empty(), "ogni oggetto ha descrizione e un posto dove trovarlo (%s)" % [bare])
	var unused := PackedStringArray()
	for file in ResourceLoader.list_directory("res://data/items/resources/"):
		var item: Resource = load("res://data/items/resources/" + file)
		if _uses(item) < 1 and item.id != &"res_meat_wolf":   # la carne va al paiolo: ricette della cucina
			unused.append(item.id)
	for file in ResourceLoader.list_directory("res://data/plants/"):   # i semi vanno nell'orto
		unused.erase(load("res://data/plants/" + file).seed_item.id)
	_check(unused.is_empty(), "ogni materiale serve a qualcosa (%s)" % [unused])


## 2. Una ricetta sopra il livello si vede ma non si crea; al livello giusto è «Nuova», si crea e si indossa da sola.
func _locked(hud: Node) -> void:
	var coat := _recipe("wear_coat_hunter")
	_wear("", "")
	_bag(coat.ingredients)
	_level(1)
	hud._open_crafting()
	await _frames(2)
	await _panel.open_recipe(coat)
	_check(coat in _panel._shown and _panel.why_closed(coat) == "Livello 5", "casacca al livello 1: si vede, chiusa («%s»)" % _panel.why_closed(coat))
	_check(_panel.get_node("%Craft").disabled, "pulsante spento")
	_panel._on_craft()
	_check(_panel._crafting == null and _player.inventory.get_item_count(coat.result) == 0, "chiusa: non si crea nemmeno coi materiali")
	_check(_panel._of_category(coat.category).find(coat) > 0 and _panel.why_closed(_recipe("wear_coat_wolf")) == "Livello 22",
			"le chiuse stanno in fondo alla loro sezione, dalla più vicina")
	_level(5)
	await _frames(2)
	_check(_panel.why_closed(coat) == "" and _panel._is_new(coat), "livello 5: aperta e nuova")
	await _panel.open_recipe(coat)
	_check(not _panel._is_new(coat), "guardata: non è più nuova")
	_panel._on_pin()
	_check(root.get_node("Saga").pinned == coat, "Segna: la ricetta è fra gli obiettivi")
	await _craft(coat)
	_check(_player.equipment.get_item(coat.result.slot) == coat.result, "casacca fatta: addosso, il posto era vuoto")
	_check(root.get_node("Saga").pinned == null, "fatta: non è più segnata")
	_level(24)
	_check(_panel.why_closed(_recipe("wear_coat_wolf")) == "Serve la pietra delle rune", "col livello ma senza stazione: «Serve la pietra delle rune»")


## 2b. Un pezzo più debole di quello addosso non è «Nuova»; quattro funi con un ordine solo; un tocco sulla barra ferma dopo
## quella in corso; «Torna a: …» dopo un ingrediente toccato.
func _news_and_rows() -> void:
	var hat := _recipe("wear_helmet_hunter")
	_level(5)
	_panel._seen.erase(_panel._key(hat))
	_wear("", "")
	_check(_panel._is_new(hat), "a testa nuda il berretto da cacciatore è «Nuova»")
	_wear("studded", "sword_steel")
	_check(not _panel._is_new(hat) and not _panel._is_new(_recipe("weapon_spear_bone")), "con l'elmo borchiato e la spada, berretto e lancia d'osso no")
	_wear("", "")
	var told := [-1]
	var hear := func(count: int) -> void: told[0] = count
	_panel.news_changed.connect(hear)
	_bag({load("res://data/items/wear/wear_helmet_studded.tres"): 1})
	_check(not _panel._is_new(hat) and told[0] == _panel._news(), "elmo più forte nello zaino: il numero sul pulsante si aggiorna subito")
	_panel.news_changed.disconnect(hear)

	var rope := _recipe("res_rope_base")
	var fiber: Resource = load("res://data/items/resources/res_fiber_base.tres")
	var each: int = rope.ingredients[fiber]
	_bag({fiber: each * 4 + 1})
	await _panel.open_recipe(rope)
	_check(_panel.get_node("%Amount").visible, "fune: ci sono − e +")
	for i in 6:
		_panel._change_amount(1)
	_check(_panel._amount == 4 and _panel.get_node("%More").disabled, "al massimo 4, quante ne danno le fibre")
	await _craft(rope)
	_check(_count(rope.result) == 4 and _count(fiber) == 1 and _panel._amount == 1, "4 funi con un ordine solo")

	_bag({fiber: each * 4})
	await _frames(1)
	for i in 3:
		_panel._change_amount(1)
	_panel._on_craft()
	while _count(rope.result) < 1:
		await process_frame
	_check(_count(fiber) == each * 3, "le fibre se ne vanno una fune alla volta")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	_panel._on_bar_input(tap)
	while _panel._crafting:
		await process_frame
	_check(_count(rope.result) == 2 and _count(fiber) == each * 2, "fermata a metà: due funi, il resto delle fibre c'è ancora")

	_bag({fiber: each * 4})
	await _frames(1)
	_panel._change_amount(1)
	_panel._on_craft()
	_level(9)   # un livello salito a metà della fila
	while _panel._crafting:
		await process_frame
	_check(_panel._drawn == str([_panel._category, _panel.recipes.map(_panel.why_closed)]), "livello salito a metà: a fila finita l'elenco è rifatto")
	_level(5)

	_bag({fiber: each * 4})
	await _frames(1)
	_panel._change_amount(1)
	_panel._on_craft()
	while _count(rope.result) < 1:
		await process_frame
	for slot in _player.inventory.slots.size():   # lo zaino si riempie mentre la seconda è in corso
		if _player.inventory.slots[slot].item == null or _player.inventory.slots[slot].item == rope.result:
			_player.inventory.slots[slot].item = load("res://data/items/tools/tool_axe_base.tres")
			_player.inventory.slots[slot].quantity = 1
	while _panel._crafting:
		await process_frame
	_check(_count(fiber) == each * 3 and _count(rope.result) == 0, "zaino pieno a metà: si ferma e le fibre restano")

	_bag({})
	var user: Resource = null
	for recipe in _panel.recipes:
		if recipe.ingredients.has(rope.result) and _panel.why_closed(recipe) == "":
			user = recipe
	await _panel.open_recipe(user)
	_check(not _panel.get_node("%TrailBack").visible, "scelta dalla griglia: niente «Torna a»")
	_panel._ask(rope.result)
	await _frames(2)
	_check(_panel._shown[_panel._selected] == rope and _panel.get_node("%TrailBack").text == "Torna a: " + user.result.display_name, _panel.get_node("%TrailBack").text)
	var tab: int = _panel._category
	_panel._on_tab(0 if tab != 0 else 1)
	_check(not _panel.get_node("%TrailBack").visible, "cambiata linguetta: «Torna a» sparisce")
	_panel._on_tab(tab)
	await _panel.open_recipe(user)
	_panel._ask(rope.result)
	await _frames(2)
	_panel.get_node("%TrailBack").pressed.emit()
	await _frames(2)
	_check(_panel._shown[_panel._selected] == user and not _panel.get_node("%TrailBack").visible, "un passo indietro")
	_level(24)


func _count(item: Resource) -> int:
	return _player.inventory.get_item_count(item)


## 3. Il pezzo vecchio diventa quello nuovo dov'è: addosso, in mano, nello zaino.
func _upgrades() -> void:
	var crafting: GDScript = load("res://game/systems/crafting/crafting.gd")
	_wear("hunter", "spear_base")
	var bracers := _recipe("wear_bracers_studded")
	var old: Resource = load("res://data/items/wear/wear_bracers_hunter.tres")
	var rest: Dictionary = bracers.ingredients.duplicate()
	rest.erase(old)
	_bag(rest)
	root.get_node("Saga").pin(bracers)
	_check(root.get_node("Saga").pin_state().item == null, "segnati: i guanti addosso contano, non manca niente")
	root.get_node("Saga").pin(null)
	_check(crafting.craft_for(bracers, _player), "guanti borchiati: si fanno col paio che si ha addosso")
	_check(_player.equipment.get_item(old.slot) == bracers.result and _player.inventory.get_item_count(old) == 0 and _used() == 0,
			"il paio vecchio è diventato quello nuovo, materiali finiti")
	var spear := _recipe("weapon_spear_bone")
	rest = spear.ingredients.duplicate()
	rest.erase(load("res://data/items/weapons/weapon_spear_base.tres"))
	_bag(rest)
	_check(crafting.craft_for(spear, _player) and _player.held == spear.result and _used() == 0, "lancia d'osso: quella in mano diventa quella nuova")
	_bag(bracers.ingredients)
	_wear("hunter", "spear_bone")
	_check(crafting.craft_for(bracers, _player) and _player.equipment.get_item(old.slot) == old
			and _player.inventory.get_item_count(bracers.result) == 1, "con un altro paio nello zaino si usa quello, addosso resta il suo")
	_check(not crafting.craft_for(bracers, _player), "senza materiali non si fa")
	_wear("", "")
	_bag(rest)
	_check(crafting.check_for(spear, _player) == 1, "senza la lancia vecchia manca un ingrediente")


## 4. Dentro il recinto contano i bauli: si prende prima dallo zaino, poi da lì. Fuori no. La stazione nuova apre ricette.
func _chests() -> void:
	var crafting: GDScript = load("res://game/systems/crafting/crafting.gd")
	var plot: Node3D = _main.map.get_node("BasePlot")
	var chest_piece: Resource = load("res://data/build/build_chest_wood.tres")
	var spot := Vector3i(2, 2, SPOT_CHEST)
	plot.place(load("res://data/build/build_floor_wood.tres"), Vector2i(2, 2))
	plot.place(chest_piece, spot)
	var chest: Node3D = plot.node_at(spot)
	var loot: Node = chest.get_node("Loot")
	for slot in loot.inventory.slots.size():
		loot.inventory.slots[slot].item = null
		loot.inventory.slots[slot].quantity = 0
	var pick := _recipe("tool_pickaxe_base")
	var wood: Resource = load("res://data/items/resources/res_wood_base.tres")
	var stone: Resource = load("res://data/items/resources/res_stone_base.tres")
	loot.inventory.add_item(wood, 10)
	loot.inventory.add_item(stone, 10)
	_bag({wood: 1})
	_place(chest.global_position + Vector3(0.0, 0.0, 1.2))
	await _frames(5)
	_check(crafting.check_for(pick, _player) == 0, "nella base: i materiali del baule bastano")
	_check(crafting.craft_for(pick, _player) and _player.inventory.get_item_count(pick.result) == 1 and _player.inventory.get_item_count(wood) == 0
			and loot.inventory.get_item_count(wood) == 10 - (pick.ingredients[wood] - 1)
			and loot.inventory.get_item_count(stone) == 10 - pick.ingredients[stone], "piccone: prima lo zaino, poi il baule")
	_bag({})
	_place(plot.global_position + Vector3(26.0, 0.0, 0.0))
	await _frames(5)
	_check(crafting.check_for(pick, _player) == 1, "fuori dal recinto i bauli non contano")
	var forge: Resource = load("res://data/build/build_forge.tres")
	var news := [_panel._news()]
	_panel.news_changed.connect(func(count: int) -> void: news.append(count))
	plot.place(load("res://data/build/build_floor_wood.tres"), Vector2i(4, 2))
	plot.place(forge, Vector3i(4, 2, SPOT_CHEST))
	GameEvents.built.emit(forge)
	await _frames(2)
	_check(news[-1] > news[0], "costruita la fucina: le ricette nuove sul pulsante passano da %d a %d" % [news[0], news[-1]])


## 5. Un attrezzo migliore di quello che serve ci mette meno gesti e dà lo stesso materiale.
func _tools() -> void:
	var gestures := {}
	for tool in ["base", "iron", "hard"]:
		var item: Resource = load("res://data/items/tools/tool_axe_%s.tres" % tool)
		var pine: Node3D = load("res://game/world/tree_pine/tree_pine.tscn").instantiate()
		_main.map.add_child(pine)
		pine.global_position = _player.global_position + Vector3(3.0, 0.0, 0.0)
		var wood: Resource = pine.drop
		_bag({item: 1})
		var full: int = pine.hits * pine.drop_per_hit
		var count := 0
		while is_instance_valid(pine) and not pine.is_queued_for_deletion() and count < 10:
			_player._use_tool(pine, item)
			count += 1
		gestures[tool] = count
		_check(_player.inventory.get_item_count(wood) >= full, "accetta %s: %d gesti, %d legni" % [tool, count, _player.inventory.get_item_count(wood)])
		await _frames(1)
	_check(gestures.base == 4 and gestures.iron == 3 and gestures.hard == 2, "pino da 4: pietra 4 gesti, ferro 3, rinforzata 2")


# --- aiuti ----------------------------------------------------------------

func _recipe(name: String) -> Resource:
	return load("res://data/recipes/recipe_%s.tres" % name)


func _recipes_of(item: Resource) -> Array:
	return load("res://game/systems/crafting/recipe_book.gd").making(item)


## Ricette e pezzi della Costruzione che lo chiedono.
func _uses(item: Resource) -> int:
	var count := 0
	for file in ResourceLoader.list_directory("res://data/recipes/"):
		count += int(load("res://data/recipes/" + file).ingredients.has(item))
	for file in ResourceLoader.list_directory("res://data/build/"):
		count += int(load("res://data/build/" + file).cost.has(item))
	return count


func _wear(outfit: String, weapon: String) -> void:
	var worn := {}
	if outfit != "":
		for piece in PIECES:
			var item: Resource = load("res://data/items/wear/wear_%s_%s.tres" % [piece, outfit])
			worn[item.slot] = item
	for slot in 5:   # spogliato: restore cambia solo i posti che riceve
		if not worn.has(slot):
			worn[slot] = null
	_player.restore(worn, load("res://data/items/weapons/weapon_%s.tres" % weapon) if weapon != "" else null, 0.0)


func _bag(items: Dictionary) -> void:
	_player.inventory.clear()
	for item in items:
		_player.inventory.add_item(item, items[item])


func _used() -> int:
	return _player.inventory.slots.reduce(func(n: int, slot: Object) -> int: return n + int(slot.item != null), 0)


func _level(level: int) -> void:
	_progress.level = level
	_progress.changed.emit()


func _craft(recipe: Resource) -> void:
	_panel._on_craft()
	var left := 1200
	while _panel._crafting and left > 0:
		left -= 1
		await process_frame
	_check(left > 0, "%s: barra finita" % recipe.result.display_name)


func _place(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok" if ok else "NO", what])
	if not ok:
		_fails += 1
