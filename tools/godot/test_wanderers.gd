extends SceneTree
## Prova headless dei viandanti (docs/gameplay.md → «Viandanti»). Nella base e nelle prime due visite a una terra verde non ce n'è;
## poi sì. Uno in pace lavora (taglia, scava, raccoglie: la borsa cresce, l'attrezzo torna via), si batte coi nemici comuni e fruga chi
## abbatte (niente Fama al PG), non viene preso dai colpi che non sono per lui, si aggancia col tocco e si lascia toccandolo ancora.
## Colpito, risponde lui e chi l'ha visto; ucciso lascia la borsa, niente Fama, e si è fuorilegge per tre giornate. Con la borsa piena,
## o quando arriva il branco, se ne va; chi lo inseguiva torna al suo posto e non va addosso al PG.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_wanderers.gd
## Esce con 0 se tutto passa (riga finale `WANDERERS ok`), 1 altrimenti.

const WOLF := "res://game/world/enemies/wolf.tscn"
const FAR := Vector3(26.0, 0.0, 26.0)

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _saga: Node
var _progress: Node
var _seasons: Node
var _road: Node
var _notices: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_wanderers/character.json"
	save_game.enabled = false
	_saga = root.get_node("Saga")
	_progress = root.get_node("Progress")
	_seasons = root.get_node("Seasons")
	_road = _seasons.wanderers
	var events: GDScript = load("res://game/systems/events/game_events.gd")
	events.notice.connect(func(_icon: Texture2D, title: String, _text: String) -> void: _notices.append(title))
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_player.base_health = 100000.0
	_player.update_max_health(true)
	var blows: Dictionary = (load("res://game/world/wanderers/wanderer.gd") as GDScript).get_script_constant_map().BLOWS
	for arms: Array in (load("res://game/world/wanderers/wanderers.gd") as GDScript).get_script_constant_map().WEAPONS.values():
		for id: String in arms:
			_check(blows.has(id.get_slice("_", 1)), "%s: un viandante sa come usarla" % id)
	_check(_all().is_empty(), "nella base non ce n'è")
	for visits in 2:
		_saga.tallies["place:place_pine_forest"] = visits
		_go("pine_forest")
		_check(_all().is_empty(), "Bosco di pini, visita %d: non ancora" % (visits + 1))
	var seen := false
	for i in 10:
		_saga.tallies["place:place_pine_forest"] = 5
		_go("pine_forest")
		if not _all().is_empty():
			seen = true
			break
	_check(seen, "poi sì")
	var first: Node3D = _all()[0]
	_check(not first.hostile and first.is_in_group(&"strangers") and not first.is_in_group(&"targets") and not first.is_in_group(&"enemies"), "il primo è in pace, fuori dai bersagli")
	_check(_flat(first.global_position - _player.global_position) > 15.0, "e lontano da chi arriva: %.1f m" % _flat(first.global_position - _player.global_position))
	await _works()
	await _fights()
	await _spared()
	await _answers()
	await _leaves()
	print("WANDERERS ok" if _fails == 0 else "WANDERERS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Da solo in una terra vuota: lavora coi gesti del PG, e l'attrezzo torna via.
func _works() -> void:
	await _seconds(0.2)                 # le guardie della pietra dei canti arrivano un attimo dopo la mappa
	_empty()
	_player.global_position = _ground(FAR)
	var who := _new(Vector3(-6.0, 0.0, -4.0))
	var weapon: String = who._weapon.held_scene.resource_path
	var tools := {}
	var before: int = _count(who.bag)
	var at := 0.0
	while at < 110.0 and not (who._picked >= 8 and who._act == null):
		await physics_frame
		at += 1.0 / 60.0
		if who._act:
			tools[who._act.resource_path.get_file()] = true
			if who._landed and not who._act.resource_path.contains("pickup"):
				_check_once(&"tool", who._model._held.scene_file_path != weapon, "con l'attrezzo in mano, non con l'arma")
	_check(who._picked >= 8 and _count(who.bag) == before + who._picked, "raccoglie: %d pezzi in %.0f s, borsa %d → %d (%s)" % [who._picked, at, before, _count(who.bag), tools.keys()])
	await _seconds(0.2)
	_check(not who._tool_out and who._model._held.scene_file_path == weapon, "poi riprende l'arma")
	var hint: String = _road.hint(who)
	_check("baule" in hint, "sa dov'è un baule ancora chiuso: «%s»" % hint)


## Un lupo gli viene incontro: si battono fra loro, il PG non ne ha merito, il corpo lo fruga lui.
func _fights() -> void:
	_empty()
	_player.global_position = _ground(FAR)
	var who := _new(Vector3(-8.0, 0.0, -8.0))
	await _seconds(0.3)
	var wolf := _foe(WOLF, who.global_position + Vector3(4.5, 0.0, 0.0))
	var fame := _fame()
	var wolves: int = _saga.tally(&"killed", &"enemy_wolf")
	await _until(func() -> bool: return who.is_fighting() and wolf.is_fighting(), 3.0)
	_check(who.prey() == wolf and wolf.prey() == who, "lo affronta, e il lupo si gira contro di lui")
	_check(not wolf.after_player() and not who.after_player() and not _player._hunted(), "il PG non c'entra")
	await _until(func() -> bool: return wolf.health.health < wolf.health.max_health, 8.0)
	_check(wolf.health.health < wolf.health.max_health, "lo colpisce: %.0f su %.0f" % [wolf.health.health, wolf.health.max_health])
	who.health.max_health = 5000.0     # qui conta come finisce, non chi vince
	who.health.health = 5000.0
	await _until(func() -> bool: return who.health.health < 5000.0, 12.0)
	_check(who.health.health < 5000.0, "e il lupo colpisce lui: −%.0f" % (5000.0 - who.health.health))
	var bag := _count(who.bag)
	await _until(func() -> bool: return not is_instance_valid(wolf) or wolf.state == 4, 40.0)
	_check(not is_instance_valid(wolf) or wolf.state == 4, "l'abbatte")
	_check(_fame() == fame and _saga.tally(&"killed", &"enemy_wolf") == wolves, "niente Fama né imprese per il PG")
	await _until(func() -> bool: return not is_instance_valid(wolf) or wolf.gone, 12.0)
	_check((not is_instance_valid(wolf) or wolf.gone) and _count(who.bag) > bag, "e lo fruga: borsa %d → %d" % [bag, _count(who.bag)])
	# il PG si mette in mezzo: il lupo torna su di lui, e abbatterlo è merito suo
	var other := _foe(WOLF, who.global_position + Vector3(-4.0, 0.0, 1.0))
	await _until(func() -> bool: return other.prey() == who, 3.0)
	other.health.damage(1.0, _player.global_position, _player)
	await _seconds(0.1)
	_check(other.prey() == _player, "colpito dal PG, il lupo torna a guardare il PG")
	other.turn_on(who)
	who.health.damage(1.0, other.global_position, other)
	other.health.damage(9999.0, who.global_position, who)
	await _seconds(0.2)
	_check(_saga.tally(&"killed", &"enemy_wolf") == wolves + 1, "chi il PG ha ferito conta per lui anche se lo finisce il viandante")
	# lascia perdere: torna al suo posto, non va addosso al PG
	var third := _foe(WOLF, who.global_position + Vector3(4.0, 0.0, 1.0))
	await _until(func() -> bool: return third.prey() == who, 3.0)
	who.fade_away()
	await _seconds(0.3)
	_check(third.prey() == _player and not third.is_fighting(), "sparito il viandante, il lupo torna indietro (stato %d)" % third.state)
	await _seconds(3.0)
	_check(not is_instance_valid(who) and not third.is_fighting(), "e il viandante non c'è più")


## I colpi del PG non lo prendono finché non lo sceglie.
func _spared() -> void:
	_empty()
	var melee: GDScript = load("res://game/systems/combat/melee.gd")
	var targeting: GDScript = load("res://game/systems/combat/targeting.gd")
	_player.global_position = _ground(Vector3(4.0, 0.0, 4.0))
	var who := _new(Vector3(4.0, 0.0, 2.6))
	who.set_physics_process(false)
	await _seconds(0.4)
	var attack: Resource = load("res://data/items/weapons/weapon_sword_steel.tres").attack
	_check(not melee.anything(_player, 3.0) and melee.around(_player, 3.0).is_empty(), "per i colpi a vuoto e per gli urli non c'è")
	_check(melee.hit(_player, Vector3.FORWARD, attack) == 0 and who.health.health == who.health.max_health, "un fendente lì accanto lo salta")
	await _seconds(0.3)
	_check(_player.enemy_target == null, "non si aggancia da solo")
	var hud: Node = _main.get_node("Hud")
	var spot: Vector2 = root.get_camera_3d().unproject_position(who.global_position + Vector3.UP)
	_check(targeting.at_screen(root, spot) == who.health, "toccandolo sì")
	hud._pick_target(spot)
	await _seconds(0.3)
	_check(_player.enemy_target == who.health, "e resta agganciato")
	hud._pick_target(spot)
	await _seconds(0.3)
	_check(_player.enemy_target == null, "toccandolo ancora si lascia")
	hud._pick_target(spot)
	var wolf := _foe(WOLF, _player.global_position + Vector3(3.0, 0.0, 1.0))
	await _seconds(0.5)
	_check(_player.enemy_target == wolf.health, "arriva un nemico vero: il bersaglio è lui")
	wolf.free()
	await _seconds(0.2)
	hud._pick_target(spot)
	_check(melee.hit(_player, Vector3.FORWARD, attack, null, 1.0, Callable(), 0.0, who.health) == 1, "scelto, il fendente lo prende")


## Colpito risponde; chi ha visto pure; ucciso, si è fuorilegge.
func _answers() -> void:
	_empty()
	_player.global_position = _ground(Vector3(0.0, 0.0, 8.0))
	var who := _new(Vector3(0.0, 0.0, 4.0))
	var friend := _new(Vector3(7.0, 0.0, 2.0))
	var stranger := _new(Vector3(-22.0, 0.0, -22.0))
	await _seconds(0.5)
	_check(who._met and not who.is_fighting() and who._line.visible, "il PG vicino: lo saluta («%s»)" % who._line.text)
	_check(_road._met > 0, "e il gioco se lo ricorda")
	_notices.clear()
	var bag: Dictionary = who.bag.duplicate()
	who.health.damage(5.0, _player.global_position, _player)
	await _seconds(0.3)
	_check(who.hostile and who.is_fighting() and who.after_player() and who.is_in_group(&"targets") and who.is_in_group(&"enemies"), "colpito, ce l'ha col PG")
	_check(friend.hostile and friend.is_fighting(), "e chi ha visto anche")
	_check(not stranger.hostile, "chi è lontano no")
	var life: float = _player.health.health
	await _until(func() -> bool: return _player.health.health < life, 10.0)
	_check(_player.health.health < life, "e picchia: −%.0f" % (life - _player.health.health))
	var fame := _fame()
	who.health.damage(99999.0, _player.global_position, _player)
	await _seconds(0.6)
	_check(who.is_in_group(&"containers") and not who.is_in_group(&"targets") and not who.is_in_group(&"wanderers"), "ucciso, resta il corpo")
	var loot: Node = who.get_node("Loot")
	var kept := bag.keys().all(func(item: Resource) -> bool: return loot.inventory.get_item_count(item) >= bag[item])
	_check(kept and not bag.is_empty(), "con dentro la sua borsa (%d cose)" % bag.size())
	_check(_fame() == fame, "nessuna Fama")
	_check(_road.is_outlaw() and "Fuorilegge" in _notices, "e si è fuorilegge")
	var props: Node = _main.map.get_node("Props")
	var next: Node3D = _road.add(props, _main.place, false)
	_check(next.hostile and next.data.fame == 0, "chi arriva adesso attacca, e non dà Fama")
	next.free()
	_road._load({})
	who = _new(Vector3(2.0, 0.0, 4.0))
	await _seconds(0.2)
	who.health.damage(99999.0, _player.global_position, _player)
	_check(_road.is_outlaw(), "anche ammazzandolo in un colpo solo")
	var saved: Dictionary = {"met": _road._met, "outlaw": _road._outlaw_to}
	_road._load({})
	_check(not _road.is_outlaw() and _road._met == 0, "una partita nuova riparte da zero")
	_road._load(JSON.parse_string(JSON.stringify(saved)))
	_check(_road.is_outlaw(), "salvato e riletto")
	_seasons.days += 3
	_check(_road.is_outlaw(), "per tre giornate")
	_seasons.days += 1
	_check(not _road.is_outlaw(), "poi basta")
	var foe: Node3D = _road.add(props, _main.place, true)
	_check(foe.hostile and foe.data.fame == 30, "qualcuno ce l'ha col PG da subito, e dà %d di Fama" % foe.data.fame)
	foe.free()


## Con la borsa piena o col branco in arrivo se ne va nella nebbia; ferito, a volte scappa.
func _leaves() -> void:
	_empty()
	_player.global_position = _ground(Vector3(0.0, 0.0, 0.0))
	var full := _new(Vector3(20.0, 0.0, 4.0))
	await _seconds(0.2)
	full._picked = 99
	await _until(func() -> bool: return not is_instance_valid(full), 25.0)
	_check(not is_instance_valid(full), "borsa piena: se ne va")
	var late := _new(Vector3(-18.0, 0.0, 4.0))
	await _seconds(1.0)
	var hunt: Node = _main.map.get_node("Hunt")
	hunt._left = 0.1
	await _seconds(0.8)
	_check(late.errand == 5 and late._hurried, "si sente il branco: se ne va di corsa (%d)" % late.errand)
	hunt.free()
	await _until(func() -> bool: return not is_instance_valid(late), 12.0)
	_check(not is_instance_valid(late), "ed è fuori")
	# ferito e pauroso
	var weak := _new(Vector3(12.0, 0.0, 3.0))
	await _seconds(0.2)
	weak._nerve = 0.32
	weak.health.damage(5.0, _player.global_position, _player)
	await _seconds(0.5)
	weak.health.health = weak.health.max_health * 0.2
	await _until(func() -> bool: return weak.errand == 6, 4.0)
	_check(weak.errand == 6 and not weak.is_fighting() and not weak.after_player(), "ferito, scappa")
	await _until(func() -> bool: return not is_instance_valid(weak) or weak.errand != 6, 15.0)
	_check(not is_instance_valid(weak) or _flat(weak.global_position - _player.global_position) > 15.0, "e si mette in salvo")
	# chi aspetta fuori non c'è finché non entra
	_empty()
	var props: Node = _main.map.get_node("Props")
	var outside: Node3D = _road.add(props, _main.place, false)
	await _seconds(0.3)
	_check(not outside.visible and not outside.is_in_group(&"strangers") and not outside.get_node("MapMarker").is_in_group(&"map_markers"), "chi deve ancora arrivare non si vede")
	_road._let_in(outside, props)
	await _seconds(0.3)
	_check(outside.visible and outside.is_in_group(&"strangers") and maxf(absf(outside.global_position.x), absf(outside.global_position.z)) > 30.0
			and _flat(outside.global_position - _player.global_position) > 20.0, "poi entra dalla nebbia: %s" % outside.global_position)


# --- arnesi ---------------------------------------------------------------

func _all() -> Array:
	return get_nodes_in_group(&"wanderers")


func _new(at: Vector3) -> Node3D:
	var who: Node3D = _road.add(_main.map.get_node("Props"), _main.place, false, _ground(at))
	who._nerve = 0.0
	return who


func _foe(scene: String, at: Vector3) -> Node3D:
	var foe: Node3D = load(scene).instantiate()
	foe.position = _ground(at)
	_main.map.get_node("Props/Enemies").add_child(foe)
	return foe


## Via nemici e viandanti: qui contano solo quelli della prova.
func _empty() -> void:
	for body in _main.map.get_node("Props/Enemies").get_children():
		body.free()
	if _main.map.has_node("Props/Wanderers"):
		for body in _main.map.get_node("Props/Wanderers").get_children():
			body.free()


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, load("res://game/world/terrain/ground.gd").height(_main.map.terrain.data, at) + 0.05, at.z)


func _count(bag: Dictionary) -> int:
	return bag.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)


func _fame() -> int:
	return _progress.fame + _progress.level * 1000000


func _go(id: String) -> void:
	var where: Resource = load("res://data/places/place_%s.tres" % id)
	_main.get_node("World").remove_child(_main.map)
	_main.map.free()
	_main._load_place(where)


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _seconds(time: float) -> void:
	for i in ceili(time * 60.0):
		await physics_frame


func _until(done: Callable, most: float) -> void:
	for i in ceili(most * 60.0):
		if done.call():
			return
		await physics_frame


var _asked := {}

## La stessa cosa a ogni passo si dice una volta sola (o quando non torna).
func _check_once(key: StringName, fine: bool, what: String) -> void:
	if _asked.get(key) != fine:
		_asked[key] = fine
		_check(fine, what)


func _check(fine: bool, what: String) -> void:
	print("  %s %s" % ["ok" if fine else "NO", what])
	if not fine:
		_fails += 1
