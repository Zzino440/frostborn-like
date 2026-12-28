extends SceneTree
## Prova headless dei salvataggi di prima della progressione (senza `parts`: né livelli, né focolare, né saga) letti dal gioco di
## adesso: niente si perde (zaino, mano, bauli, stazioni che lavoravano), il focolare trova posto senza prendere quello di altri né
## chiudere la porta, il livello è quello della cosa più avanti che il giocatore si era fatto; recinto tutto pavimentato: il
## pavimento sotto il focolare torna in materiali; oggetti e pezzi che il gioco non conosce più: si saltano e il file resta da parte;
## formato 1 (gli oggetti duravano di più): l'usura scende con la durata, una volta sola, e il file di prima resta da parte.
## timeout 90 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_old_save.gd
## Deve dare OLD SAVE ok. Scrive su un file di prova (user://test_old_save/), mai sul salvataggio vero.

const DIR := "user://test_old_save/"
const SAVE := DIR + "character.json"
const RES := "res://data/items/resources/res_%s.tres"
const TOOL := "res://data/items/tools/tool_%s.tres"
const WAR_AXE := "res://data/items/weapons/weapon_axe_war.tres"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _save: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_save = root.get_node("SaveGame")
	_save.path = SAVE
	_save.enabled = true
	await _veteran()
	await _full_plot()
	await _unknown()
	await _red_seals()
	print("OLD SAVE ok" if _fails == 0 else "OLD SAVE: %d errori" % _fails)
	quit(1 if _fails else 0)


## Casa 2×2 con la porta a sud, due bauli, le quattro stazioni (la fucina proprio dove oggi nasce il focolare), attrezzi di ferro.
func _veteran() -> void:
	var pieces := _house()
	pieces.append(_chest([5, 7], [[RES % "wood_base", 20], [RES % "ingot_iron_base", 7], null, [TOOL % "axe_base", 1, 90]]))
	pieces.append(_chest([6, 7], [[RES % "cloth_base", 5], [RES % "nail_iron_base", 20]]))
	pieces.append({"piece": "build_workbench", "cell": [2, 9], "data": {"turn": 1}})
	pieces.append({"piece": "build_forge", "cell": [7, 9], "data": {"turn": 0, "fuel": [RES % "wood_base", 20],
			"material": [RES % "ore_iron_base", 12], "started_at": Time.get_unix_time_from_system(), "items": [null]}})
	pieces.append({"piece": "build_tannery", "cell": [9, 10], "data": {"turn": 0}})
	pieces.append({"piece": "build_loom", "cell": [9, 8], "data": {"turn": 0}})
	await _open(pieces, [[TOOL % "pickaxe_iron", 1, 390.0], null, [RES % "berry_base", 17]], {}, {"held_wear": 580.0,
			"worn": {"CHEST": "res://data/items/wear/wear_coat_hunter.tres"}, "worn_wear": {"CHEST": 35.0}})
	var plot: Node = _main.map.get_node("BasePlot")
	_check(_player.inventory.get_item_count(load(RES % "berry_base")) == 17 and _player.held == load(WAR_AXE), "zaino e arma in mano ci sono")
	_check(plot.chests.size() == 2 and plot.stations.size() == 4 and plot.floors.size() == 4 and plot.walls.size() == 8, "tutti i pezzi al loro posto")
	_check(_in_chests(plot, load(RES % "ingot_iron_base")) == 7 and _in_chests(plot, load(TOOL % "axe_base")) == 1 and _in_chests(plot, load(RES % "cloth_base")) == 5, "bauli intatti")
	_used_things(plot, "roba quasi rotta quando durava di più: regge ancora")
	_check(JSON.parse_string(FileAccess.get_file_as_string(DIR + "character.v1.json")).version == 1.0, "il file di prima è tenuto da parte")
	var forge: Node = plot.stations[Vector3i(7, 9, 3)]
	_check(forge.material.quantity == 12 and forge.fuel_slot.quantity == 20 and forge.is_working(), "la fucina lavora ancora")
	var cell: Vector2i = plot.hearth_cell
	_check(plot.object_on(cell) == null and not plot.floors.has(cell) and cell != Vector2i(5, 9), "focolare su una casella libera, non davanti alla porta %s" % cell)
	_check(root.get_node("Hearth").level == 4, "focolare 4: il telaio c'era già (%d)" % root.get_node("Hearth").level)
	_check(root.get_node("Progress").level == load("res://data/recipes/recipe_build_loom.tres").level, "livello %d: quello del telaio" % root.get_node("Progress").level)
	_check(root.get_node("Saga").current() != null and root.get_node("Saga").current().chapter > 0, "la saga salta il risveglio")
	# Riaprendo, il livello è quello salvato: non si riconta.
	root.get_node("Progress").add(50)
	await _reopen()
	_check(root.get_node("Progress").level == 12 and root.get_node("Progress").fame == 50 and _main.map.get_node("BasePlot").hearth_cell == cell, "riaperta: livello e focolare di prima")
	_used_things(_main.map.get_node("BasePlot"), "e l'usura non scende due volte")


