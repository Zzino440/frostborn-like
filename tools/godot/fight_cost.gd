extends SceneTree
## Quanto costa uno scontro tipico di ogni terra a chi ci arriva col gradino giusto (docs/balance.md → «Quanto costa uno scontro»):
## vita persa in % di quella intera, senza mai curarsi. Tre mani: chi tiene premuto Attacco e basta; una mano normale, che schiva metà
## dei colpi diretti a lui (riflessi 0,42 ± 0,09 s dal lampo) e usa Giro e Balzo; una brava, che ne schiva nove su dieci. Una quarta,
## a richiesta, rotola appena può senza guardare il colpo, e intanto attacca (`--hands=raffica`): quella che il vigore deve fermare.
##   timeout 590 godot --headless --fixed-fps 60 --path . --script tools/godot/fight_cost.gd -- [verdi|arancioni|rosse] [--runs=5]
##       [--group=raider,archer] [--gear=studded,bulwark,raven] [--weapon=weapon_bow_horn] [--hands=normale,raffica] [--trace]
##       [--level=16] [--life=1.2] [--hurt=1.1] [--tireless] [--bare]   (prova: vita e danni dei nemici moltiplicati; schivate senza vigore; i
##       vestiti non proteggono, come col giuramento «Petto nudo»)
## `--weapon`: quest'arma in tutte le terre.
## `--gear`: l'abito di ogni terra (verdi, arancioni, rosse) al posto di quello del cacciatore; uno solo vale per tutte. A metà di un
## grado: `studded+explorer:boots:bracers` = battitore, ma stivali e bracciali già dell'esploratore. `--level`: il livello di Fama nelle
## terre nominate, al posto del loro.
## `--group`: solo quel gruppetto (nomi delle scene in game/world/enemies/). `--trace`: cosa fa ogni nemico, istante per istante.
## Uno scontro cambia molto col caso: sotto i 5 semi le cifre ballano di un terzo. Giro intero con 5: circa 6 minuti.
## Niente nomi di classe del gioco che usano gli autoload: con --script si compilano prima.

const FOLDER := "res://game/world/enemies/"
const Stats := preload("res://game/items/stat_modifier.gd")
const FLASH := 0.6                     ## EnemyMoveData.READ: quanto prima del colpo si accende il lampo
const HANDS := [["solo Attacco", 0.0, false], ["normale", 0.5, true], ["brava", 0.9, true], ["raffica", -1.0, true]]
const LONGEST := 90.0
const TIERS := [
	{name = "verdi", level = 6, kings = [], gear = "hunter", weapon = "weapon_spear_bone", groups = [
		["draugr"], ["draugr", "draugr"], ["draugr", "draugr", "draugr"], ["wolf", "wolf"], ["wolf", "wolf", "wolf"],
		["wolf_alpha", "wolf"], ["draugr_axe", "draugr"]]},
	{name = "arancioni", level = 12, kings = ["enemy_king_hunter"], gear = "studded", weapon = "weapon_sword_steel", groups = [
		["bear"], ["wolf_black", "wolf_black"], ["wolf_black", "wolf_black", "wolf_black"], ["raider", "raider"],
		["raider", "raider", "archer"], ["raider_chief", "raider"]]},
	{name = "rosse", level = 18, kings = ["enemy_king_hunter", "enemy_king_smith"], gear = "explorer", weapon = "weapon_sword_raven", groups = [
		["wolf_frost", "wolf_frost", "wolf_frost"], ["draugr_frost", "draugr_frost", "draugr_frost"], ["undead_guard", "undead_guard"],
		["undead_guard", "undead_guard", "draugr_frost"], ["guard_chief", "undead_guard", "undead_guard"]]},
]

