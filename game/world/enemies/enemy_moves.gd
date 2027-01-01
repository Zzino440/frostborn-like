class_name EnemyMoves
extends RefCounted
## Le mosse di un nemico (EnemyData.moves): sceglie quella pronta adatta alla distanza, disegna gli avvisi a terra, fa
## arrivare i colpi, porta avanti cariche e scarti, chiama i compagni, passa le fasi dei re. Quando usarle lo decide Enemy
## (stato, bersaglio); la seguono `tick` e `cancel`. Tutto a passi di fisica, niente attese: fermo (`Enemy.hold`), morto o
## tornato indietro, un colpo già annunciato non arriva. docs/gameplay.md → «Nemici: gradini».

signal phase_changed(phase: int)

const ARROW := preload("res://game/systems/combat/projectile.gd")
const CHILL_ICON := preload("res://assets/ui/icons/ui_slow.tres")
const AIM_WIDTH := 0.22                ## metri: linea di mira di chi tira
const DASH_BODY := 0.45                ## quanto sporge il corpo di chi carica oltre la mezza striscia, davanti a sé (m)
const AWAY := Vector2(0.3, 0.3)        ## secondi che ci mette un colpo del PG ad arrivare, e metri in più oltre i quali non lo prende (`runs_past`)
const DASH_STUCK := 0.25               ## sotto questa quota della velocità la carica è finita contro qualcosa
const TICK := 0.5                      ## secondi tra un danno e l'altro di una forma che resta a terra
const SUMMON_FROM := Vector2(4.0, 6.5) ## metri dal capo a cui arrivano i compagni
const FLIGHT := 0.5                    ## secondi in aria di un salto: tocca terra all'istante del colpo
const HOP := 1.7                       ## metri a metà del salto
const LAND_SHORT := 0.9                ## cade un passo prima del centro del cerchio: non addosso al PG
const LET_GO := 0.34                   ## una cosa lanciata lascia la mano quando manca tanto dell'avviso (EnemyMoveData.thrown): lì la mano è aperta e tesa
## Non si impara a memoria (docs/combat.md → «Nemici meno a memoria»)
const OFF_BEAT := 0.15                 ## un colpo annunciato arriva prima o dopo di tanto (quota dell'avviso)…
const SHORTEST := 0.7                  ## …ma mai con meno avviso di così (s)
const AGAIN := 0.4                     ## quanto pesa ancora la mossa appena fatta, se ce n'è un'altra pronta
const BEAT := 0.3                      ## secondi fra l'ultimo colpo di una mossa e quella con cui continua (`EnemyMoveData.then`)
const SPENT := 0.35                    ## finita una serie resta scoperto di più: tanto per ogni mossa in più (quota di `recover`)
const FOLLOW := 1.2                    ## metri di passo avanti (almeno) dei colpi dopo il primo, senza avviso: scostarsi di un passo non basta più…
const TOO_FAR := 0.5                   ## …e se il PG è tanti metri oltre dove quel passo arriva, il colpo non lo tira: smette e gli va dietro


## Un colpo annunciato: quando arriva, da dove, verso dove, il suo avviso a terra.
class Strike extends RefCounted:
	var at := 0.0
	var origin := Vector3.ZERO
	var dir := Vector3.BACK
	var reach := 0.0                   ## quelli della mossa: chi la fa li adatta a dove sta (Enemy.aim)
	var width := 0.0
	var warning: Telegraph
	var flying := false                ## è già partita dalla mano


var phase := 1
var current: EnemyMoveData             ## mossa in corso (null = nessuna)
var lead := 0.0                        ## secondi dall'inizio al colpo, stavolta…
var _late := 0.0                       ## …e quanti di questi sono il colpo trattenuto: i gesti dopo il primo partono più tardi, se no lo tagliano

var _me: Enemy
var _moves: Array[EnemyMoveData] = []
var _attacks: Dictionary[EnemyMoveData, AttackData] = {}   ## per Melee.hit e le frecce
var _clock := 0.0
var _ready_at: Dictionary[EnemyMoveData, float] = {}
var _used: Dictionary[EnemyMoveData, int] = {}
var _called: Array[Node3D] = []        ## compagni chiamati

