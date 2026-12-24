extends SceneTree
## Prova headless delle vie delle rune (docs/progression.md → «Vie»): i passi si aprono a 3, 5 e 8 rune della stessa famiglia e si
## richiudono rincidendo, ogni effetto è misurato con e senza, la schermata Eroe li mostra, il salvataggio li ritrova.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_ways.gd
## Deve dare `WAYS ok`.

const SAVE := "user://test_ways/character.json"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _progress: Node
var _events: GDScript
var _sword: Resource
var _start_at: Vector3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:   # senza il file si ripartirebbe da una copia
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_progress = root.get_node("Progress")
	_events = load("res://game/systems/events/game_events.gd")
	_sword = load("res://data/items/weapons/weapon_sword_steel.tres")
	root.size = Vector2i(1280, 720)        # senza finestra sarebbe 64×64, e le schede si allungherebbero
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	_start_at = _player.global_position
	get_first_node_in_group(&"base_plot").decor.clear()      # i manichini sono arredi della base
	for foe in get_nodes_in_group(&"targets"):
		foe.queue_free()
	await _frames(3)
	_steps()
	await _tyr()
	await _hagall()
	await _freyr()
	await _screen()
	_saved()
	print("WAYS ok" if _fails == 0 else "WAYS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## I passi: quando si aprono, quando si chiudono, quale via si percorre.
func _steps() -> void:
	_check(_progress.ways().size() == 3, "tre vie, una per famiglia")
	for way in _progress.ways():
		var asked: Array = way.steps.map(func(step: Resource) -> int: return step.runes)
		_check(asked == [3, 5, 8] and way.steps.all(func(step: Resource) -> bool: return step.title != "" and step.text != "" and step.icon != null),
				"%s: passi a 3, 5 e 8 rune, ognuno con nome, testo e icona" % way.title)
	_progress.level = 40
	_progress.carved.clear()
	_progress._recount()
	_check(_progress.way() == null and not _progress.has_step(&"tyr_fury"), "senza rune nessuna via")
	var opened: Array[String] = []
	var told: Array[String] = []
	var on_open := func(step: Resource, _way: Resource) -> void: opened.append(String(step.id))
	var on_told := func(title: String, _text: String) -> void: told.append(title)
	_progress.step_opened.connect(on_open)
	_events.announced.connect(on_told)
	var at: Array[int] = []
	for i in 8:
		var before := opened.size()
		_carve_next(2)
		if opened.size() > before:
			at.append(i + 1)
	_check(at == [3, 5, 8] and opened == ["tyr_fury", "tyr_mark", "tyr_scythe"], "Týr: i passi si aprono alla terza, quinta e ottava runa (%s)" % [at])
	_check(told.size() == 3 and told[0] == "Via di Týr · Furia", "ognuno si annuncia (%s)" % [told])
	_check(_progress.way().id == &"way_tyr", "«Via di Týr» sotto il nome")
	for i in 3:
		_carve_next(0)
	_check(_progress.has_step(&"freyr_hand") and _progress.way().id == &"way_tyr", "un passo anche a Freyr: resta la via con più passi")
	_progress.forget_runes()
	_check(not _progress.has_step(&"tyr_fury") and not _progress.has_step(&"freyr_hand") and _progress.way() == null, "rincidendo i passi si richiudono")
	told.clear()
	for i in 3:
		_carve_next(2)
	_check(_progress.has_step(&"tyr_fury") and told.is_empty(), "si riaprono, ma l'annuncio grande è uno solo")
	_progress.step_opened.disconnect(on_open)
	_events.announced.disconnect(on_told)
	_check(_progress.firsts.has("way:tyr_fury"), "la prima volta resta scritta")


## Furia, Marchio, Falce.
func _tyr() -> void:
	var base: float = _sword.attack.damage * _sword.action.power   # il primo colpo della sua catena
	_walk(2, 2)
	var foe := await _foe("draugr")
	_fell()
	_check(_near(await _blow(foe), base * _runes_only()), "Furia: con due rune niente")
	_walk(2, 3)
	var gains: Array[float] = []
	for i in 6:
		_fell()
		gains.append(snappedf(_player.stats.value(StatModifier.Stat.WEAPON_DAMAGE), 0.01))
	_check(gains == [0.04, 0.08, 0.12, 0.16, 0.2, 0.2], "Furia: +4%% a nemico, fino a +20%% (%s)" % [gains])
	_check(_badge(&"tyr_fury") == "+20%", "Furia: il numero sta sull'icona")
	_player.runes.streak = 0
	_check(_near(await _blow(foe), base * 1.2 * _runes_only()), "Furia: e il colpo fa il 20%% in più")
	await _frames(620)
	_check(not _player.stats.has_buff(&"tyr_fury"), "Furia: dopo 10 s senza abbattere nessuno finisce")
	_fell()
	_check(is_equal_approx(_player.stats.value(StatModifier.Stat.WEAPON_DAMAGE), 0.04), "Furia: e riparte da +4%")
	_player.stats.clear_buffs()

	_walk(2, 4)
	await _dodge_into(foe)
	_check(foe.get_node_or_null("WayMark") == null, "Marchio: con quattro rune la schivata non segna")
	_walk(2, 5)
	var before := _side(foe)
	await _dodge_into(foe)
	_check(foe.get_node_or_null("WayMark") != null, "Marchio: attraversarlo lo segna")
	_check(before != _side(foe), "Marchio: e si passa davvero dall'altra parte")
	_player.runes._dodged = 0.0                  # senza il colpo di Laguz, che qui non è incisa
	_player.runes.streak = 0
	_check(_near(await _blow(foe), base * 1.4 * _runes_only()), "Marchio: il colpo dopo fa il 40% in più")
	_player.runes.streak = 0
	_check(_near(await _blow(foe), base * _runes_only()), "Marchio: poi si spegne")
	await _frames(90)
	_check(_player.runes._crossed.is_empty() and _player.get_collision_exceptions().is_empty(), "Marchio: finita la schivata il nemico torna un ostacolo")
	foe.queue_free()

	for count in [7, 8]:
		_walk(2, count)
		var front := await _foe("draugr")
		var back := await _foe("draugr")
		front.global_position = _player.global_position - _player.visual.global_basis.z * 1.2
		back.global_position = _player.global_position + _player.visual.global_basis.z * 1.5
		for one in [front, back]:
			one.state = 1
			one.health.max_health = 100000.0
			one.health.reset()
		_player.runes.streak = 0
		var behind: Array[bool] = []
		for i in 3:
			var life: float = back.health.health
			_player.runes._since_swing = 0.0
			await _frames(2)
			_player._blow = _sword.action
			_player._melee_hit(_sword)
			behind.append(back.health.health < life)
			Engine.time_scale = 1.0
		_check(behind == ([false, false, count == 8] as Array[bool]), "Falce: con %d rune il terzo colpo %s chi sta dietro" % [count, "prende" if count == 8 else "non prende"])
		front.queue_free()
		back.queue_free()
		await _frames(3)
	_player.held_wear = 0.0


## Scorza, Fiato, Roccia.
func _hagall() -> void:
	var health: Node = _player.health
	_walk(1, 2)
	await _frames(660)
	_check(_near(_hurt(20.0), 20.0), "Scorza: con due rune niente")
	_walk(1, 3)
	_player.stats.clear_buffs()
	await _frames(300)
	_check(_near(_hurt(20.0), 20.0), "Scorza: dopo 5 s non è ancora pronta")
	_player.stats.clear_buffs()                 # Isa, terza runa, indurisce a ogni colpo
	await _frames(620)
	_check(_player.runes.rind >= 1.0, "Scorza: dopo 10 s senza danni è piena")
	_check(_near(_hurt(20.0), 10.0), "Scorza: il primo colpo fa la metà")
	_player.stats.clear_buffs()
	_check(_near(_hurt(20.0), 20.0), "Scorza: il secondo no")
	_player.stats.clear_buffs()

	var song: Resource = _progress.song(&"galdr_shout")
	_walk(1, 4)
	health.health = 50.0
	_player.galdr.sung.emit(song)
	_check(_near(health.health, 50.0), "Fiato: con quattro rune l'urlo non cura")
	_walk(1, 5)
	_player.galdr.sung.emit(song)
	_check(_near(health.health, 58.0), "Fiato: ogni urlo ridà 8 di vita")

	_walk(1, 7)
	_leave()
	_player.runes._stood = true                 # Perthro non c'entra
	health.reset()
	health.health = health.max_health * 0.3
	_hurt(health.max_health * 0.1, false)
	_check(not _player.stats.has_buff(&"galdr_stoneskin"), "Roccia: con sette rune niente")
	_walk(1, 8)
	health.health = health.max_health * 0.5
	_hurt(10.0, false)
	_check(not _player.stats.has_buff(&"galdr_stoneskin"), "Roccia: a metà vita ancora niente")
	health.health = health.max_health * 0.3
	_hurt(health.max_health * 0.1, false)
	_check(health.is_alive() and _player.stats.has_buff(&"galdr_stoneskin"), "Roccia: sotto un quarto di vita la pelle di pietra viene da sola")
	_player.stats.clear_buffs()
	health.health = health.max_health * 0.3
	_hurt(health.max_health * 0.1, false)
	_check(not _player.stats.has_buff(&"galdr_stoneskin"), "Roccia: una volta sola")
	_leave()
	health.health = health.max_health * 0.3
	_hurt(health.max_health * 0.1, false)
	_check(_player.stats.has_buff(&"galdr_stoneskin"), "Roccia: all'uscita dopo di nuovo")
	_player.stats.clear_buffs()
	health.reset()
	await _frames(3)


## Mano larga, Colpo giusto, La terra parla.
func _freyr() -> void:
	var bag: Node = _player.inventory
	var fibre: Resource = load("res://data/items/resources/res_fiber_base.tres")
	for count in [2, 3]:
		_walk(0, count)
		bag.clear()
		var plant: Node = _bush(fibre)
		_player.target = plant
		_player.gather_item(fibre, 1)
		_check(bag.get_item_count(fibre) == count - 1, "Mano larga: con %d rune da una pianta ne vengono %d" % [count, count - 1])
		_player.target = null
		plant.free()
		var chest: Node = load("res://game/world/ruins/ruin_chest.tscn").instantiate()
		_main.map.add_child(chest)
		chest.fill({fibre: 4, _sword: 1})
		chest.get_node("Loot").open()
		_check(chest.get_node("Loot").inventory.get_item_count(fibre) == count + 2 and chest.get_node("Loot").inventory.get_item_count(_sword) == 1,
				"Mano larga: con %d rune il baule ne ha %d, e mai una seconda spada" % [count, count + 2])
		chest.queue_free()

	for count in [4, 5]:
		_walk(0, count)
		_check(_blows_for("res://game/world/tree_pine/tree_pine.tscn", "res://data/items/tools/tool_axe_base.tres") == [8 - count, 4, 4],
				"Colpo giusto: con %d rune un pino cade in %d colpi, con tutta la sua legna" % [count, 8 - count])

	var food_before := _foods()
	_walk(0, 8)
	bag.clear()
	food_before = _foods()
	_leave()
	_check(_foods() == food_before, "La terra parla: chi non ha riposato parte come sempre")
	_home()
	root.get_node("Hearth").rest(_player)
	_leave()
	var seal: Resource = load("res://data/map_icons/map_icon_seal.tres")
	_check(_foods() == food_before + 1, "La terra parla: riposato, un cibo nello zaino")
	_check(seal.always, "e chi porta il sigillo resta sul bordo della minimappa")
	_leave()
	_check(_foods() == food_before + 1 and seal.always, "scendere in un tumulo è la stessa uscita: niente secondo cibo")
	_home()
	_check(not seal.always, "a casa si spegne")
	_walk(0, 4)
	_leave()
	_check(not seal.always and load("res://data/map_icons/map_icon_iron.tres").always, "Ansuz mostra il ferro ma non chi porta il sigillo")
	_home()
	_player.stats.clear_buffs()
	bag.clear()


## La schermata Eroe: tacche, scheda della via, parola sotto il nome, e il passo che si apre incidendo.
func _screen() -> void:
	_walk(2, 2)
	var hud: Node = _main.get_node("Hud")
	var panel: Control = hud.open_panel(&"HeroPanel")
	await _frames(3)
	var tab: Node = panel.get_node("%Runes")
	_check(not panel.get_node("%Way").visible, "Eroe: senza passi nessuna via sotto il nome")
	_check(tab._cards[2]._state.text == "Apre: Furia", "Eroe: la scheda della terza runa dice cosa apre")
	_check(tab._cards[0]._state.text == "Fra 3 rune: Mano larga", "Eroe: e le altre quanto manca (%s)" % tab._cards[0]._state.text)
	tab._carve(_next(2))
	await _frames(2)
	_check(tab._steps[0].is_visible_in_tree() and tab._steps[0]._state.text == "Aperto" and tab._steps[1]._state.text == "Fra 2 rune",
			"Eroe: incisa la terza, si vedono i passi della via")
	_check(panel.get_node("%Way").text == "Via di Týr", "Eroe: «Via di Týr» sotto il nome")
	tab._pick(0, _next(0))
	_check(not tab._steps[0].visible and tab._cards[0].visible, "Eroe: toccando una runa tornano le schede delle rune")
	tab._notches[1].pressed.emit()
	_check(tab._steps[0]._title.text == "Scorza", "Eroe: toccando le tacche di Hagall si vede la sua via")
	var most := 0.0
	for card in tab._steps:
		most = maxf(most, card.get_global_rect().end.y)
	_check(most <= 720.0, "Eroe: le schede stanno nello schermo (%.0f)" % most)
	hud.close_panels()
	await _frames(2)


func _saved() -> void:
	_walk(1, 5)
	_progress.won_runes = 2
	var kept: Dictionary = JSON.parse_string(JSON.stringify(_progress._save()))
	_progress._load({})
	_check(not _progress.has_step(&"hagall_rind") and _progress.won_runes == 0, "partita nuova: nessun passo, nessuna runa in più")
	_progress._load(kept)
	_check(_progress.has_step(&"hagall_breath") and _progress.way().id == &"way_hagall" and _progress.won_runes == 2, "dal salvataggio i passi tornano")
	_progress.level = 5
	_progress.kings.clear()
	_check(_progress.runes_earned() == 4, "le rune delle imprese si sommano a quelle dei livelli")
	_progress._load({})


# --- attrezzi -------------------------------------------------------------

## Incide solo le prime `count` rune di una famiglia, senza effetti estranei alla via quando si può: quelle che cambiano i colpi
## contano in `_runes_only`.
func _walk(aett: int, count: int) -> void:
	_progress.level = 40
	_progress.carved.clear()
	for rune in _progress.runes():
		if rune.aett == aett and _progress.carved.size() < count:
			_progress.carved.append(rune.id)
	_progress._recount()
	_progress.changed.emit()


## Quanto cambiano già da sole le rune incise un colpo a un draugr, primo della serie.
func _runes_only() -> float:
	return (1.2 if _progress.has(&"rune_mannaz") else 1.0) * (1.15 if _progress.has(&"rune_othala") else 1.0)


func _next(aett: int) -> Resource:
	for rune in _progress.choices():
		if rune.aett == aett:
			return rune
	return null


func _carve_next(aett: int) -> void:
	_progress.carve(_next(aett))


## Un nemico abbattuto, senza bottino né Fama: quello che le rune sentono.
func _fell() -> void:
	_player.runes._on_enemy_killed(null, null)


func _badge(id: StringName) -> String:
	for buff in _player.stats.buffs():
		if buff.id == id:
			return buff.badge
	return ""


func _blow(foe: Node3D) -> float:
	foe.global_position = _player.global_position - _player.visual.global_basis.z * 1.2
	foe.state = 1                          # Enemy.State.CHASE: ti ha visto
	foe.health.max_health = 100000.0
	foe.health.reset()
	await _frames(1)
	_player._blow = _sword.action
	_player._melee_hit(_sword)
	var dealt: float = foe.health.max_health - foe.health.health
	Engine.time_scale = 1.0
	await _frames(4)
	_player.health.reset()
	return dealt


## Schiva verso `foe`, messo a un metro e mezzo.
func _dodge_into(foe: Node3D) -> void:
	for i in 240:
		if _player.dodge_left() <= 0.0 and _player.is_free():
			break
		await physics_frame
	_player.global_position = _start_at
	_player.velocity = Vector3.ZERO
	_player.visual.rotation.y = 0.0
	foe.global_position = _start_at + Vector3(0.0, 0.0, -1.5)
	await _frames(2)
	_player.set_enemy_target(null)
	_player.enemy_target = null
	_player.dodge()
	_player._dodge_dir = Vector3.FORWARD
	await _frames(45)


func _side(foe: Node3D) -> bool:
	return _player.global_position.z > foe.global_position.z


## Quanto di un colpo passa al PG; `heal` = prima torna a vita piena.
func _hurt(amount: float, heal := true) -> float:
	if heal:
		_player.health.reset()
	var before: float = _player.health.health
	_player.health.damage(amount, _player.global_position + Vector3.RIGHT * 30.0)
	return before - _player.health.health


func _foe(kind: String) -> Node3D:
	_player.global_position = _start_at
	_player.velocity = Vector3.ZERO
	var foe: Node3D = load("res://game/world/enemies/%s.tscn" % kind).instantiate()
	_main.map.add_child(foe)
	foe.global_position = _start_at + Vector3(0.0, 0.0, -1.5)
	foe.home = foe.global_position
	foe.data = foe.data.duplicate()
	foe.data.detect_range = 0.0
	foe.set_physics_process(false)         # fermo: qui si misura il PG
	await _frames(2)
	return foe


## Una pianta da cogliere a mano che dà `drop`.
func _bush(drop: Resource) -> Node:
	var node: Node3D = load("res://game/systems/harvest/resource_node.gd").new()
	node.drop = drop
	_main.map.add_child(node)
	node.global_position = _start_at + Vector3(4.0, 0.0, 4.0)
	return node


## [gesti, colpi del nodo, legna] per finire il nodo con quell'attrezzo.
func _blows_for(node_path: String, tool_path: String) -> Array:
	var node: Node3D = load(node_path).instantiate()
	var tool: Resource = load(tool_path)
	_main.map.add_child(node)
	node.global_position = _start_at + Vector3(3.0, 0.0, 0.0)
	_player.inventory.clear()
	var hits: int = node.hits
	var gestures := 0
	while is_instance_valid(node) and not node.is_queued_for_deletion() and gestures < 20:
		_player._use_tool(node, tool)
		gestures += 1
	return [gestures, hits, _player.inventory.get_item_count(load("res://data/items/resources/res_wood_base.tres"))]


func _foods() -> int:
	var total := 0
	for slot in _player.inventory.slots:
		if not slot.is_empty() and slot.item.is_food:
			total += slot.quantity
	return total


func _leave() -> void:
	_events.place_entered.emit(load("res://data/places/place_pine_forest.tres"))


func _home() -> void:
	_events.place_entered.emit(load("res://data/places/place_base.tres"))


func _near(value: float, wanted: float) -> bool:
	if absf(value - wanted) > 0.05:
		print("       %.2f invece di %.2f" % [value, wanted])
	return absf(value - wanted) <= 0.05


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