var _main: Node
var _player: CharacterBody3D
var _enemies: Node3D
var _data: Object
var _rng := RandomNumberGenerator.new()
var _runs := 5
var _trace := false
var _only := []
var _gear := []
var _weapon := ""                      ## al posto di quella della terra
var _level := 0                        ## al posto di quello della terra (0 = il suo)
var _hands := HANDS.slice(0, 3)
var _life := 1.0
var _hurt := 1.0
var _tireless := false
var _bare := false
var _now := 0.0
var _taken := 0.0
var _hits := 0
var _avoided := 0
var _seen := {}                        ## nemico → istante del colpo già notato
var _press := -1.0                     ## secondi a quando preme Schivata (-1 = no)
var _thumb := {}                       ## mossa → istante in cui la usa
var _was := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var names := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--runs="):
			_runs = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--group="):
			_only = Array(arg.get_slice("=", 1).split(","))
		elif arg.begins_with("--gear="):
			_gear = Array(arg.get_slice("=", 1).split(","))
		elif arg.begins_with("--level="):
			_level = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--weapon="):
			_weapon = arg.get_slice("=", 1)
		elif arg.begins_with("--hands="):
			_hands = HANDS.filter(func(hand: Array) -> bool: return hand[0] in arg.get_slice("=", 1).split(","))
		elif arg.begins_with("--life="):
			_life = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--hurt="):
			_hurt = arg.get_slice("=", 1).to_float()
		elif arg == "--tireless":
			_tireless = true
		elif arg == "--bare":
			_bare = true
		elif arg == "--trace":
			_trace = true
		else:
			names.append(arg)
	await _start()
	print("%-10s %-38s | %s" % ["terre", "gruppetto", " | ".join(_hands.map(func(hand: Array) -> String:
		return "%-12s vita persa (peggio) · presi · schivati" % hand[0]))])
	for tier: Dictionary in TIERS:
		if _level and tier.name in names:
			tier = tier.merged({level = _level}, true)
		await _dress(tier)
		if not names.is_empty() and not tier.name in names:
			continue
		var full: float = _player.health.max_health
		print("%s: livello %d, vita %.0f, difesa %.0f, riduzione %.0f%%, Forza %d" % [tier.name, tier.level, full, _player.health.defense,
				_player.health.damage_reduction * 100.0, _player.power()])
		for group: Array in tier.groups if _only.is_empty() else [_only]:
			var cells := []
			for hand: Array in _hands:
				cells.append(await _measure(group, hand, full))
			print("%-10s %-38s | %s" % [tier.name, " + ".join(group), " | ".join(cells)])
	quit()


## La partita vera, nella base, senza salvataggi, senza lupi né ostacoli.
func _start() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://fight_cost/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	Engine.max_fps = 0
	node_added.connect(func(node: Node) -> void:   # a tempo accelerato i suoni usa e getta non finiscono mai
		if node is AudioStreamPlayer3D and node.owner == null and not node.finished.get_connections().is_empty():
			node.stream = null
			node.finished.emit.call_deferred())
	_data = _main.map.terrain.data
	_enemies = _main.map.get_node("Enemies")
	_main.map.get_node("FirstWolves").bring_back()
	for wolf in _enemies.get_children():
		wolf.free()
	for body in _main.map.find_children("*", "StaticBody3D", true, false):
		if not "Terrain" in body.name:
			body.collision_layer = 0
			body.collision_mask = 0
			for group: StringName in body.get_groups():   # un manichino non è un bersaglio
				body.remove_from_group(group)
	_player.health.damaged.connect(func(amount: float, _from: Vector3) -> void:
		_taken += amount
		_hits += 1)
	_player.health.avoided.connect(func() -> void: _avoided += 1)
	root.get_node("Seasons").days = 6


