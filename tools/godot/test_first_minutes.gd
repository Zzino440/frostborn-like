extends SceneTree
## Prova headless dei primi minuti (docs/progression.md → «Tabella di marcia»): un giocatore finto che cammina con gli
## stessi comandi, raccoglie rami e sassi, accende il focolare (entro 90 s di gioco) e si fa accetta, piccone e lancia
## (entro 4 minuti, coi tempi dei menu). Dice anche quanto ci mette. File temporaneo (user://test_first_minutes/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_first_minutes.gd
## Esce con 0 se tutto passa (riga finale `FIRST MINUTES ok`), 1 altrimenti.

const SAVE := "user://test_first_minutes/character.json"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")
const MENU := 4.0                        ## secondi per aprire un menu, leggere e toccare
const LOOK := 1.0                        ## secondi per guardarsi attorno prima di ogni cosa da raccogliere
const FIRE_WITHIN := 90.0
const TOOLS_WITHIN := 240.0

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _time := 0.0                         ## secondi di gioco dal risveglio


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	var hearth: Node = root.get_node("Hearth")

	# 1. Rami e sassi, poi il fuoco
	await _gather(WOOD, 6)
	await _gather(STONE, 4)
	print("     raccolti 6 rami e 4 sassi a %.0f s" % _time)
	await _walk_to(get_first_node_in_group(&"hearth").global_position, 1.5)
	await _wait(MENU)
	_check(hearth.pay_and_raise(_player), "il focolare si accende con quello che si è raccolto")
	_check(_time <= FIRE_WITHIN, "focolare acceso a %.0f s (entro %.0f)" % [_time, FIRE_WITHIN])

	# 2. Accetta, poi piccone, poi lancia: con quello che c'è a terra e con gli alberi
	for id in ["tool_axe_base", "tool_pickaxe_base", "weapon_spear_base"]:
		var recipe: Resource = load("res://data/recipes/recipe_%s.tres" % id)
		await _gather(WOOD, recipe.ingredients[WOOD])
		await _gather(STONE, recipe.ingredients[STONE])
		await _wait(MENU + recipe.craft_time)
		_check(load("res://game/systems/crafting/crafting.gd").craft(recipe, _player.inventory), "%s a %.0f s" % [recipe.result.display_name, _time])
	_check(_time <= TOOLS_WITHIN, "i tre attrezzi a %.0f s (entro %.0f)" % [_time, TOOLS_WITHIN])

	print("FIRST MINUTES ok" if _fails == 0 else "FIRST MINUTES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Raccoglie finché ce ne sono abbastanza: la cosa più vicina che lo dà e che si può prendere con quello che si ha.
func _gather(item: ItemData, amount: int) -> void:
	var tries := 0
	while _player.inventory.get_item_count(item) < amount and tries < 40:
		tries += 1
		var node := _nearest(item)
		if not node:
			break
		await _wait(LOOK)
		await _walk_to(node.global_position, 1.2)
		var had: int = _player.inventory.get_item_count(item)
		for i in 60 * 12:
			if not is_instance_valid(node) or node.is_queued_for_deletion() or _player.inventory.get_item_count(item) >= amount:
				break
			_player.choose_container(null)
			_player.gathering = true
			_player.gather()
			await _tick()
			if i > 60 * 3 and _player.inventory.get_item_count(item) == had:
				node.set_meta(&"skip", true)   # non ci si arriva: si passa a un altro
				break
		_player.gathering = false
		await _wait(0.2)
	_check(_player.inventory.get_item_count(item) >= amount, "%s: %d" % [item.display_name, _player.inventory.get_item_count(item)])


func _nearest(item: ItemData) -> Node3D:
	var best: Node3D
	var best_d := INF
	for node: Node in _main.map.get_node("Props").find_children("*", "StaticBody3D", true, false):
		if not (&"drop" in node) or node.drop != item or node.is_queued_for_deletion() or node.has_meta(&"skip") or not _player.can_gather(node):
			continue
		var d: float = _flat(node.global_position - _player.global_position).length()
		if d < best_d:
			best_d = d
			best = node
	return best


## Cammina coi comandi veri; se si incastra gira attorno all'ostacolo.
func _walk_to(goal: Vector3, near: float) -> void:
	var stuck := 0.0
	var side := 1.0
	for i in 60 * 25:
		var to := _flat(goal - _player.global_position)
		if to.length() <= near:
			break
		if Vector2(_player.velocity.x, _player.velocity.z).length() < 0.8:
			stuck += 1.0 / 60.0
		var dir := to.normalized()
		if stuck > 0.4:
			dir = dir.rotated(Vector3.UP, side * PI * 0.5)
			if stuck > 1.1:
				stuck = 0.0
				side = -side if randf() < 0.3 else side
			else:
				stuck += 1.0 / 60.0
		_press(dir)
		await _tick()
	_press(Vector3.ZERO)
	await _tick()


func _press(dir: Vector3) -> void:
	for pair: Array in [["move_left", -dir.x], ["move_right", dir.x], ["move_up", -dir.z], ["move_down", dir.z]]:
		if pair[1] > 0.01:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await _tick()


func _tick() -> void:
	await physics_frame
	_time += 1.0 / 60.0


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
