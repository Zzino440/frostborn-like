extends SceneTree
## Prova headless delle mosse dei nemici (EnemyData.moves, game/world/enemies/enemy_moves.gd): l'avviso a terra arriva almeno
## 0,7 s prima, il danno solo a chi sta dentro la forma quando scade, fermato o morto il colpo non arriva, si passa di fase e
## arriva la mossa nuova, lo scudo ferma davanti e non di lato, i compagni arrivano una volta, il freddo rallenta. E non si
## impara a memoria: tempi che cambiano, colpi in serie, i re addosso a chi si cura.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_moves.gd
## Esce con 0 se tutto passa (riga finale `MOVES ok`), 1 altrimenti.

const SAVE := "user://test_moves/character.json"
const FOLDER := "res://game/world/enemies/"
const DATA := "res://data/enemies/"
const DEAD := "res://data/crypts/dead/"
const CRYPT := "res://data/crypts/crypt_easy.tres"
const SHORTEST := 0.7                  ## secondi minimi di avviso di un colpo che si evita solo muovendosi
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
const CHASE := 1                       ## Enemy.State
const ATTACK := 2
const MELEE := 0                       ## EnemyMoveData.Shape
const SUMMON := 6
const RALLY := 7
const STEP := 8
const COMMON := 0                      ## EnemyData.Rank

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _enemies: Node3D
var _spot := Vector3.ZERO
var _inward := Vector3.ZERO
var _taken := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	await _start()
	_player.health.damaged.connect(func(amount: float, _from: Vector3) -> void: _taken += amount)

	_check_data()
	await _check_warning()
	await _check_stopped()
	await _check_charge()
	await _check_guard()
	await _check_friends()
	await _check_cold()
	await _check_phases()
	await _check_nameless()
	await _check_rhythm()
	await _check_strings()
	await _check_cure()

	print("MOVES ok" if _fails == 0 else "MOVES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Regole che valgono per ogni nemico, lette dai dati.
func _check_data() -> void:
	var short: Array[String] = []
	var silent: Array[String] = []
	var heavy: Array[String] = []
	var unseen: Array[String] = []
	var lost: Array[String] = []
	for sheet: Array in _sheets():
		var moves: Array = sheet[1]
		var plain := INF
		for move in moves:
			var name := "%s %s" % [sheet[0], move.id]
			if move.warning > 0.0 and move.warning < SHORTEST:
				short.append(name)
			if move.warning <= 0.0 and not move.shape in [MELEE, SUMMON, RALLY, STEP]:
				short.append(name)
			if move.shape != STEP and not move.sound and not move.impact_sound:
				silent.append(name)
			if move.phase > 1 and move.distance.x > 0.0:   # chi gli sta addosso non vedrebbe mai la mossa nuova della fase
				unseen.append(name)
			if move.shape == MELEE and move.warning <= 0.0:
				plain = minf(plain, move.damage)
			var none: Array = move.then.filter(func(id: StringName) -> bool: return not moves.any(func(m: Resource) -> bool: return m.id == id and not m.on_threat and m.phase <= move.last_phase))
			if not none.is_empty() and (not sheet[2] or none.size() == move.then.size()):      # un corpo delle cripte dice anche quelle che ha solo qualcuno
				lost.append("%s → %s" % [name, none])
		for move in moves:
			if move.warning <= 0.0 and move.damage > plain * 1.31 and not move.shape in [SUMMON, RALLY, STEP]:   # un colpo più pesante del colpo normale si annuncia sempre
				heavy.append("%s %s" % [sheet[0], move.id])
	_check(short.is_empty(), "ogni colpo da evitare muovendosi si annuncia almeno %.1f s prima %s" % [SHORTEST, short])
	_check(silent.is_empty(), "ogni mossa si sente %s" % [silent])
	_check(heavy.is_empty(), "nessun colpo pesante senza avviso %s" % [heavy])
	_check(unseen.is_empty(), "le mosse di una fase nuova si vedono anche standogli addosso %s" % [unseen])
	_check(lost.is_empty(), "chi continua lo fa con una mossa che ha %s" % [lost])


## Chi si controlla: [nome, mosse, è di una cripta]. Un corpo delle cripte si guarda una volta per morto che lo usa, con le mosse che gli dà (CryptDead).
func _sheets() -> Array:
	var out := []
	var buried := {}                   # scheda del corpo → morti che lo usano
	for file in ResourceLoader.list_directory(DEAD):
		var who: Resource = load(DEAD + file)
		var body: Node = load(CRYPT).bodies[who.build].instantiate()
		buried.get_or_add(body.data, []).append(who)
		body.free()
	for file in ResourceLoader.list_directory(DATA):
		var data: Resource = load(DATA + file)
		var own: Array = data.moves.duplicate()
		if data.death_move:
			own.append(data.death_move)
		if not buried.has(data):
			out.append([data.display_name, own, false])
		for who: Resource in buried.get(data, []):
			var moves := own.duplicate()
			for given: Resource in who.moves:
				var move: Resource = given.duplicate()
				move.damage *= data.attack.damage      # là il danno è una quota del colpo normale
				moves.append(move)
			out.append([who.title, moves, true])
	return out


## Il cerchio del draugr con l'ascia: dentro prende tutto, uscendo in tempo niente.
func _check_warning() -> void:
	var enemy := await _spawn("draugr_axe", 2.0)
	var slam := _move(enemy, &"slam")
	enemy.state = ATTACK
	enemy._moves.start(slam)
	await _frames(10)
	_check(_warnings().size() == 1 and _taken == 0.0, "l'avviso c'è, il danno no")
	var ahead: Vector3 = enemy.global_position + enemy.global_basis.z * slam.ahead
	_place(ahead)
	await _frames(int(slam.warning * 60.0) + 4)
	_check(is_equal_approx(_taken, slam.damage), "dentro il cerchio allo scadere: %d danni" % _taken)
	await _until_free(enemy)
	_taken = 0.0
	enemy.state = ATTACK
	enemy._moves.start(slam)
	await _frames(20)
	_place(enemy.global_position + _inward * (slam.ahead + slam.reach + 1.2))
	await _frames(int(slam.warning * 60.0))
	_check(_taken == 0.0, "uscito in tempo: niente danni")
	_clear()


## Fermato (Urlo, Radici) o abbattuto mentre sta per colpire: l'avviso sparisce e il colpo non arriva.
func _check_stopped() -> void:
	for how: String in ["fermato", "abbattuto"]:
		var enemy := await _spawn("draugr_axe", 1.6)
		var slam := _move(enemy, &"slam")
		enemy.state = ATTACK
		enemy._moves.start(slam)
		await _frames(30)
		if how == "fermato":
			enemy.hold(1.5)
		else:
			enemy.health.damage(1.0e6, _player.global_position)
		await _frames(int(slam.warning * 60.0))
		_check(_taken == 0.0 and _warnings().is_empty(), "%s durante l'avviso: il colpo non arriva" % how)
		_clear()


## Carica: segue la striscia annunciata, prende una volta sola chi c'è dentro, e di lato passa via.
func _check_charge() -> void:
	var bear := await _spawn("bear", 5.0)
	var charge := _move(bear, &"charge")
	bear.state = ATTACK
	bear._moves.start(charge)
	await _frames(int((bear._moves.lead + charge.reach / charge.speed) * 60.0) + 6)
	_check(is_equal_approx(_taken, charge.damage), "la carica prende una volta sola: %d danni" % _taken)
	_clear()
	bear = await _spawn("bear", 5.0)
	bear.state = ATTACK
	bear._moves.start(charge)
	await _frames(20)
	var from := bear.global_position
	_place(_player.global_position + _inward.rotated(Vector3.UP, PI * 0.5) * 2.6)
	await _frames(int((bear._moves.lead + charge.reach / charge.speed) * 60.0))
	_check(_taken == 0.0 and bear.global_position.distance_to(from) > 4.0, "spostandosi di lato passa via (%.1f m)" % bear.global_position.distance_to(from))
	_clear()
	bear = await _spawn("bear", 5.0)           # un passo appena fuori dal bordo basta: la striscia non mente
	bear.state = ATTACK
	bear._moves.start(charge)
	await _frames(20)
	_place(_player.global_position + _inward.rotated(Vector3.UP, PI * 0.5) * (charge.width * 0.5 + 0.2))
	await _frames(int((bear._moves.lead + charge.reach / charge.speed) * 60.0))
	_check(_taken == 0.0, "appena fuori dalla striscia non prende (%d danni)" % _taken)
	_clear()


## Lo scudo del guardiano: poco danno davanti, pieno alle spalle e mentre è scoperto.
func _check_guard() -> void:
	var guard := await _spawn("undead_guard", 1.6)
	guard._cooldown = 60.0                    # in guardia: non colpisce
	await _frames(20)
	var front := _hurt(guard, 40.0)
	_check(is_equal_approx(front, 40.0 * (1.0 - guard.data.guard)), "scudo davanti: 40 diventa %.0f" % front)
	_place(guard.global_position - guard.global_basis.z * 1.6)
	await physics_frame
	_check(is_equal_approx(_hurt(guard, 40.0), 40.0), "alle spalle lo scudo non c'è")
	_place(guard.global_position + guard.global_basis.z * 1.6)
	guard.state = ATTACK
	guard._moves.start(_move(guard, &"cut"))
	for i in 90:                               # il colpo è arrivato: finché non torna in guardia è scoperto
		if guard._moves.is_open():
			break
		await physics_frame
	_check(guard._moves.is_open() and is_equal_approx(_hurt(guard, 40.0), 40.0), "dopo il colpo è scoperto")
	guard._end_move()
	guard._cooldown = 60.0
	await _frames(3)
	var again := _hurt(guard, 40.0)
	guard.hold(1.0)
	_check(again < 40.0 and is_equal_approx(_hurt(guard, 40.0), 40.0), "tenuto fermo lo scudo gli cade (prima %.0f)" % again)
	_clear()


## Il capobranco ferito chiama un lupo, una volta sola.
func _check_friends() -> void:
	var alpha := await _spawn("wolf_alpha", 6.0)
	alpha.health.damage(alpha.health.max_health * 0.4, _player.global_position)
	for i in 60 * 8:
		await physics_frame
		_player.health.reset()
		if not _company(alpha).is_empty():
			break
	_check(_company(alpha).size() == 1, "ferito, il capobranco chiama un lupo")
	_check(_company(alpha).all(func(n: Node) -> bool: return n.is_fighting()), "arriva già in caccia")
	for wolf in _company(alpha):
		wolf.free()
	for i in 60 * 6:
		await physics_frame
	_check(_company(alpha).is_empty(), "e non chiama più")
	_clear()


## Attorno al draugr di brina si va piano; il cerchio è suo e sparisce con lui.
func _check_cold() -> void:
	var frost := await _spawn("draugr_frost", 1.5)
	frost._cooldown = 60.0
	await _frames(40)
	_check(_player.stats.has_buff(&"chilled"), "vicino al draugr di brina si va piano")
	_check(frost._aura != null and frost._aura.visible, "il suo cerchio si vede")
	frost.health.damage(1.0e6, _player.global_position)
	await _frames(2)
	_check(frost._aura == null and _warnings().size() == 1, "abbattuto: il cerchio sparisce e lo scoppio si annuncia")
	_place(_player.global_position + _inward * 6.0)
	await _frames(int(frost.data.death_move.warning * 60.0) + 10)
	_check(_taken == 0.0, "allontanandosi lo scoppio non prende")
	_clear()


## Il re sotto metà vita: fase 2, la mossa nuova subito, ritmo più svelto e gli stessi danni.
func _check_phases() -> void:
	var king := await _spawn("king_hunter", 4.0)
	var limit: float = king.data.phases[0]
	king.health.damage(king.health.max_health * (1.0 - limit) + 1.0, _player.global_position)
	_check(king._moves.phase == 2, "sotto il %d%% passa alla fase 2" % roundi(limit * 100.0))
	var first := &""
	for i in 60 * 6:
		await physics_frame
		_player.health.reset()
		if king._moves.current and king._moves.current.phase == 2:
			first = king._moves.current.id
			break
	_check(first == &"charges", "e fa vedere la mossa nuova (%s)" % first)
	_check(king.data.phase_pace < 1.0, "ritmo ×%.2f, stessi danni" % king.data.phase_pace)
	king._set_state(3)                         # torna indietro (il PG è scappato): da capo
	king.global_position = king.home
	_place(_spot + _inward * 24.0)
	await _frames(30)
	_check(king._moves.phase == 1 and king.health.health == king.health.max_health, "tornato al suo posto: vita piena, fase 1")
	_clear()


## Il Senza Nome: scarta i colpi veri del PG e grida solo l'urlo che il PG ha sul pulsante.
func _check_nameless() -> void:
	var king := await _spawn("king_nameless", 2.0)
	var progress: Node = root.get_node("Progress")
	var before: Array = progress.slots.duplicate()
	progress.slots.assign([&""])
	king._moves.advance(60.0)                  # le prime volte sono sfalsate di qualche secondo: qui sono tutte pronte
	var songs: Array = king.data.moves.filter(func(m: Resource) -> bool: return m.song != &"")
	var fits := func(m: Resource) -> bool: return king._moves._fits(m, (m.distance.x + m.distance.y) * 0.5, false)
	_check(songs.size() == 5 and not songs.any(fits), "col pulsante vuoto non grida (%d urli)" % songs.size())
	var own := true
	for song in songs:
		progress.slots.assign([song.song])
		own = own and songs.filter(fits) == [song]
	_check(own, "con un urlo sul pulsante grida quello e nessun altro")
	progress.slots.assign(before)
	_player.hold_item(load("res://data/items/weapons/weapon_sword_steel.tres"))
	_player.attacking = true
	var stepped := false
	for i in 60 * 8:
		await physics_frame
		_player.health.reset()
		stepped = stepped or (king._moves.current != null and king._moves.current.id == &"side_step")
	_player.attacking = false
	_check(stepped, "scarta di lato mentre il PG lo colpisce")
	_clear()
	for song in songs.filter(func(m: Resource) -> bool: return m.shape != 6 and m.fx == null):   # 6 = SUMMON
		king = await _spawn("king_nameless", 2.0)
		_taken = 0.0
		king.state = ATTACK
		king._moves.start(song)
		var seen := false
		while king._moves.current == song:
			await physics_frame
			seen = seen or _main.map.get_children().any(func(n: Node) -> bool: return n.get(&"only_look") == true)
		_check(seen and is_equal_approx(_taken, song.damage * song.count), "%s: si vede come l'urlo, il male lo fa solo il colpo (%d danni)" % [song.id, _taken])
		_clear()


## Contare non basta: l'avviso dura ogni volta un poco diverso (mai meno di SHORTEST), un colpo in mischia ogni tanto resta
## trattenuto, e la pausa prima del prossimo cambia.
func _check_rhythm() -> void:
	var axe := await _spawn("draugr_axe", 1.6)
	axe.set_physics_process(false)
	var times := {slam = [], swing = []}
	for id: String in times:
		for i in 80:
			axe._moves.start(_move(axe, StringName(id)))
			times[id].append(axe._moves.lead)
			axe._moves.cancel()
	_check(times.slam.min() >= SHORTEST and times.slam.max() - times.slam.min() > 0.1, "l'avviso cambia, da %.2f a %.2f s" % [times.slam.min(), times.slam.max()])
	var quick: float = _move(axe, &"swing").lead()
	var held: int = times.swing.filter(func(s: float) -> bool: return s > quick + 0.2).size()
	_check(held > 8 and held < 45 and times.swing.min() >= quick, "il fendente resta trattenuto %d volte su 80" % held)
	_clear()
	var wolf := await _spawn("wolf", 1.2)
	wolf.set_physics_process(false)
	var pauses: Array[float] = []
	for i in 80:
		var bite := _move(wolf, &"bite")
		wolf.state = ATTACK
		wolf._moves.start(bite)
		wolf._end_move()
		pauses.append(wolf._cooldown + bite.recover)
	_check(pauses.min() > 0.0 and pauses.max() - pauses.min() > 0.4, "il lupo rimorde dopo %.1f–%.1f s" % [pauses.min(), pauses.max()])
	_clear()


## Finito un colpo può attaccarne un altro: uno in più in prima fase, due in seconda, e alla fine resta scoperto più a lungo.
## Schivato si ferma lì; un re no.
func _check_strings() -> void:
	for one: String in ["raider_chief", "king_hunter"]:
		var foe := await _spawn(one, 1.6)
		var swing := _move(foe, &"swing")
		var usual: float = swing.then_chance
		swing.then_chance = 1.0
		var first := await _string(foe, swing)
		_check(first.row == 2 and first.rest > swing.recover, "%s: due colpi di fila, poi scoperto %.1f s (da solo %.1f)" % [one, first.rest, swing.recover])
		foe._moves.phase = 2
		foe._moves._ready_at.clear()
		var second := await _string(foe, swing)
		_check(second.row == 3 or second.ids[-1] != &"swing", "%s: in seconda fase %s" % [one, " → ".join(second.ids)])
		foe._moves.phase = 1
		var dodged := await _string(foe, swing, true)
		_check(dodged.row == (2 if foe.data.rank == 3 else 1), "%s: schivato, %d di fila" % [one, dodged.row])   # 3 = EnemyData.Rank.BOSS
		swing.then_chance = usual
		_clear()


## Dà `move` e lo segue finché non ha finito: quante di fila, quali, quanto resta scoperto alla fine.
func _string(foe: Node3D, move: Resource, dodge := false) -> Dictionary:
	var out := {row = 0, ids = [], rest = 0.0}
	_place(_spot + _inward * 1.6)
	foe.global_position = _spot
	foe._held = 0.0
	foe.state = ATTACK
	foe._moves.start(move)
	for i in 60 * 12:
		await physics_frame
		_player.health.reset()
		if foe._moves.current == null:
			break
		if foe._moves._row + 1 > out.row:
			out.row = foe._moves._row + 1
			out.ids.append(foe._moves.current.id)
		out.rest = foe._moves._rest
		if dodge and foe._moves.is_open():
			dodge = false
			foe.overreach()
	return out


## Curarsi davanti a un re che sta aspettando: gli va addosso subito. A colpo partito non cambia niente.
func _check_cure() -> void:
	var king := await _spawn("king_hunter", 4.0)
	king.hunt()
	king._cooldown = 3.0
	_player.cured.emit(0.0)
	_check(king._cooldown > 2.9, "la cura che torna pronta non lo muove")
	_player.cured.emit(6.0)
	_check(king._cooldown < 0.3, "chi si cura se lo trova addosso (fra %.2f s)" % king._cooldown)
	king.state = ATTACK
	king._cooldown = 3.0
	_player.cured.emit(6.0)
	_check(king._cooldown > 2.9, "mentre colpisce no: è il momento buono")
	_clear()


# --- attrezzi -------------------------------------------------------------

func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	Engine.max_fps = 0
	_enemies = _main.map.get_node("Enemies")
	_main.map.get_node("FirstWolves").bring_back()   # partita nuova: arrivano solo alla prima arma
	_spot = _enemies.get_node("Wolf1").global_position
	_inward = Vector3(-_spot.x, 0.0, -_spot.z).normalized()
	for wolf in _enemies.get_children():
		wolf.free()


## Un nemico al suo posto, già in caccia, col PG davanti a `away` metri.
func _spawn(scene: String, away: float) -> Node3D:
	var enemy: Node3D = load(FOLDER + scene + ".tscn").instantiate()
	_enemies.add_child(enemy)
	enemy.global_position = _spot
	enemy.home = _spot
	enemy.rotation.y = atan2(_inward.x, _inward.z)
	_player.health.max_health = 100000.0
	_player.health.reset()
	_place(_spot + _inward * away)
	await _frames(3)
	if enemy._moves:
		enemy._moves.cancel()                  # niente mosse sue mentre la prova prepara la propria
	enemy.state = CHASE
	enemy._cooldown = 0.5
	_taken = 0.0
	return enemy


func _move(enemy: Node3D, id: StringName) -> Resource:
	return enemy.data.moves.filter(func(m: Resource) -> bool: return m.id == id)[0]


func _until_free(enemy: Node3D) -> void:
	while enemy._moves.current:
		await physics_frame


func _hurt(enemy: Node3D, amount: float) -> float:
	var before: float = enemy.health.health
	enemy.health.damage(amount, _player.global_position)
	return before - enemy.health.health


func _warnings() -> Array:
	return _enemies.get_children().filter(func(n: Node) -> bool: return n.has_method(&"covers") and n.is_processing())


func _company(chief: Node3D) -> Array:
	return _enemies.get_children().filter(func(n: Node) -> bool: return n != chief and n.has_method(&"wake") and n.health.is_alive())


func _clear() -> void:
	for n in _enemies.get_children():
		n.free()
	_taken = 0.0


func _place(at: Vector3) -> void:
	at.y = _main.map.terrain.data.get_height(at) + 0.05
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