## Livello, re caduti, rune (a caso, sempre le stesse), abito e arma di chi arriva in quelle terre.
func _dress(tier: Dictionary) -> void:
	var progress: Node = root.get_node("Progress")
	while progress.level < tier.level:
		progress.add(progress.cost() - progress.fame)
	for king: String in tier.kings:
		if not progress.kings.has(StringName(king)):
			progress.beat_king(StringName(king))
	_rng.seed = 3
	while progress.rune_points() > 0:
		var choices: Array = progress.choices()
		if choices.is_empty() or not progress.carve(choices[_rng.randi() % choices.size()]):
			break
	var worn: String = tier.gear if _gear.is_empty() else _gear[mini(["verdi", "arancioni", "rosse"].find(tier.name), _gear.size() - 1)]
	for slot: String in ["helmet", "coat", "bracers", "trousers", "boots"]:
		_player.wear_item(load("res://data/items/wear/wear_%s_%s.tres" % [slot, _outfit(worn, slot)]))
	while _player.model.is_striking():      # a colpo in corso l'arma non si cambia
		await physics_frame
	_player.hold_item(load("res://data/items/weapons/%s.tres" % (_weapon if _weapon else tier.weapon)))
	if _bare:                              # come fa Oaths._bare
		_player.armor.off = true
		_player.stats.add_source(&"bare", func(stat: int) -> float:
			return -_player.equipment.get_stat(stat) if stat in [Stats.Stat.DEFENSE, Stats.Stat.DAMAGE_REDUCTION] else 0.0)
	for i in 20:
		await physics_frame
	_player.update_max_health()


## Di che abito è il capo di `slot` in «studded+explorer:boots:bracers».
func _outfit(worn: String, slot: String) -> String:
	for part in worn.split("+"):
		if slot in part.split(":").slice(1):
			return part.get_slice(":", 0)
	return worn.get_slice("+", 0)


func _measure(group: Array, hand: Array, full: float) -> String:
	var lost := 0.0
	var worst := 0.0
	var seconds := 0.0
	var hits := 0
	var avoided := 0
	for run in _runs:
		var took := await _fight(group, hand, run)
		seconds += took
		lost += _taken / full
		worst = maxf(worst, _taken / full)
		hits += _hits
		avoided += _avoided
		for i in 50:
			await physics_frame
		for enemy in _enemies.get_children():
			enemy.free()
		for i in 20:
			await physics_frame
	return "%5.1f s  %4.0f%% (%3.0f%%) %4.1f %4.1f" % [seconds / _runs, lost / _runs * 100.0, worst * 100.0, hits / float(_runs), avoided / float(_runs)]


## Un gruppetto che arriva da 8 metri, fino all'ultimo: secondi.
func _fight(group: Array, hand: Array, run: int) -> float:
	_rng.seed = 100 + run
	seed(500 + run)
	var at := Vector3(0.0, _data.get_height(Vector3.ZERO) + 0.05, 0.0)
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.held_wear = 0.0
	for slot: int in _player.equipment.wear:   # tutto intero: qui si misura lo scontro, non l'usura
		_player.equipment.wear[slot] = 0.0
	_player.stats.clear_buffs()
	_player.stats.refresh()
	_player.health.max_health = 1.0e6
	_player.moves.refill()
	_player._vigor = float(_player.VIGOR)
	var foes: Array[Node3D] = []
	var away := Vector3.FORWARD.rotated(Vector3.UP, TAU * run / _runs + 0.3)
	for i in group.size():
		var enemy: Node3D = load(FOLDER + group[i] + ".tscn").instantiate()
		_mute(enemy)
		var there := at + away * 8.0 + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / group.size()) * 1.6
		there.y = _data.get_height(there) + 0.05
		enemy.position = there             # prima di metterlo in scena: spostato dopo, passerebbe addosso al PG a 480 m/s
		_enemies.add_child(enemy)
		enemy.home = at
		enemy.be_worth(_hurt)
		enemy.health.max_health *= _life / _hurt
		enemy.health.health = enemy.health.max_health
		enemy.hunt()
		foes.append(enemy)
	_taken = 0.0
	_hits = 0
	_avoided = 0
	_press = -1.0
	_seen.clear()
	_thumb.clear()
	var start := _now
	while _now - start < LONGEST:
		await physics_frame
		_now += 1.0 / 60.0
		_player.health.health = 1.0e6
		if _tireless:
			_player._vigor = float(_player.VIGOR)
		foes = foes.filter(func(enemy: Variant) -> bool: return is_instance_valid(enemy) and enemy.health.is_alive())
		if foes.is_empty():
			break
		if not is_instance_valid(_player.enemy_target) or not _player.enemy_target.is_alive():
			foes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _far(a) < _far(b))
			_player.set_enemy_target(foes[0].get_node("Health"), true)
		_player.attacking = true
		if _trace:
			_tell(foes, start)
		_react(foes, hand[1])
		if hand[2]:
			_use_moves(foes)
	if _now - start >= LONGEST:
		print("  fermo: %s ancora in piedi dopo %.0f s" % [" + ".join(group), LONGEST])
	_player.attacking = false
	return _now - start


