extends SceneTree
## Prova e misura dei colpi dei nemici (docs/combat.md → «I colpi dei nemici»), nemico per nemico, contro un PG mosso dalla
## prova: fermo (deve prenderli tutti), che schiva o se ne va in tempo (nessuno), che gira attorno, che si allontana e si
## ferma. Conta anche i fotogrammi persi fra la corsa e il colpo, gli scatti di direzione, le distanze, il gruppo di quattro.
##   timeout 170 godot --headless --fixed-fps 60 --path . --script tools/godot/test_blows.gd [-- wolf,draugr] [--measure]
## Senza nomi: tutti. `--measure` = stampa i numeri e basta (per confrontare prima e dopo). Riga finale `BLOWS ok`.

const FOLDER := "res://game/world/enemies/"
const ALL: Array[String] = ["wolf", "wolf_black", "wolf_alpha", "wolf_frost", "draugr", "draugr_frost", "raider", "undead_guard", "bear", "draugr_axe",
	"raider_chief", "guard_chief", "lord", "king_hunter", "king_nameless", "gatekeeper"]
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
## Fin dove arriva davvero la punta (muso, pugno, lama) all'istante dell'impatto: metri davanti al centro, misurati sui modelli.
const TIPS := {wolf = 1.2, wolf_black = 1.38, wolf_alpha = 1.73, wolf_frost = 1.5, draugr = 1.4, draugr_frost = 1.4, raider = 1.78, undead_guard = 1.78, bear = 1.39,
	draugr_axe = 2.71, raider_chief = 2.62, guard_chief = 2.75, lord = 1.6, gatekeeper = 1.7}
const CHASE := 1                       ## Enemy.State
const ATTACK := 2
const WALK := 3.2                      ## passo del PG (Player.speed)
const ROLL := 6.6                      ## Player.DODGE_SPEED, per 0,5 s
const LATE := 0.09                     ## secondi attorno all'impatto in cui il danno è di quel colpo
const LIFE := 1.0e6                    ## vita del PG: qui non deve cadere mai
const NEAR := 1.6                      ## metri di centro a centro oltre la portata d'inizio in cui «è addosso»