var _time := 0.0
var _begun := 0
var _total := 0                        ## colpi di fila della mossa in corso
var _strikes: Array[Strike] = []
var _open_until := 0.0                 ## fine della mossa: l'ultimo colpo più `recover`
var _hit_once := false                 ## il primo colpo è già arrivato: da qui è scoperto
var _rest := 0.0                       ## secondi in cui resta scoperto dopo l'ultimo
var _last: EnemyMoveData               ## l'ultima mossa fatta
var _row := 0                          ## quante ne ha messe in fila prima di questa
var _settled := false                  ## ha già deciso se continua
var _next: EnemyMoveData               ## …e con cosa (null = finisce qui)
var _next_at := 0.0
var _dash := Vector3.ZERO              ## direzione della carica in corso, o della freccia in volo
var _dash_left := 0.0
var _dash_done := false                ## ha già preso il PG…
var _slid_by := false                  ## …o gli è passata accanto mentre rotolava
var _sweep_left := 0.0                 ## secondi in cui quello che spazza è ancora in giro…
var _swept := false                    ## …ed è già passato sul PG
var _arrow: Node3D                     ## la freccia in volo (null = nessuna)
var _takeoff := Vector3.INF            ## da dove è partito il salto in corso (INF = coi piedi a terra)


func _init(me: Enemy) -> void:
	_me = me
	_moves = me.data.all_moves()
	for move in _moves:
		var attack := AttackData.new()
		attack.damage = move.damage
		attack.reach = move.reach
		attack.arc_deg = move.arc_deg
		attack.lunge = move.lunge
		_attacks[move] = attack
		if move.recharge > 0.0 and move.uses == 0 and move.phase == 1:
			_ready_at[move] = randf_range(0.0, move.recharge * 0.35)   # la prima mossa pesante non parte sempre subito


# --- scelta ---------------------------------------------------------------

func advance(delta: float) -> void:
	_clock += delta


## La mossa da fare adesso, o null. Prima gli scarti contro un colpo in arrivo, poi la mossa nuova della fase (si deve
## vedere che il re è cambiato), poi a caso tra quelle pronte secondo il peso.
func choose(distance: float, threatened: bool) -> EnemyMoveData:
	var total := 0.0
	for move in _moves:
		if not _fits(move, distance, threatened):
			continue
		if move.on_threat or (phase > 1 and move.phase == phase and not _used.has(move)):
			return move
		total += _pull(move)
	var pick := randf() * total
	for move in _moves:
		if total > 0.0 and _fits(move, distance, threatened):
			pick -= _pull(move)
			if pick <= 0.0:
				return move
	return null


func _pull(move: EnemyMoveData) -> float:
	return move.weight * (AGAIN if move == _last else 1.0)


func _fits(move: EnemyMoveData, distance: float, threatened: bool) -> bool:
	if distance < move.distance.x or distance > move.distance.y or phase < move.phase or phase > move.last_phase:
		return false
	if move.song and not move.song in Progress.slots:
		return false
	if (move.on_threat and not threatened) or _clock < _ready_at.get(move, 0.0) or (move.uses > 0 and _used.get(move, 0) >= move.uses):
		return false
	match move.shape:
		EnemyMoveData.Shape.SUMMON:
			return _alive_called() < move.summon_max
		EnemyMoveData.Shape.PROJECTILE:
			return _me.sees_prey()
		EnemyMoveData.Shape.RALLY:
			return _me.get_parent().get_children().any(func(n: Node) -> bool: return n is Enemy and n != _me and n.is_fighting())
	return _me.can_make(move)


## Fino a dove deve avvicinarsi per avere almeno una mossa normale a portata.
func closest() -> float:
	var out := INF
	for move in _moves:
		if not move.on_threat and move.shape == EnemyMoveData.Shape.MELEE and phase >= move.phase:
			out = minf(out, move.distance.y)
	return out if out < INF else 2.0