## Vede il lampo di un colpo che lo prenderebbe e, se lo coglie (`share`), preme Schivata coi suoi riflessi.
func _react(foes: Array[Node3D], share: float) -> void:
	if share < 0.0:                        # a raffica: rotola appena può, basta che qualcuno sia vicino
		if _player._can_dodge() and foes.any(func(enemy: Node3D) -> bool: return _far(enemy) < 3.5):   # non `can_dodge`: qui il quadro 3D è spento
			_player.dodge()
		return
	for enemy in foes:
		var left: float = enemy.blow_left(true)
		if left > FLASH:                   # il lampo non c'è ancora. Non si calcola prima: contro chi carica l'istante cambia, se ci si va incontro
			continue
		var key := enemy.get_instance_id()
		if absf(_now + left - _seen.get(key, -9.0)) > 0.15 and _rng.randf() < share and _press < 0.0:
			_press = clampf(_rng.randfn(0.42, 0.09), 0.22, 0.7)
		_seen[key] = _now + left
	if _press >= 0.0:
		_press -= 1.0 / 60.0
		if _press < 0.0:
			_player.dodge()


func _use_moves(foes: Array[Node3D]) -> void:
	var target: Node3D = _player.enemy_target.get_parent() if is_instance_valid(_player.enemy_target) else foes[0]
	for move: Resource in _player.moves.ALL:
		if not _player.moves.known(move) or not _player.moves.fits(move) or _player.moves.left(move) > 0.0:
			_thumb.erase(move.id)
			continue
		if not _thumb.has(move.id):
			_thumb[move.id] = _now + _rng.randf_range(0.2, 2.5)
		var action: Resource = _player.moves.now(move).action
		var useful: bool = _far(target) > 2.5 or target.state == 2 if action.leap > 0.0 else (action.arrows > 1 or _far(target) < 2.3)
		if _now >= _thumb[move.id] and useful:
			_player.use_move(move)
			return


func _far(enemy: Node3D) -> float:
	return Vector2(enemy.global_position.x - _player.global_position.x, enemy.global_position.z - _player.global_position.z).length()


## I dati sono suoi e senza suoni. La lista delle mosse si sostituisce intera: `assign` riempirebbe quella in comune con gli altri.
func _mute(enemy: Node3D) -> void:
	enemy.data = enemy.data.duplicate()
	var moves: Array = enemy.data.moves.duplicate()
	for i in moves.size():
		moves[i] = moves[i].duplicate()
	enemy.data.moves = moves
	for what: Resource in [enemy.data] + moves:
		for property in what.get_property_list():
			if property.type == TYPE_OBJECT and property.class_name == &"AudioStream":
				what.set(property.name, null)


func _tell(foes: Array[Node3D], start: float) -> void:
	for enemy in foes:
		var move: Resource = enemy._moves.current if enemy._moves else null
		var what := "%s %s" % [["IDLE", "CHASE", "ATTACK", "RETURN", "DEAD", "WANDER", "MARCH"][enemy.state], move.id if move else &""]
		var key := enemy.get_instance_id()
		if _was.get(key, "") != what:
			_was[key] = what
			print("  %5.2f  %s %d  %-20s a %.1f m  vita %.0f  colpi presi %d" % [_now - start, enemy.data.id, key % 1000, what, _far(enemy),
					enemy.health.health, _hits])
