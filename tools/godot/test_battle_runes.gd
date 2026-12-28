extends SceneTree
## Prova headless delle rune che valgono nello scontro (docs/progression.md → «Rune»): ognuna misurata da sola su un nemico
## vero o sul PG, con e senza, poi il peso dei colpi, la cura che vuole un attimo e quella dopo che fa aspettare, i fatti che lo
## schermo racconta.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_battle_runes.gd
## Deve dare `BATTLE RUNES ok`.

const SAVE := "user://test_battle_runes/character.json"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _progress: Node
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
	_sword = load("res://data/items/weapons/weapon_sword_steel.tres")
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
	await _given()
	await _taken()
	await _life_and_songs()
	await _weight()
	await _eating()
	await _next_cure()
	print("BATTLE RUNES ok" if _fails == 0 else "BATTLE RUNES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Colpi dati: Tiwaz, Laguz, Mannaz, Dagaz, Othala.
func _given() -> void:
	var base: float = _sword.attack.damage * _sword.action.power   # il primo colpo della sua catena
	var wolf := await _foe("wolf")
	_carve([])
	_check(is_equal_approx(await _blow(wolf), base), "senza rune il colpo fa %.0f" % base)
	_carve([&"rune_othala"])
	_check(is_equal_approx(await _blow(wolf), base * 1.15), "Othala: +15%")
	_carve([&"rune_mannaz"])
	_check(is_equal_approx(await _blow(wolf), base), "Mannaz: niente contro un lupo")
	var draugr := await _foe("draugr")
	wolf.queue_free()
	_check(is_equal_approx(await _blow(draugr), base * 1.2), "Mannaz: +20% contro chi cammina su due piedi")
	_carve([&"rune_tiwaz"])
	await _frames(200)                   # serie nuova
	var blows: Array[float] = []
	for i in 6:
		blows.append(snappedf(await _blow(draugr) / base, 0.01))
	_check(str(blows) == "[1.0, 1.0, 1.6, 1.0, 1.0, 1.6]", "Tiwaz: ogni terzo colpo di fila +60%% (%s)" % [blows])
	await _blow(draugr)
	await _blow(draugr)
	await _frames(200)
	_check(is_equal_approx(await _blow(draugr), base), "Tiwaz: dopo una pausa la serie riparte")
	_carve([&"rune_laguz"])
	_player.dodge()
	await _frames(50)
	_player.runes._counter = 0.0       # se il draugr stava colpendo c'è anche il contrattacco: qui si guarda solo Laguz
	_check(is_equal_approx(await _blow(draugr), base * 1.6) and is_equal_approx(await _blow(draugr), base), "Laguz: solo il colpo dopo la schivata +60%")
	draugr.queue_free()
	_carve([&"rune_dagaz"])
	var sleepy := await _foe("draugr")
	sleepy.state = 0                     # Enemy.State.IDLE: non ha ancora visto nessuno
	sleepy.set_physics_process(false)
	_check(is_equal_approx(await _blow(sleepy, false), base * 3.0), "Dagaz: di sorpresa il triplo")
	sleepy.set_physics_process(true)
	await _frames(5)
	_check(is_equal_approx(await _blow(sleepy), base), "Dagaz: poi ti ha visto")
	sleepy.queue_free()
	await _frames(3)


## Colpi subiti: Naudiz, Isa, Algiz, Hagalaz, Perthro.
func _taken() -> void:
	var health: Node = _player.health
	_carve([&"rune_naudiz"])
	_check(is_equal_approx(_hurt(10.0), 10.0), "Naudiz: sopra il 35% niente")
	health.health = health.max_health * 0.3
	_check(is_equal_approx(_hurt(10.0, false), 7.0), "Naudiz: sotto il 35% subisci il 30% in meno")
	_carve([&"rune_isa"])
	health.reset()
	var hits: Array[float] = []
	for i in 6:
		hits.append(snappedf(_hurt(10.0), 0.1))
	_check(str(hits) == "[10.0, 9.2, 8.4, 7.6, 6.8, 6.8]", "Isa: ogni colpo indurisce, fino a −32%% (%s)" % [hits])
	await _frames(380)
	_check(is_equal_approx(_hurt(10.0), 10.0), "Isa: dopo 6 s torna com'era")
	_player.stats.clear_buffs()
	_carve([&"rune_algiz"])
	await _until_dodge()
	_player.dodge()
	await _frames(35)
	_check(is_equal_approx(_hurt(10.0), 6.0), "Algiz: dopo la schivata il 40% in meno")
	await _frames(120)
	_check(is_equal_approx(_hurt(10.0), 10.0), "Algiz: dopo 2 s è finito")
	_carve([&"rune_hagalaz"])
	var wolf := await _foe("wolf")
	health.damage(5.0, wolf.global_position, wolf)
	_check(wolf._slow_left > 1.5 and is_equal_approx(wolf._slow_factor, 0.5), "Hagalaz: chi colpisce va a metà velocità per 2 s")
	wolf.queue_free()
	_carve([&"rune_perthro"])
	load("res://game/systems/events/game_events.gd").place_entered.emit(_main.place)
	health.reset()
	_check(_hurt(10000.0, false) > 0.0 and health.is_alive() and is_equal_approx(health.health, 1.0), "Perthro: il colpo mortale lascia in piedi")
	_check(health.invulnerable, "Perthro: e per un attimo niente ti tocca")
	await _frames(100)
	Engine.time_scale = 1.0
	health.health = 50.0
	_player.runes._stood = true
	_check(not _player.runes.last_stand(), "Perthro: una volta sola a uscita")
	load("res://game/systems/events/game_events.gd").place_entered.emit(_main.place)
	_check(_player.runes.last_stand(), "Perthro: alla prossima uscita di nuovo")
	await _frames(100)
	health.reset()


## Sowilo, Berkano, Ehwaz, Ingwaz.
func _life_and_songs() -> void:
	var health: Node = _player.health
	var foe := await _foe("wolf")
	_carve([&"rune_sowilo"])
	health.health = 50.0
	foe.health.damage(10000.0, _player.global_position)
	_check(is_equal_approx(health.health, 56.0), "Sowilo: un nemico abbattuto rende 6 di vita (%.1f)" % health.health)
	_carve([&"rune_berkano"])
	health.health = 50.0
	_player.cure(20.0)
	_check(is_equal_approx(health.health, 77.0), "Berkano: 20 di cura diventano 27 (%.1f)" % health.health)
	_carve([])
	await _until_dodge()
	_player.dodge()
	_check(is_equal_approx(_player.dodge_left(), 1.2), "schivata ogni 1,2 s")
	_carve([&"rune_ehwaz"])
	await _until_dodge()
	_player.dodge()
	_check(is_equal_approx(_player.dodge_left(), 0.8), "Ehwaz: ogni 0,8 s")
	await _frames(60)
	_check(is_equal_approx(_player.runes.recharge(20.0), 20.0), "un galdr da 20 s torna in 20")
	_carve([&"rune_ingwaz"])
	_check(is_equal_approx(_player.runes.recharge(20.0), 15.0), "Ingwaz: in 15")
	_carve([])
	foe.queue_free()
	health.reset()
	await _frames(3)


## Il colpo pesante spinge e ferma un attimo un nemico comune; un re non si muove.
func _weight() -> void:
	var foe := await _foe("draugr")
	var before := _gap(foe)
	Melee.stagger(foe, Vector3.FORWARD, 1.0)
	_check(foe._held > 0.0, "colpo pesante: il nemico resta fermo un attimo")
	await _frames(20)
	_check(_gap(foe) > before + 0.4, "e viene spinto (%.2f → %.2f m)" % [before, _gap(foe)])
	foe.queue_free()
	var king := await _foe("king_hunter")
	Melee.stagger(king, Vector3.FORWARD, 1.0)
	_check(king._held <= 0.0 and king._push == Vector3.ZERO, "un re non si muove")
	king.queue_free()
	await _frames(3)


## Mangiare nello scontro: il gesto dura mezzo secondo, una schivata prima lo annulla e il pezzo resta; a vita piena no.
func _eating() -> void:
	var health: Node = _player.health
	var meat: Resource = load("res://data/items/resources/res_meat_wolf.tres")
	_player.inventory.clear()
	_player.inventory.add_item(meat, 2)
	health.reset()
	_check(not _player.use_item(meat) and _player.inventory.has_item(meat, 2), "a vita piena non si mangia")
	health.health = 40.0
	_check(_player.use_item(meat), "ferito: comincia a mangiare")
	_check(is_equal_approx(health.health, 40.0) and _player.inventory.has_item(meat, 2), "il pezzo non sparisce subito")
	await _frames(8)
	_player.dodge()
	await _frames(60)
	_check(_player.inventory.has_item(meat, 2) and is_equal_approx(health.health, 40.0), "schivando il boccone resta nello zaino")
	await _until_dodge()
	health.health = 40.0
	_player.use_item(meat)
	await _frames(40)
	_check(health.health < 40.0 + meat.heal * 0.5 and health.mending() > meat.heal * 0.5 and not _player.inventory.has_item(meat, 2), "a gesto finito ne toglie uno e la vita comincia a tornare (%.0f, ne arrivano ancora %.0f)" % [health.health, health.mending()])
	await _frames(20)
	_check(_player.is_free(), "e torna libero")
	await _frames(ceili(meat.heal_time * 60.0))
	_check(is_equal_approx(health.health, 40.0 + meat.heal) and health.mending() == 0.0, "in %.0f secondi ne rende %.0f (%.1f)" % [meat.heal_time, meat.heal, health.health])
	# Due di fila si mettono in coda: durano il doppio, non fanno più in fretta
	health.health = 20.0
	health.mend(30.0, 3.0)
	health.mend(30.0, 3.0)
	await _frames(180)
	_check(absf(health.health - 50.0) < 2.0, "due cure insieme: dopo 3 secondi è arrivata solo la prima (%.1f)" % health.health)
	await _frames(200)
	_check(is_equal_approx(health.health, 80.0), "poi la seconda (%.1f)" % health.health)
	# Chi si sta già curando abbastanza non spreca un altro boccone; un colpo non ferma la cura, la morte sì
	_player.inventory.add_item(meat, 2)
	health.health = health.max_health - 10.0
	health.mend(12.0, 3.0)
	_check(not _player.can_use_now(meat) and _player.why_not(meat).contains("già curando"), "con abbastanza vita in arrivo non si mangia: «%s»" % _player.why_not(meat))
	health.health = 50.0
	health.mend(30.0, 3.0)
	health.damage(5.0, _player.global_position)
	_check(health.mending() > 30.0, "un colpo non ferma la cura")
	health.reset()
	var other: Node = load("res://game/systems/combat/health.gd").new()
	root.add_child(other)
	other.health = 50.0
	other.mend(30.0, 3.0)
	other.damage(1000.0)
	await _frames(30)
	_check(other.mending() == 0.0 and not other.is_alive(), "la morte sì")
	other.queue_free()


## Fra una cura e l'altra: finché qualcuno gli dà la caccia si aspetta (Player.CURE_EVERY), fuori dagli scontri no. Ogni cura
## rende più di quella prima, e la pozione rende subito.
func _next_cure() -> void:
	var health: Node = _player.health
	var cures: Array = ["salve_base", "bandage_base", "potion_frost"].map(func(n: String) -> Resource: return load("res://data/items/consumables/con_%s.tres" % n))
	var bandage: Resource = cures[1]
	var brew: Resource = load("res://data/items/consumables/con_brew_berserker.tres")
	var slots: Control = _main.get_node("Hud").find_children("*", "HBoxContainer", true, false).filter(func(n: Node) -> bool: return n.has_method(&"fits"))[0]
	_check(cures[0].heal * 3.0 <= bandage.heal and bandage.heal * 1.4 <= cures[2].heal, "ogni cura rende molto più di quella prima: %s" % [cures.map(func(c: Resource) -> float: return c.heal)])
	health.reset()
	_player.inventory.clear()
	_player.inventory.add_item(bandage, 5)
	_player.inventory.add_item(cures[2], 1)
	_player.inventory.add_item(brew, 1)
	var told := []
	var tell := func(wait: float) -> void: told.append(wait)
	_player.cured.connect(tell)
	health.health = 10.0
	_player.use_item(bandage)
	await _frames(45)
	_check(_player.cure_left() == 0.0 and told.is_empty() and _player.can_use_now(bandage), "senza nemici addosso un'altra benda si usa subito")
	var foe := await _foe("wolf")
	foe.set_physics_process(false)       # gli dà la caccia, ma resta dov'è
	foe.state = 2
	_check(_player._hunted(INF), "un lupo gli dà la caccia")
	health._stop_mending()
	health.health = 10.0
	await _until_dodge()
	_player.use_item(bandage)
	await _frames(45)
	_check(told == [_player.CURE_EVERY] and _player.cure_left() > _player.CURE_EVERY - 1.0 and slots.is_processing(), "nello scontro la prossima fra %.1f s, e gli slot lo mostrano" % _player.cure_left())
	_check(not _player.can_use_now(cures[2]) and _player.why_not(cures[2]).contains("Un'altra cura fra"), "nemmeno la pozione: «%s»" % _player.why_not(cures[2]))
	_check(_player.can_use_now(brew), "un infuso che non cura sì")
	await _frames(ceili(_player.CURE_EVERY * 60.0))
	_check(_player.cure_left() == 0.0 and told == [_player.CURE_EVERY, 0.0] and not slots.is_processing(), "passata l'attesa torna")
	health._stop_mending()
	health.health = 10.0
	_player.use_item(cures[2])
	await _frames(40)
	_check(health.health >= minf(10.0 + cures[2].heal, health.limit()) - 0.1 and health.mending() == 0.0, "la pozione rende %.0f di vita subito (%.0f)" % [cures[2].heal, health.health])
	_check(_player.cure_left() > 0.0, "e poi si aspetta di nuovo")
	foe.queue_free()
	await _frames(3)
	_check(_player.cure_left() == 0.0, "finito lo scontro non si aspetta più")
	_player.cured.disconnect(tell)
	health.reset()


# --- attrezzi -------------------------------------------------------------

func _carve(ids: Array) -> void:
	_progress.carved.assign(ids)
	_progress._recount()
	_progress.changed.emit()


## Un colpo di spada nudo su `foe`, senza aspettare la clip: quello che fa `_melee_hit`. Torna il danno dato.
func _blow(foe: Node3D, awake := true) -> float:
	foe.global_position = _player.global_position - _player.visual.global_basis.z * 1.2
	if awake and foe.unaware():
		foe.state = 1                      # Enemy.State.CHASE
	foe.health.max_health = 100000.0
	foe.health.reset()
	await _frames(1)
	_player.held = _sword
	_player._blow = _sword.action
	_player._melee_hit(_sword)
	var dealt: float = foe.health.max_health - foe.health.health
	await _frames(4)
	_player.held = null
	_player.held_wear = 0.0
	_player.health.reset()
	Engine.time_scale = 1.0
	return dealt


## Quanto di un colpo passa al PG; `heal` = prima torna a vita piena.
func _hurt(amount: float, heal := true) -> float:
	if heal:
		_player.health.reset()
	var before: float = _player.health.health
	_player.health.damage(amount, _player.global_position + Vector3.RIGHT * 30.0)
	return before - _player.health.health


## Un nemico vero davanti al PG che non colpisce (l'attesa fra due colpi non finisce mai).
func _foe(kind: String) -> Node3D:
	_player.global_position = _start_at
	_player.velocity = Vector3.ZERO
	var foe: Node3D = load("res://game/world/enemies/%s.tscn" % kind).instantiate()
	_main.map.add_child(foe)
	foe.global_position = _start_at + Vector3(0.0, 0.0, -1.2)
	foe.home = foe.global_position
	foe.set_physics_process(kind != "wolf")
	foe.data = foe.data.duplicate()
	foe.data.detect_range = 0.0
	await _frames(2)
	return foe


func _gap(foe: Node3D) -> float:
	var to := foe.global_position - _player.global_position
	return Vector2(to.x, to.z).length()


func _until_dodge() -> void:
	for i in 240:
		if _player.dodge_left() <= 0.0 and _player.is_free():
			return
		await physics_frame


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