## La più semplice, con cui prende a colpi una cosa che non si muove (Enemy.march_to): da vicino, o la freccia di chi tira.
func plain() -> EnemyMoveData:
	for shape in [EnemyMoveData.Shape.MELEE, EnemyMoveData.Shape.PROJECTILE]:
		for move in _moves:
			if move.shape == shape and not move.on_threat and move.phase == 1:
				return move
	return _moves[0]


## L'ha appena fatta con un altro: la ricarica conta anche per lui.
func spend(id: StringName) -> void:
	for move in _moves:
		if move.id == id:
			_ready_at[move] = _clock + move.recharge


## Secondi prima che quella mossa sia di nuovo pronta (INF = non ce l'ha).
func ready_in(id: StringName) -> float:
	for move in _moves:
		if move.id == id:
			return _ready_at.get(move, 0.0) - _clock
	return INF


func _alive_called() -> int:
	var alive := 0
	for friend in _called:
		if is_instance_valid(friend) and Health.of(friend).is_alive():
			alive += 1
	return alive


# --- esecuzione -----------------------------------------------------------

## `row` = mosse che ha già messo in fila prima di questa.
func start(move: EnemyMoveData, row := 0) -> void:
	current = move
	_last = move
	_row = row
	_settled = false
	_next = null
	lead = move.lead()
	_late = 0.0
	if move.warning > 0.0:
		lead = maxf(lead * randf_range(1.0 - OFF_BEAT, 1.0 + OFF_BEAT), minf(lead, SHORTEST))
	elif move.shape == EnemyMoveData.Shape.MELEE:
		_late = _me.held_back()
		lead += _late
	_rest = move.recover * (1.0 + SPENT * row)
	_time = 0.0
	_begun = 0
	_hit_once = false
	_dash_left = 0.0
	_strikes.clear()
	_ready_at[move] = _clock + move.recharge
	_used[move] = _used.get(move, 0) + 1
	_total = 1 if move.shape == EnemyMoveData.Shape.SUMMON else move.count   # i compagni arrivano tutti insieme
	_open_until = (_total - 1) * move.every + lead + _rest
	if move.shape in [EnemyMoveData.Shape.CHARGE, EnemyMoveData.Shape.STEP]:
		_open_until += move.reach / move.speed
	elif move.shape == EnemyMoveData.Shape.SWEEP:
		_open_until += move.every
	_call_out(0, lead)


## Un passo della mossa in corso; falso = finita.
func tick(delta: float) -> bool:
	_time += delta
	while _begun < _total and _time >= _begun * current.every + (_late if _begun > 0 else 0.0):
		if _begun > 0 and _out_of_hand():
			return _leave_off()
		_announce(_begun)
		_begun += 1
	for strike: Strike in _strikes.duplicate() if not _strikes.is_empty() else _strikes:
		if _time >= strike.at:
			_strikes.erase(strike)
			_land(strike)
			if current == null:            # il colpo ha chiuso tutto (fuoco spento, PG a terra): la mossa è già annullata
				return false
	if current.thrown:
		for strike in _strikes:
			if not strike.flying and strike.at - _time <= LET_GO * lead:
				strike.flying = true
				ThrownEmber.throw(_me, strike.origin, strike.at - _time)
	if not _strikes.is_empty():
		_me.load_up(_strikes[0].at - _time)
	if _dash_left > 0.0:
		_run_dash(delta)
	elif _sweep_left > 0.0:
		_run_sweep(delta)
		if current == null:
			return false
	elif current.shape == EnemyMoveData.Shape.LEAP and not _strikes.is_empty():
		_fly(delta)
	elif not _strikes.is_empty() and current.warning <= 0.0:
		if current.shape == EnemyMoveData.Shape.MELEE:
			_me.wind_up(_strikes[0].at - _time, _attacks[current], delta)
		elif _strikes[0].at - _time > Enemy.LOCK:
			_me.turn_to_prey(delta)
	elif not _strikes.is_empty() and not current.at_player:
		_me.turn_to(_strikes[0].dir, delta)   # annunciato: si gira verso la forma e non la lascia più
		_me.step_in(_strikes[0].at - _time, current.reach - current.lunge, delta)
	if is_open() and _goes_on():
		return true
	return _next != null or _time < _open_until


