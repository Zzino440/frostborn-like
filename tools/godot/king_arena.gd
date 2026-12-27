extends "res://tools/godot/play_bot.gd"
## Un re contro il giocatore automatico (play_bot.gd), partendo già davanti alla sua sala con livello, abito, arma, rune,
## urlo e provviste scelti: per tarare i re senza giocare tutto l'atto (docs/balance.md → «I re misurati»). Uno scontro per lancio:
##   timeout 100 godot --headless --fixed-fps 30 --path . --script tools/godot/king_arena.gd -- --king=frost --gear=runekeeper --level=21
##       --weapon=sword_runekeeper [--skill=0.6] [--seed=1] [--food=4] [--whole] [--moves=0: senza Giro e Balzo]
##       [--cures=bandage_base:6,stew_hunter:3,potion_frost:2]   (proprio queste, al posto di `food` unguenti, bende e carni)
##       [--life=1.2] [--hurt=1.1] [--hp=0.85]   (prova: vita e danni del re moltiplicati; vita con cui ci si arriva)
## Riga finale: `RE frost gear … VINTO|PERSO in … s, vita …, al re resta …%` (secondi di scontro: da quando il re si alza a quando uno dei
## due cade). FUGA = ha finito le cure e scappa: vale come persa.
## Il re è quello vero nella sua sala. Le stanze prima si saltano e si entra a vita piena; con `--whole` si fa tutto il tumulo e al
## re si arriva con la vita e il cibo rimasti: è il «primo tentativo» vero.

const ORDER := ["hunter", "smith", "frost", "nameless"]
const SONGS := {hunter = ["flame"], smith = ["flame", "shout", "roots"], frost = ["flame", "shout", "roots", "stoneskin"], nameless = ["flame", "shout", "roots", "stoneskin", "lightning"]}

var _king_name := "frost"
var _gear := "runekeeper"
var _weapon := ""
var _level := 21
var _food := 4
var _carried := {}                       ## nome (con_…) → quante, al posto di `_food`
var _whole := false
var _life := 1.0
var _hurt := 1.0
var _hp := 1.0
var _at_door := ""                     ## vita e pasti rimasti davanti al re


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--king": _king_name = value
			"--gear": _gear = value
			"--weapon": _weapon = value
			"--level": _level = value.to_int()
			"--food": _food = value.to_int()
			"--cures":
				for pair in value.split(",", false):
					_carried["con_" + pair.get_slice(":", 0)] = pair.get_slice(":", 1).to_int()
			"--whole": _whole = true
			"--moves": _moves = value != "0"
			"--life": _life = value.to_float()
			"--hurt": _hurt = value.to_float()
			"--hp": _hp = value.to_float()
	_quiet = true
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_progress = root.get_node("Progress")
	_hearth = root.get_node("Hearth")
	_station_script = load("res://game/systems/crafting/crafting_station.gd")
	_unix_start = Time.get_unix_time_from_system()
	_items = _load_all("res://data/items/")
	_listen()
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	process_frame.connect(_tick)
	_dress()
	_main.map.queue_free()
	_main._load_place(load("res://data/places/place_barrow_%s.tres" % _king_name))
	await _frames(10)
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	var map: Node = _main.map
	if not _whole:
		for i in map.rooms.size() - 1:
			for foe: Variant in map.rooms[i].enemies.duplicate():
				if is_instance_valid(foe):
					foe.queue_free()
			map.rooms[i].enemies.clear()
			map.rooms[i].solved = true
			if i >= map.doors.size() or map.doors[i] == null:   # davanti al re c'è una grata, non una porta
				continue
			map.doors[i].open(true)
		if map.ring_door:
			map.ring_door.is_open = true       # la si salta: chiusa, chi finisce sulla soglia spegnerebbe la sala col re dentro, e il duello non finirebbe più
		for i in map.rooms.size():             # la mappa segue la stanza in cui si sta: ci si passa davvero
			_player.global_position = map.rooms[i].global_position + Vector3(0.0, 0.1, -0.6)
			await _frames(8)
	_player.health.reset()
	_player.health.health = _player.health.max_health * _hp
	var hall: Node3D = map.hall
	var power: int = _player.power()
	var king: Node3D = hall.king
	king.be_worth(_hurt)
	king.health.max_health *= _life / _hurt
	king.health.health = king.health.max_health
	var ends := [1.0, 0.0, 0.0]            # vita del re alla fine; quando si è svegliato, quando uno dei due è caduto
	load("res://game/systems/events/game_events.gd").boss_started.connect(func(who: Node) -> void:
		if who == king and ends[1] == 0.0:
			ends[1] = _clock)
	king.health.health_changed.connect(func(now: float, whole: float) -> void: ends[0] = now / whole)
	var by := {arma = 0.0, mosse = 0.0, altro = 0.0}   # chi gli ha tolto la vita: catena, Giro e Balzo, urlo e rune
	king.health.damaged.connect(func(amount: float, _from: Vector3) -> void:
		by["altro" if not _player._striking else ("mosse" if _player._move else "arma")] += amount)
	for one: Object in [king.health, _player.health]:
		one.died.connect(func() -> void: ends[2] = _clock if ends[2] == 0.0 else ends[2])
	if _whole:
		await _barrow()
	else:
		await _king(map)
	var won: bool = _progress.has_beaten(StringName("enemy_king_" + _king_name))
	var seconds: float = (ends[2] if ends[2] > 0.0 else _clock) - ends[1]   # lo scontro e basta: né il risveglio né il bottino
	print("RE %s %s liv %d forza %d abilità %.2f seme %d: %s in %.0f s, colpi %d (%d), schivate %d, pasti %d, vita %d/%d, al re resta %d%%, mosse %d%% del danno %s" % [_king_name, _gear, _level, power,
			_skill, _rng.seed, "VINTO" if won else ("PERSO" if _player.dead or ends[2] > 0.0 else "FUGA"), seconds, _count.hits, _count.damage, _count.get("dodges", 0), _count.get("meals", 0),
			_player.health.health, _player.health.max_health, 0 if won else roundi(ends[0] * 100.0), roundi(by.mosse / maxf(by.arma + by.mosse + by.altro, 1.0) * 100.0), _at_door])
	quit(0)


