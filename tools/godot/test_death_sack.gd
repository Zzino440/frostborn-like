extends SceneTree
## Prova headless: morire lascia il sacco, non cancella lo zaino (DeathSacks). Nella base resta dov'è successo; in una zona si
## ritrova alla visita dopo, su un posto libero a metà strada, segnato sulla minimappa; più morti nello stesso luogo si sommano;
## tutto regge salvataggio, riavvio e partita nuova. Schermata della morte, 60% della vita, sacchetto di quello che non entra.
## Uso: godot --headless --path . --script tools/godot/test_death_sack.gd → DEATH SACK ok

const SAVE := "user://test_death_sack/character.json"
const PINE := "res://data/places/place_pine_forest.tres"
const BASE := "res://data/places/place_base.tres"

var _fails := 0
var _main: Node
var _player
var _hud
var _sacks: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["ok   " if ok else "FAIL ", what])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var save := root.get_node(^"SaveGame")
	save.path = SAVE
	save.enabled = true
	for copy in ["", ".bak", ".day.bak"]:   # una prova interrotta lascia le copie, e da quelle si ripartirebbe
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + copy))
	_sacks = root.get_node(^"DeathSacks")
	await _start()
	var base: PlaceData = load(BASE)
	var pine: PlaceData = load(PINE)
	var wood: ItemData = load("res://data/items/resources/res_wood_base.tres")
	var stone: ItemData = load("res://data/items/resources/res_stone_base.tres")
	var pick: ItemData = load("res://data/items/tools/tool_pickaxe_base.tres")

	# 1. Morte nella base: lo zaino passa nel sacco, che resta dov'è successo
	_player.inventory.clear()
	_player.inventory.add_item(wood, 30)
	_player.inventory.add_item(stone, 7)
	_player.inventory.add_worn(pick, 0.4)
	var held: ItemData = _player.held
	var filled: int = _player.inventory.slots.filter(func(s): return not s.is_empty()).size()
	_player.global_position = Vector3(6.0, 1.0, 9.0)
	await _frames(20)
	var fell: Vector3 = _player.global_position
	await _die()
	_check(_player.inventory.slots.all(func(s): return s.is_empty()), "zaino vuoto dopo la morte")
	_check(_sacks.has(base) and _sacks.count(base) == filled, "sacco nella base con %d caselle (%d)" % [filled, _sacks.count(base)])
	_check(_player.health.is_alive() and is_equal_approx(_player.health.health, _player.health.max_health * 0.6),
			"rinato col 60%% della vita (%.0f/%.0f)" % [_player.health.health, _player.health.max_health])
	_check(_player.held == held, "l'arma in mano resta")
	var panel: Control = _hud.get_node("%DeathPanel")
	_check(panel.visible and _player.frozen and _player.health.invulnerable, "schermata della morte aperta, PG al sicuro")
	_check(panel.get_node("%Items").get_child_count() == filled, "mostra gli oggetti persi")
	panel.get_node("%Close").pressed.emit()
	await _frames(3)
	_check(not panel.visible and not _player.frozen, "«Torna al focolare»: si riprende a giocare")
	var body: Node3D = _sack_in(_main.map)
	_check(body != null and Vector2(body.global_position.x - fell.x, body.global_position.z - fell.z).length() < 1.5, "il sacco è dove si è caduti")

	# 2. Riavvio del gioco: il sacco è ancora lì, col contenuto e l'usura
	await _restart()
	body = _sack_in(_main.map)
	var loot: LootContainer = LootContainer.of(body)
	_check(body != null and Vector2(body.global_position.x - fell.x, body.global_position.z - fell.z).length() < 1.5, "dopo il riavvio il sacco è allo stesso posto")
	_check(loot.inventory.slots.any(func(s): return s.item == pick and is_equal_approx(s.wear, 0.4)), "il piccone usurato resta usurato")

	# 3. Riprendere tutto: niente bottino contato, sacco finito
	var events: Script = load("res://game/systems/events/game_events.gd")
	var looted := [0]
	var count := func(_item, quantity) -> void: looted[0] += quantity
	events.looted.connect(count)
	loot.take_all(_player)
	events.looted.disconnect(count)
	_check(_player.inventory.get_item_count(wood) == 30 and _player.inventory.get_item_count(stone) == 7, "tutto ripreso")
	_check(looted[0] == 0, "riprendere la propria roba non conta come bottino")
	await _frames(40)
	_check(not _sacks.has(base) and _sack_in(_main.map) == null, "sacco vuoto: sparisce")

	# 4. Morte in una zona: si torna a casa, il sacco aspetta alla visita dopo
	await _travel(pine)
	_player.global_position = _main.map.spawn_point.global_position + Vector3(3.0, 0.5, -4.0)
	await _frames(10)
	await _die()
	_hud.get_node("%DeathPanel/%Close").pressed.emit()
	await _frames(3)
	_check(_main.place == base, "si rinasce a casa")
	_check(_sacks.has(pine) and not _sacks.has(base), "il sacco è rimasto nella zona")
	_check(_saved(String(pine.id)) != null, "e nel salvataggio")
	await _travel(pine)
	for i in 3:
		await physics_frame
	body = _sack_in(_main.map)
	_check(body != null and body.visible, "alla visita dopo c'è di nuovo")
	var from: Vector3 = _main.map.spawn_point.global_position
	var way := (body.global_position - from).dot(-from) / from.length() / (from.length() * 2.0)
	_check(way > 0.25 and way < 0.75, "a metà della traversata (%.2f)" % way)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = CylinderShape3D.new()
	query.shape.radius = 0.7
	query.shape.height = 1.0
	query.transform.origin = body.global_position + Vector3.UP
	_check(_main.map.get_world_3d().direct_space_state.intersect_shape(query).is_empty(), "su un posto libero")

	# 5. Una morte nuova nello stesso luogo si somma alla vecchia, e il sacco si sposta
	_player.inventory.clear()
	_player.inventory.add_item(wood, 10)
	await _die()
	_hud.get_node("%DeathPanel/%Close").pressed.emit()
	_check(_total(pine, wood) == 40, "le due morti si sommano (%d di legno)" % _total(pine, wood))
	await _frames(5)
	_check(get_nodes_in_group(LootContainer.GROUP).filter(func(n): return n is DeathSack and not n.is_queued_for_deletion()).is_empty(), "nella base nessun sacco di troppo")

	# 6. Zaino pieno: quello che non entra va in un sacchetto ai piedi, che nella base resta
	_sacks.spill(_player, wood, 65)
	await _frames(3)
	body = _sack_in(_main.map)
	_check(body != null and _total_in(body, wood) == 65, "quello che non entra è a terra, intero")
	_check(not _sacks.has(base), "il sacchetto a terra non è un sacco della morte")
	_check(_saved(String(base.id) + ":terra") != null, "nella base resta: è nel salvataggio")

	# Più roba di quante caselle mostri il pannello (42): il resto sale quando sono vuote
	var big: DeathSack = load("res://game/systems/death/death_sack.tscn").instantiate()
	_main.map.add_child(big)
	var axe: ItemData = load("res://data/items/tools/tool_axe_base.tres")
	big.fill(range(45).map(func(_i: int) -> Array: return [axe.resource_path, 1, 0.0]))
	var big_loot: LootContainer = big.get_node(^"Loot")
	var shown := big_loot.inventory.slots.size()
	var got := 0
	for i in 4:
		_player.inventory.clear()
		big_loot.take_all(_player)
		got += _player.inventory.get_item_count(axe)
	_check(shown == 42 and got == 45 and not big.is_in_group(LootContainer.GROUP), "un sacco enorme si svuota tutto (%d caselle, %d pezzi)" % [shown, got])

	# 7. Partita nuova: nessun sacco
	save.wipe()
	_check(not _sacks.has(pine), "partita nuova: niente sacchi")
	print("DEATH SACK ok" if _fails == 0 else "DEATH SACK %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Muore (senza lo scudo di chi è appena entrato) e aspetta la schermata e il ritorno a casa.
func _die() -> void:
	_player.shield(0.0)
	_player.health.damage(100000.0)
	for i in 900:
		await process_frame
		if _player.health.is_alive() and _hud.get_node("%DeathPanel").visible:
			break
	await _ready_to_play()


func _sack_in(map: Node) -> Node3D:
	for node in get_nodes_in_group(LootContainer.GROUP):
		if node is DeathSack and map.is_ancestor_of(node) and not node.is_queued_for_deletion():
			return node
	return null


func _total(place: PlaceData, item: ItemData) -> int:
	var total := 0
	for entry in _sacks._sacks[String(place.id)].items:
		if entry[0] == item.resource_path:
			total += int(entry[1])
	return total


func _total_in(body: Node, item: ItemData) -> int:
	var total := 0
	for slot in LootContainer.of(body).inventory.slots:
		if slot.item == item:
			total += slot.quantity
	return total


## Il sacco con questa chiave com'è scritto nel file (null = non c'è): evita di riavviare il gioco per ogni controllo.
func _saved(key: String) -> Variant:
	root.get_node(^"SaveGame").save()
	return JSON.parse_string(FileAccess.get_file_as_string(SAVE)).parts.sacks.get(key)


func _travel(place: PlaceData) -> void:
	_main._show_world_map(false)
	await _frames(5)
	_main._on_place_entered(place)
	await _ready_to_play()


func _restart() -> void:
	root.get_node(^"SaveGame").save()
	_main.queue_free()
	await _frames(3)
	await _start()


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	await _ready_to_play()


func _ready_to_play() -> void:
	while _player.process_mode == Node.PROCESS_MODE_DISABLED or _main.get_node("LoadingScreen").visible:
		await process_frame
	await _frames(10)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