## Finiti i colpi di una mossa può attaccarne un'altra invece di scoprirsi; una in più per ogni fase. Vero = è già ripartito.
func _goes_on() -> bool:
	if not _settled:
		_settled = true
		if _row < phase and not _me._fury_due and randf() < current.then_chance and _me._prey_alive():
			var distance := _me.to_prey().length()
			var ready := _moves.filter(func(m: EnemyMoveData) -> bool: return m.id in current.then and _fits(m, distance, false))
			_next = ready.pick_random() if not ready.is_empty() else null
			_next_at = _time + BEAT
	if _next == null or _time < _next_at:
		return false
	start(_next, _row + 1)
	return true


## Il prossimo colpo della serie non arriverebbe: il PG se n'è andato.
func _out_of_hand() -> bool:
	return current.shape == EnemyMoveData.Shape.MELEE and current.warning <= 0.0 and not _me.near_prey(_attacks[current], _step_of(current, _begun) + TOO_FAR)


## Lascia la serie a metà: attacca una mossa che da lì arriva, se ne ha una pronta; se no smette (falso) e riprende la caccia.
func _leave_off() -> bool:
	_total = _begun
	_open_until = _time
	var distance := _me.to_prey().length()
	var ready := _moves.filter(func(m: EnemyMoveData) -> bool: return m.id in current.then and _fits(m, distance, false))
	if _settled or ready.is_empty():
		return false
	start(ready.pick_random(), _row + 1)
	return true


## Metri di passo avanti del colpo `index` di una mossa.
func _step_of(move: EnemyMoveData, index: int) -> float:
	return maxf(move.lunge, FOLLOW) if index + _row > 0 and move.shape == EnemyMoveData.Shape.MELEE and move.warning <= 0.0 else move.lunge


## Schivato, stordito: finisce qui.
func _stop_there() -> void:
	_settled = true
	_next = null


## La mossa si ferma: gli avvisi spariscono senza colpo. Quello che è già a terra (braci, ghiaccio) resta.
func cancel() -> void:
	for strike in _strikes:
		if is_instance_valid(strike.warning):
			strike.warning.cancel()
	_strikes.clear()
	_next = null
	_dash_left = 0.0
	_sweep_left = 0.0
	if _takeoff.is_finite():
		_takeoff = Vector3.INF
		_me.touch_down()
	current = null


## Scoperto: ha già colpito e non è ancora tornato in guardia.
func is_open() -> bool:
	return has_hit() and _strikes.is_empty() and _begun >= _total and _dash_left <= 0.0 and _sweep_left <= 0.0


## Almeno un colpo di questa mossa è già arrivato.
func has_hit() -> bool:
	return current != null and _hit_once


## Scoperto più a lungo.
func stay_open(seconds: float) -> void:
	_stop_there()
	_open_until += seconds


## Schivato: i colpi che restano non partono e non ne comincia altri per almeno `window` secondi. Restituisce quanti. Quello che sta già
## spazzando, o correndo, non si ferma a metà. Fermo dov'è ci resta poco (Enemy.ROOTED): poi si rimette in guardia, ma ancora non colpisce.
func overreach(window: float) -> float:
	for strike in _strikes:
		if is_instance_valid(strike.warning):
			strike.warning.cancel()
	_strikes.clear()
	_stop_there()
	_total = _begun
	var still := maxf(_sweep_left, _dash_left / current.speed)
	_open_until = _time + still + maxf(current.recover, Enemy.ROOTED)
	return still + maxf(window, current.recover + _me._pause_after(current))