func _king(map: Node) -> void:
	var meals := 0
	for slot in _player.inventory.slots:
		meals += slot.quantity if not slot.is_empty() and slot.item.heal > 0.0 else 0
	_at_door = "| alla porta vita %d%%, pasti %d, colpi presi %d" % [_player.health.health / _player.health.max_health * 100.0, meals, _count.hits]
	await super(map)


## Livello, re di prima, rune a caso fra quelle guadagnate, le mosse, un urlo a caso fra quelli già imparati, abito, arma e provviste.
func _dress() -> void:
	while _progress.level < _level:
		_progress.add(_progress.cost() - _progress.fame)
	for before in ORDER.slice(0, ORDER.find(_king_name)):
		_progress.beat_king(StringName("enemy_king_" + before))
	_take_gifts()
	_carve()
	root.get_node("Seasons").days = 2 if _moves else 0   # dalla seconda uscita Giro e Balzo si sanno (e non nevica)
	_progress.learn(StringName("galdr_" + SONGS[_king_name][_rng.randi() % SONGS[_king_name].size()]))   # va sul pulsante da sé
	for part in ["helmet", "coat", "bracers", "trousers", "boots"]:
		var piece := load("res://data/items/wear/wear_%s_%s.tres" % [part, _gear])
		_player.inventory.add_item(piece)
		_player.wear_item(piece)
	var weapon: Resource = load("res://data/items/weapons/weapon_%s.tres" % _weapon)
	_player.inventory.add_item(weapon)
	_player.hold_item(weapon)
	if _carried.is_empty():
		_carried = {con_salve_base = _food, con_bandage_base = _food, con_meat_roast = _food}
	for name: String in _carried:
		_player.inventory.add_item(load("res://data/items/consumables/%s.tres" % name), _carried[name])
	_player.health.damaged.connect(func(amount: float, _from: Vector3) -> void:
		_count.hits += 1
		_count.damage += amount)