## Ascia da guerra 580, piccone 390, accetta nel baule 90, casacca 35: il 40% di allora.
func _used_things(plot: Node, what: String) -> void:
	var axe: Array = plot.chests.values().map(func(chest: Node) -> Array: return chest.get_node("Loot").inventory.slots.filter(
			func(slot: RefCounted) -> bool: return slot.item == load(TOOL % "axe_base"))).filter(func(found: Array) -> bool: return not found.is_empty())
	var wear := [_player.held_wear, _player.inventory.slots[0].wear, axe[0][0].wear, _player.equipment.wear[1]]
	_check(wear == [232.0, 156.0, 36.0, 14.0] and _player.held.durability > 232 and _player.inventory.slots[0].item.durability > 156, "%s %s" % [what, wear])


## Pavimento ovunque e bauli attorno al posto del focolare: nessun baule si tocca, il pavimento tolto torna in materiali.
func _full_plot() -> void:
	var pieces := []
	for x in 12:
		for z in 12:
			pieces.append({"piece": "build_floor_wood", "cell": [x, z], "data": {}})
	for at in [[7, 9], [7, 10], [8, 9]]:
		pieces.append(_chest(at, [[RES % "plank_base", 20]]))
	await _open(pieces, [null, null, null])
	var plot: Node = _main.map.get_node("BasePlot")
	_check(plot.chests.size() == 3 and _in_chests(plot, load(RES % "plank_base")) == 60, "recinto pieno: i bauli restano tutti")
	_check(plot.floors.size() == 143 and not plot.floors.has(plot.hearth_cell), "il focolare prende il posto di un pavimento")
	var floor_cost: Dictionary = load("res://data/build/build_floor_wood.tres").cost
	_check(floor_cost.keys().all(func(item: Resource) -> bool: return _player.inventory.get_item_count(item) == floor_cost[item]), "e i suoi materiali sono nello zaino")
	_check(root.get_node("Progress").level == 1, "senza stazioni né ferro: livello 1")


## Oggetto e pezzo che non esistono più: il resto si legge, il file di prima resta da parte.
func _unknown() -> void:
	var pieces := _house()
	pieces.append(_chest([5, 7], [["res://data/items/resources/res_non_esiste.tres", 9], [RES % "wood_base", 20]]))
	pieces.append({"piece": "build_non_esiste", "cell": [1, 1], "data": {}})
	await _open(pieces, [[RES % "berry_base", 3], null])
	var plot: Node = _main.map.get_node("BasePlot")
	_check(_in_chests(plot, load(RES % "wood_base")) == 20 and _player.inventory.get_item_count(load(RES % "berry_base")) == 3, "oggetto sconosciuto in un baule: il resto c'è")
	_check(Array(DirAccess.get_files_at(DIR)).any(func(f: String) -> bool: return f.begins_with("character.2")), "e il file di prima è tenuto da parte")


## Chi aveva già tre sigilli rossi quando il gioco non segnava ancora da quale terra venivano: il Tumulo del Gelo si apre come allora.
func _red_seals() -> void:
	await _open([], [null], {"progress": {"level": 21, "kings": ["enemy_king_hunter", "enemy_king_smith"], "seals": {"3": 3}, "firsts": ["ring:3"]}})
	var progress: Node = root.get_node("Progress")
	var frost: Resource = load("res://data/places/place_barrow_frost.tres")
	_check(progress.can_open(frost), "tre sigilli rossi di prima: la porta si apre")
	await _reopen()
	_check(progress.can_open(frost) and progress.firsts.has("seal:place_iron_peaks"), "e da qui in poi si segna da dove vengono")


# --- aiuti ----------------------------------------------------------------

func _house() -> Array:
	var out := []
	for at in [[5, 7], [6, 7], [5, 8], [6, 8]]:
		out.append({"piece": "build_floor_wood", "cell": at, "data": {}})
	for wall in [["wall", 5, 7, "N"], ["wall", 6, 7, "N"], ["wall_door", 5, 9, "N"], ["wall", 6, 9, "N"], ["wall", 5, 7, "W"], ["wall", 5, 8, "W"],
			["wall_window", 7, 7, "W"], ["wall", 7, 8, "W"]]:
		out.append({"piece": "build_%s_wood" % wall[0], "cell": [wall[1], wall[2]], "edge": wall[3], "data": {}})
	return out


func _chest(at: Array, items: Array) -> Dictionary:
	return {"piece": "build_chest_wood", "cell": at, "data": {"turn": 0, "items": items}}


func _in_chests(plot: Node, item: Resource) -> int:
	var total := 0
	for chest: Node in plot.chests.values():
		total += chest.get_node("Loot").inventory.get_item_count(item)
	return total


func _open(pieces: Array, bag: Array, parts := {}, person := {}) -> void:
	if _main:
		_main.queue_free()
		await process_frame
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "player": {"inventory": bag, "inventory_size": 15, "worn": {}, "held": WAR_AXE,
			"pos": [-2.0, 4.0], "place": "res://data/places/place_base.tres"}.merged(person, true), "base": {"pieces": pieces}, "world": {}}.merged({"parts": parts} if parts else {})))
	file.close()
	await _start()


func _reopen() -> void:
	_save.save()
	_main.queue_free()
	await process_frame
	await _start()


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null or not is_instance_valid(current_scene) or current_scene.is_queued_for_deletion():
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	await process_frame
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	for i in 10:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