## Secondi a quando arriva il prossimo colpo (INF = nessuno); una carica o una freccia, dal via, deve ancora correre fin lì.
## `on_prey` = solo se adesso prenderebbe il PG: sta nella forma, o a portata del passo. Senza, un cerchio disegnato sotto il PG
## non conta: non è lui che si muove.
func blow_left(on_prey := false) -> float:
	var out := INF
	if current == null or current.shape in [EnemyMoveData.Shape.SUMMON, EnemyMoveData.Shape.RALLY, EnemyMoveData.Shape.STEP]:
		return out
	if _runs() and (is_instance_valid(_arrow) or (_dash_left > 0.0 and not _dash_done)):
		var from := _arrow.global_position if is_instance_valid(_arrow) else _me.global_position
		var ahead := Enemy._flat(_me.prey_position() - from).dot(_dash) > 0.0
		return _run_left(from) if ahead and _on_strip(from, _me.prey_position()) else INF
	if on_prey and current.shape == EnemyMoveData.Shape.SWEEP:
		return (_strikes[0].at - _time if not _strikes.is_empty() else 0.0 if _sweep_left > 0.0 and not _swept else INF) + _me.sweep_in()
	for strike in _strikes:
		if (_reaches_prey(strike) if on_prey else (not current.at_player or current.shape == EnemyMoveData.Shape.LEAP)):
			out = minf(out, strike.at - _time + (_run_left(_me.global_position) if _runs() else 0.0))
	return out


## Lungo che direzione corre il colpo (carica, freccia, striscia); ZERO = non corre.
func line() -> Vector3:
	if current == null or not (_runs() or current.shape == EnemyMoveData.Shape.LINE):
		return Vector3.ZERO
	return _dash if _strikes.is_empty() else _strikes[0].dir


## Carica e tuffo: quando un colpo che parte adesso arriva (AWAY secondi) sarà più lontano da `from`, perché corre via, gli sta passando
## accanto di slancio o scivola ancora dopo la corsa. Lo scarto di lato (STEP) no: lo fa apposta per farti andare a vuoto.
func runs_past(from: Vector3) -> bool:
	if current == null or current.shape != EnemyMoveData.Shape.CHARGE:
		return false
	var going := _dash * minf(current.speed * AWAY.x, _dash_left) if _dash_left > 0.0 else _me.slide_left()
	var now := Enemy._flat(_me.global_position - from)
	return (now + going).length() > now.length() + AWAY.y


func _runs() -> bool:
	return current.shape in [EnemyMoveData.Shape.CHARGE, EnemyMoveData.Shape.PROJECTILE]


func _run_left(from: Vector3) -> float:
	return maxf(Enemy._flat(_me.prey_position() - from).length() - Enemy.PREY_BODY - DASH_BODY, 0.0) / current.speed


func _reaches_prey(strike: Strike) -> bool:
	if not is_instance_valid(strike.warning):
		return _me.near_prey(_attacks[current], _me.step_left())
	if current.shape == EnemyMoveData.Shape.PROJECTILE:   # la linea di mira è un filo, il PG no
		return absf(Enemy._flat(_me.prey_position() - strike.origin).cross(strike.dir).y) < Enemy.PREY_BODY
	return strike.warning.covers(_me.prey_position())


## Il punto sta sulla strada di quello che corre lungo `_dash` partito da `from`, avanti o dietro.
func _on_strip(from: Vector3, point: Vector3) -> bool:
	var half := Enemy.PREY_BODY if current.shape == EnemyMoveData.Shape.PROJECTILE else current.width * 0.5
	return point.is_finite() and absf(Enemy._flat(point - from).cross(_dash).y) <= half


## Di nuovo a vita piena (è tornato al suo posto): da capo.
func reset() -> void:
	cancel()
	phase = 1
	_used.clear()
	_ready_at.clear()


## Vita rimasta (0–1): sotto le soglie di EnemyData.phases passa alla fase dopo.
func wounded(left: float) -> void:
	var now := 1
	for limit in _me.data.phases:
		if left <= limit:
			now += 1
	if now > phase:
		phase = now
		phase_changed.emit(phase)


func _announce(index: int) -> void:
	var strike := Strike.new()
	strike.at = _begun * current.every + lead
	strike.origin = _me.global_position
	strike.dir = _me.to_prey().normalized()
	if strike.dir == Vector3.ZERO:
		strike.dir = _me.global_basis.z
	if current.at_player:
		var angle := randf() * TAU
		strike.origin = _me.prey_position() + Vector3(cos(angle), 0.0, sin(angle)) * current.scatter * sqrt(randf())
	elif current.ahead > 0.0:
		strike.origin += strike.dir * current.ahead
	strike.reach = current.reach
	strike.width = current.width
	_me.aim(current, strike)
	if current.warning > 0.0:
		strike.warning = _warn(strike)
	_strikes.append(strike)
	_me.ready_step(_step_of(current, index))
	if index == 0 or not (current.one_gesture or current.at_player):
		_me.gesture(current, lead - (_late if index > 0 else 0.0))
		if index > 0:
			_call_out(index, strike.at - _time)