var _fails := 0
var _measure := false
var _main: Node
var _player: CharacterBody3D
var _enemies: Node3D
var _data: Object
var _spot := Vector3.ZERO
var _hurts: Array[float] = []          ## istanti dei danni presi
var _taken := 0.0
var _over := 0.0                       ## colpi presi con la punta ancora lontana dal bordo del PG: quanto, al massimo (m)
var _foe: Node3D
var _now := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var names := ALL.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg == "--measure":
			_measure = true
		else:
			names = ALL.filter(func(n: String) -> bool: return n in arg.split(",")) if arg != "" else names
	seed(7)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_blows/character.json"
	save_game.enabled = false
	await _start()
	_player.health.damaged.connect(func(amount: float, _from: Vector3) -> void:
		_hurts.append(_now)
		if is_instance_valid(_foe) and (_foe._moves == null or (_foe._moves.current and _foe._moves.current.shape == 0 and _foe._moves.current.warning <= 0.0)):
			_over = maxf(_over, Vector2(_foe.global_position.x - _player.global_position.x, _foe.global_position.z - _player.global_position.z).length() - 0.3 - TIPS.get(String(_foe.data.id).trim_prefix("enemy_"), 99.0))
		_taken += amount)
	print("%-14s | fermo: presi  danno/s | schiva | via    | gira   | attesa(f) fermo%% | giro max  ultimi | dist min | clip/10s" % "")
	for id in names:
		await _measure_one(id)
	for id: String in ["wolf", "draugr"]:
		if id in names:
			await _group(id)
	print("BLOWS ok" if _fails == 0 else "BLOWS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _measure_one(id: String) -> void:
	_over = -9.0
	var still := await _fight(id, &"still", 24.0)
	var roll := await _fight(id, &"roll", 16.0)
	var leave := await _fight(id, &"leave", 16.0)
	var around := await _fight(id, &"around", 16.0)
	var kite := await _fight(id, &"kite", 16.0)
	print("%-14s | %3d/%-3d  %6.1f | %2d/%-3d | %2d/%-3d | %2d/%-3d | %5.1f %5.0f%%   | %5.1f° %5.1f°  | %.2f m  | %.0f / %.0f | oltre %.2f m" % [id, still.hit, still.blows, still.damage / 24.0,
			roll.hit, roll.blows, leave.hit, leave.blows, around.hit, around.blows, kite.wait, kite.idle * 100.0, maxf(still.turn, around.turn), around.late_turn,
			minf(still.near, around.near), still.swaps / 2.4, kite.swaps / 1.6, _over])
	if _measure:
		return
	_check(still.blows > 2 and still.hit == still.blows, "%s: chi sta fermo li prende tutti (%d su %d)" % [id, still.hit, still.blows])
	_check(roll.blows > 1 and roll.hit == 0, "%s: chi schiva in tempo non ne prende (%d su %d)" % [id, roll.hit, roll.blows])
	_check(leave.blows > 1 and leave.hit == 0, "%s: chi se ne va in tempo non ne prende (%d su %d)" % [id, leave.hit, leave.blows])
	_check(_over <= 0.2, "%s: prende con la punta a %.2f m dal PG" % [id, _over])
	_check(kite.wait <= 6.0, "%s: fra la corsa e il colpo %.1f fotogrammi fermi" % [id, kite.wait])
	_check(around.late_turn <= 2.0, "%s: negli ultimi 0,15 s prima del colpo non si gira più (%.1f°)" % [id, around.late_turn])
	_check(maxf(still.turn, around.turn) <= 9.0, "%s: non scatta girandosi (%.1f° a fotogramma)" % [id, maxf(still.turn, around.turn)])


## Un nemico solo contro il PG che si comporta in un modo. Solo i colpi in mischia contano come colpi; i pesanti (avviso a terra) pure.
func _fight(id: String, way: StringName, seconds: float) -> Dictionary:
	var e: Node3D = load(FOLDER + id + ".tscn").instantiate()
	_mute(e)
	_enemies.add_child(e)
	_foe = e
	_put(_spot)
	e.global_position = _spot + Vector3(5.0, 0.0, 0.0)
	e.home = _spot
	e.hunt()
	_hurts.clear()
	_taken = 0.0
	var out := {blows = 0, hit = 0, damage = 0.0, wait = 0.0, idle = 0.0, turn = 0.0, late_turn = 0.0, near = INF, swaps = 0}
	var due: Array[float] = []             # impatti che devono arrivare
	var runs := {}                         # impatto → secondi in cui può ancora arrivare (la carica corre)
	var ground := false                    # colpo annunciato a terra: si esce di lato, non indietro
	var all_due: Array[float] = []
	var waits: Array[int] = []
	var stood := 0
	var idle := 0
	var close := 0
	var frames := int(seconds * 60.0)
	var yaw: float = e.rotation.y
	var clip := ""
	var cool := 0.0
	var state := 0
	var flee_left := 0.0                   # quanto ancora si allontana
	var away := Vector3.ZERO
	var angle := 0.0
	var turns: Array[float] = []           # giro degli ultimi fotogrammi
	var marks: Array[Vector2] = []         # (istante d'inizio, impatto) già contati
	for f in frames:
		await physics_frame
		_now += 1.0 / 60.0
		# --- colpo che parte
		var begun := false
		if e._moves:
			var now: Object = e._moves.current
			if now and e._moves._time == 0.0:   # anche quella che ne segue un'altra di fila
				begun = true
				ground = now.warning > 0.0
				if now.shape in [0, 1, 2, 3, 5] and not now.at_player:
					for i in now.count:
						due.append(_now + e._moves.lead + i * now.every)
						runs[due[-1]] = now.reach / now.speed if now.shape == 5 else 0.0
		elif e._cooldown > cool + 0.5:
			begun = true
			for impact: float in e._impacts:
				due.append(_now + impact)
		cool = e._cooldown
		if begun:
			waits.append(stood)
			stood = 0
		all_due.append_array(due.slice(all_due.size()))
		state = e.state
		# --- fermo senza colpire, col PG addosso
		var to := e.global_position - _player.global_position
		to.y = 0.0
		out.near = minf(out.near, to.length())
		if e.state == CHASE or (e.state == ATTACK and not e._moves and e._anim.current_animation == e.clip_idle):
			close += 1
			if Vector2(e.velocity.x, e.velocity.z).length() < 0.15:
				idle += 1
				stood += 1 if e._cooldown <= 0.0 else 0   # col colpo pronto: fermo per niente
			else:
				stood = 0
		var turned := absf(rad_to_deg(angle_difference(yaw, e.rotation.y)))
		yaw = e.rotation.y
		if f > 30:
			out.turn = maxf(out.turn, turned)
		turns.append(turned)
		var next := due.filter(func(t: float) -> bool: return t > _now - 0.001)
		if way == &"around" and not next.is_empty() and next[0] - _now < 0.14 and e._moves == null or (e._moves and e._moves.current and e._moves.current.shape == 0 and not next.is_empty() and next[0] - _now < 0.14):
			out.late_turn = maxf(out.late_turn, turned)
		if e._anim.current_animation != clip:
			clip = e._anim.current_animation
			out.swaps += 1
		# --- il PG
		var step := Vector3.ZERO
		var outward := (-to).normalized()
		match way:
			&"roll":                       # rotola via 0,25 s prima dell'impatto
				if not next.is_empty() and next[0] - _now < 0.25 and flee_left <= 0.0:
					flee_left = 0.5
					away = outward.rotated(Vector3.UP, 0.6)
				_player.health.invulnerable = flee_left > 0.15
				step = away * ROLL if flee_left > 0.0 else Vector3.ZERO
			&"leave":                      # cammina via appena vede partire il colpo, finché non è passato
				if begun:
					away = outward.rotated(Vector3.UP, PI * 0.5) if ground else outward
				step = away * WALK if not next.is_empty() else Vector3.ZERO
			&"around":
				step = outward.cross(Vector3.UP) * WALK
			&"kite":                       # a tratti: si allontana per 0,8 s, sta fermo per 1,4
				if fmod(f / 60.0, 2.2) < 0.8:
					if away == Vector3.ZERO:
						away = outward
					step = away * WALK
				else:
					away = Vector3.ZERO
		flee_left -= 1.0 / 60.0
		var at := _player.global_position + step / 60.0
		if at.distance_to(_spot) > 9.0:    # resta nel prato, senza portare il nemico fuori territorio
			at = _spot + (at - _spot).limit_length(9.0).rotated(Vector3.UP, 0.02)
		_put(at)
		_heal()
	_player.health.invulnerable = false
	for t in due:
		if t < _now - 0.2:
			out.blows += 1
			if _hurts.any(func(h: float) -> bool: return h > t - LATE and h < t + LATE + runs.get(t, 0.0)):
				out.hit += 1
	if way == &"roll" or way == &"leave":
		out.hit = maxi(out.hit, _hurts.size() if way == &"leave" else 0)
	out.damage = _taken
	out.wait = float(waits.slice(1).reduce(func(a: int, b: int) -> int: return a + b, 0)) / maxi(waits.size() - 1, 1)
	out.idle = float(idle) / maxi(close, 1)
	for n in _enemies.get_children():
		n.free()
	return out


## Quattro insieme contro il PG fermo: quanto stanno addosso l'uno all'altro, e quanto danno fanno.
func _group(id: String) -> void:
	_put(_spot)
	_hurts.clear()
	_taken = 0.0
	var all: Array[Node3D] = []
	for i in 4:
		var e: Node3D = load(FOLDER + id + ".tscn").instantiate()
		_mute(e)
		_enemies.add_child(e)
		e.global_position = _spot + Vector3(6.0, 0.0, (i - 1.5) * 1.2)
		e.home = _spot
		e.hunt()
		all.append(e)
	var least := INF
	var tight := 0
	var stiff := 0
	for f in 60 * 24:
		await physics_frame
		_now += 1.0 / 60.0
		_put(_spot)
		_heal()
		if f < 120:
			continue
		for i in 4:
			if all[i].state == CHASE and Vector2(all[i].velocity.x, all[i].velocity.z).length() < 0.15:
				stiff += 1
			for j in i:
				var d := all[i].global_position.distance_to(all[j].global_position)
				least = minf(least, d)
				tight += 1 if d < 0.85 else 0
	print("%-14s   in quattro: %.1f danni/s, il più vicino %.2f m, addossati %.0f%% del tempo, piantati %.0f%%" % [id, _taken / 24.0, least, tight / (1320.0 * 6.0) * 100.0, stiff / (1320.0 * 4.0) * 100.0])
	if not _measure:                       # su 12 giri: draugr 9–12% (prima dei colpi rifatti 17–29%), lupi 2–4%
		_check(tight / (1320.0 * 6.0) < 0.15, "%s: in quattro non si ammucchiano (%.0f%% del tempo addossati)" % [id, tight / (1320.0 * 6.0) * 100.0])
	for n in _enemies.get_children():
		n.free()


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	Engine.max_fps = 0
	_data = _main.map.terrain.data
	_enemies = _main.map.get_node("Enemies")
	_main.map.get_node("FirstWolves").bring_back()
	for wolf in _enemies.get_children():
		wolf.free()
	for node in _main.map.find_children("*", "StaticBody3D", true, false):   # prato libero: qui si misurano i colpi, non gli ostacoli
		if not "Terrain" in node.name:
			node.queue_free()
	_player.set_physics_process(false)     # lo muove la prova
	_heal()
	_spot = Vector3(0.0, 0.0, 0.0)
	await _frames(5)


## Senza suoni: centinaia di colpi in pochi secondi, coi nemici liberati a metà, sono il caso in cui il filo dell'audio di Godot
## ogni tanto cade (TODO.md → «Crash raro del motore»). I suoni li prova test_hits.gd.
func _mute(e: Node3D) -> void:
	e.data = e.data.duplicate()
	var moves: Array = e.data.moves.duplicate()
	for i in moves.size():
		moves[i] = moves[i].duplicate()
	e.data.moves.assign(moves)
	for what: Resource in [e.data] + moves:
		for property in what.get_property_list():
			if property.type == TYPE_OBJECT and property.class_name == &"AudioStream":
				what.set(property.name, null)


func _put(at: Vector3) -> void:
	at.y = _data.get_height(at) + 0.02
	_player.global_position = at
	_player.velocity = Vector3.ZERO


## A ogni fotogramma: la vita massima torna quella vera appena cambia un bonus (finisce «Riposato»), e un re uccide con un colpo.
func _heal() -> void:
	_player.health.max_health = LIFE
	_player.health.health = LIFE


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("  NO  " + what)
		_fails += 1