## Il verso della mossa, col colpo fra `left` secondi. Quello montato su un colpo (meta `lands` del suono: a che secondo cade) aspetta
## per caderci insieme, e torna a ogni gesto; un grido parte subito e una volta sola.
func _call_out(index: int, left: float) -> void:
	if current.sound == null:
		return
	var lands: float = current.sound.get_meta(&"lands", 0.0)
	if index == 0 or lands > 0.0:
		_me.growl(current.sound, _open_until - _rest - _time, maxf(left - lands, 0.0) if lands > 0.0 else 0.0)


func _warn(strike: Strike) -> Telegraph:
	var parent := _me.get_parent()
	var color := Telegraph.FROST if current.icy else Telegraph.DANGER
	match current.shape:
		EnemyMoveData.Shape.LINE, EnemyMoveData.Shape.CHARGE:
			return Telegraph.line(parent, strike.origin, strike.dir, strike.reach, strike.width, lead, color)
		EnemyMoveData.Shape.SWEEP when strike.width > 0.0:
			return Telegraph.line(parent, strike.origin, strike.dir, strike.reach, strike.width, lead, color)
		EnemyMoveData.Shape.PROJECTILE:
			return Telegraph.line(parent, strike.origin, strike.dir, strike.reach, AIM_WIDTH, lead, color, true)
		EnemyMoveData.Shape.CONE, EnemyMoveData.Shape.MELEE:
			return Telegraph.cone(parent, strike.origin, strike.dir, strike.reach, current.arc_deg, lead, color)
		EnemyMoveData.Shape.STEP, EnemyMoveData.Shape.SUMMON:
			return null
	return Telegraph.circle(parent, strike.origin, strike.reach, lead, color)


## Il colpo arriva. La mossa resta in mano (`move`): se il PG risponde e lo ammazza, `current` è già vuoto.
func _land(strike: Strike) -> void:
	_hit_once = true
	var move := current
	_me.speed_up_gesture()                 # prima di tutto: la carica e il PG che risponde cambiano clip e velocità
	if move.shape == EnemyMoveData.Shape.LEAP:
		_takeoff = Vector3.INF
		_me.touch_down()
	var warning: Telegraph = strike.warning if is_instance_valid(strike.warning) else null   # uno scatto lungo può averlo già sfumato
	var hit := false
	match move.shape:
		EnemyMoveData.Shape.PROJECTILE:
			var at := strike.origin + strike.dir * clampf(_me.to_prey().length(), 1.0, move.reach)
			at.y = _me.prey_position().y
			_dash = strike.dir
			_arrow = ARROW.shoot(move.projectile, _me, at, _attacks[move], _me.prey(), _me.might, move.speed)
			_arrow.landed.connect(_on_arrow.bind(move))
		EnemyMoveData.Shape.CHARGE:
			_dash = strike.dir
			_dash_left = move.reach - DASH_BODY
			_dash_done = false
			_slid_by = false
			_me.dash_pose(move.speed)
		EnemyMoveData.Shape.STEP:
			_dash = strike.dir.rotated(Vector3.UP, PI * 0.5 if randf() < 0.5 else -PI * 0.5)
			if _me.blocked(_dash * move.reach):
				_dash = -_dash
			_dash_left = move.reach
			_dash_done = true
			_me.step_pose(_dash, move.reach / move.speed)
		EnemyMoveData.Shape.SWEEP:
			_sweep_left = move.every
			_swept = false
		EnemyMoveData.Shape.SUMMON:
			_call_friends()
		EnemyMoveData.Shape.RALLY:
			for n in _me.get_parent().get_children():
				if n is Enemy and n != _me and n.global_position.distance_to(_me.global_position) <= move.reach:
					n.rally(move.haste, move.slow_time)
		EnemyMoveData.Shape.MELEE when move.warning <= 0.0:
			hit = _me.strike_prey(_attacks[move])
			if hit:
				_chill(move)
		_ when warning and warning.covers(_me.prey_position()):
			hit = _hurt(move)
		_ when warning and _me.prey_was().is_finite() and warning.covers(_me.prey_was()):
			_me.slipped()
	if move.stays > 0.0 and warning:
		_leave_on_ground(warning, move)
	if move.fx:
		impact(_me.get_parent(), move, strike.origin, strike.dir, warning, _me)
	elif move.song and warning:            # un urlo del PG gridato contro di lui
		GaldrEffect.look(Progress.song(move.song), _me, strike.origin, move.reach, move.slow_time)
	if move.impact_sound and (hit or (warning and not move.shape in [EnemyMoveData.Shape.CHARGE, EnemyMoveData.Shape.SWEEP])):   # quelle adesso partono: suonano se lo prendono (_run_dash, _run_sweep)
		_me.voice(move.impact_sound)
	elif hit:
		_me.voice(_me.data.bite_hit_sound)


## Il danno pieno della mossa al PG; vero se è passato (non era in schivata o sotto lo scudo).
func _hurt(move: EnemyMoveData, damage := move.damage) -> bool:
	var health := Health.of(_me.prey())
	if not health:
		return false
	var before := health.health
	health.damage(damage * _me.might, _me.global_position, _me, move.shoves() and damage == move.damage)
	var passed := health.health < before
	if passed:
		_chill(move)
		_me.got_prey(move)
	return passed


func _chill(move: EnemyMoveData) -> void:
	if move.slow > 0.0:
		chill(_me.prey(), move.slow, move.slow_time)


## Rallenta il PG: effetto a tempo con la sua icona, si rinnova e non si somma.
static func chill(prey: Node3D, amount: float, seconds: float) -> void:
	var stats := prey.get(&"stats") as PlayerStats
	if not stats or Health.of(prey).invulnerable:
		return
	var slower := StatModifier.new()
	slower.stat = StatModifier.Stat.MOVE_SPEED
	slower.value = -amount
	stats.add_buff(&"chilled", "Rallentato", CHILL_ICON, [slower], seconds, "", "", PlayerStats.Kind.BAD)


func _on_arrow(on_prey: bool, move: EnemyMoveData) -> void:
	_arrow = null
	if on_prey and is_instance_valid(_me) and _me.is_inside_tree():
		_chill(move)


# --- carica, salto, compagni, terra che brucia ----------------------------

## Salto: si gira verso il segno, e quando manca FLIGHT parte in aria. Le cose in mezzo le passa sopra.
func _fly(delta: float) -> void:
	var strike := _strikes[0]
	var to := Enemy._flat(strike.origin - _me.global_position)
	var left := strike.at - _time
	if left > FLIGHT:
		_me.turn_to(to, delta)
		return
	if not _takeoff.is_finite():
		_takeoff = _me.global_position
	var way := Enemy._flat(strike.origin - _takeoff)
	var k := 1.0 - clampf(left / FLIGHT, 0.0, 1.0)
	_me.fly(_takeoff + way.normalized() * maxf(way.length() - LAND_SHORT, 0.0) * k, sin(k * PI) * HOP)


func _run_dash(delta: float) -> void:
	var before := _me.global_position
	_me.slide(_dash * current.speed)
	var done := Enemy._flat(_me.global_position - before).length()
	_dash_left -= current.speed * delta
	var to := _me.to_prey()                    # prende largo e lungo quanto la striscia disegnata: chi si vede fuori è fuori
	var inside := absf(to.cross(_dash).y) <= current.width * 0.5 and to.dot(_dash) <= _dash_left + DASH_BODY
	if not _dash_done and inside and to.length() < current.width * 0.5 + DASH_BODY:
		var sound := current.impact_sound
		_dash_done = _hurt(current)
		if _dash_done:
			_me.voice(sound)
	elif not _dash_done and to.dot(_dash) < 0.0 and _on_strip(_me.global_position, _me.prey_was()):   # gli è passata accanto
		_dash_done = true
		_slid_by = true
		_me.slipped()
	if _dash_left <= 0.0 or done < current.speed * delta * DASH_STUCK:
		_dash_left = 0.0
		_me.end_dash()


## Quello che spazza va avanti: dove sta lo sa chi lo muove. Sul PG passa una volta sola.
func _run_sweep(delta: float) -> void:
	var move := current
	_sweep_left -= delta
	if _me.sweep(move, delta) and not _swept:
		_swept = true
		if _hurt(move):
			_me.voice(move.impact_sound)
	if current == move and _sweep_left <= 0.0:
		_me.sweep_over(move)


## La carica in corso, o appena finita, ha preso il PG.
func dash_hit() -> bool:
	return _dash_done and not _slid_by


## Quello che spazzava si è fermato prima (contro un muro): da qui è scoperto.
func stop_sweep() -> void:
	_sweep_left = 0.0
	_open_until = _time + _rest


## I compagni arrivano da qualche metro dietro o di fianco, già in caccia.
func _call_friends() -> void:
	var back := (-_me.to_prey()).normalized()
	for i in mini(current.count, current.summon_max - _alive_called()):
		var friend := current.summon.instantiate() as Enemy
		friend.might = _me.might
		var spot := _me.global_position + back * 1.5
		for k in 12:
			var turn := deg_to_rad(randf_range(-110.0, 110.0))
			var at := _me.global_position + back.rotated(Vector3.UP, turn) * randf_range(SUMMON_FROM.x, SUMMON_FROM.y)
			if _me.free_at(at):
				spot = at
				break
		friend.position = (_me.get_parent() as Node3D).to_local(_me.on_ground(spot))
		_me.get_parent().add_child(friend)
		friend.come_when_called()
		friend.wake(true)
		_called.append(friend)


## La forma del colpo resta a terra: brucia o gela chi ci passa.
func _leave_on_ground(warning: Telegraph, move: EnemyMoveData) -> void:
	warning.keep(move.stays)
	var timer := Timer.new()
	timer.wait_time = TICK
	timer.autostart = true
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	warning.add_child(timer)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(_me) or not _me.health.is_alive():
			warning.cancel()                   # caduto lui la terra si spegne: non si muore a scontro vinto
		elif _me.prey() and warning.covers(_me.prey_position()):
			if move.stay_damage <= 0.0:
				_chill(move)
			elif not Health.of(_me.prey()).invulnerable:   # rotolarci sopra non è schivare un colpo
				_hurt(move, move.stay_damage))


## Come si vede arrivare a terra: fuoco e punte di ghiaccio prendono tutta la forma, e se il colpo lascia il segno restano con lui
## (`warning`); una botta spacca la terra fino al bordo e ne alza la polvere (`by` = chi la dà).
static func impact(parent: Node3D, move: EnemyMoveData, origin: Vector3, dir: Vector3, warning: Telegraph, by: Enemy = null) -> void:
	var fx := move.fx.instantiate() as Node3D
	var line := move.shape == EnemyMoveData.Shape.LINE
	var arc := move.arc_deg if move.shape == EnemyMoveData.Shape.CONE else 360.0
	var until := warning if move.stays > 0.0 else null
	fx.position = parent.to_local(origin)  # prima di entrare: le particelle partono subito
	parent.add_child(fx)
	if fx is Blaze:
		fx.spread(dir, move.reach, arc, 0.2, until)
	elif fx is IceBurst:
		fx.spread(dir, move.reach, arc, move.width if line else 0.0, 0.3 if line else 0.16, until)
		if fx.rock and line:
			GroundCrack.run(parent, origin, dir, move.reach, move.width)
	elif line:
		GroundCrack.run(parent, origin, dir, move.reach, move.width, Telegraph.FROST if move.icy else Telegraph.DANGER)
		if by:
			Passing.streak(by, origin, dir, move.reach)
	else:
		GroundCrack.split(parent, origin, dir, move.reach, arc, Telegraph.FROST if move.icy else Telegraph.DANGER)
		if by:
			by.pound(origin, move.reach)
