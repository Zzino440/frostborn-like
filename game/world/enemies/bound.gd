class_name Bound
extends CryptFigure
## I Legati (docs/dungeon.md → «Le figure delle cripte»): due impiccati, un sacco in testa e i ferri ai polsi, attaccati l'uno all'altro da
## sei metri di catena (GraveChain). Ognuno da solo picchia coi pugni legati insieme; in due prendono il PG in mezzo e usano la catena: la
## tendono di colpo, uno tira e l'altro arriva volando, gliela corrono addosso (i fratelli), si fanno girare (le sorelle). Chi cade non si
## sgretola: l'altro se lo trascina dietro, lo usa come un maglio, e se il PG non fa in tempo lo rimette in piedi (CryptDead.TWIN_WAIT).
## Le mosse in due le guida chi le comincia (`aim`); l'altro, mentre durano, fa la sua parte (`_join`, `_follow`) e non decide niente.
## Modello e clip da script (tools/sculpt); il primo dei due è lo stesso allo specchio. Mosse di tutti in data/enemies/enemy_bound.tres,
## dei fratelli e delle sorelle in data/crypts/moves/bound_*.tres.

const CRYPT_SOUNDS := "res://assets/third_party/freesound/crypts/"
const TUG := preload("res://game/world/enemies/sounds/bound_tug.tres")
const FALL := preload("res://game/world/enemies/sounds/bound_fall.tres")
const NECK := preload(CRYPT_SOUNDS + "bound_neck_01.ogg")
const DRAG := preload(CRYPT_SOUNDS + "bound_drag_01.ogg")       ## in cerchio

const TOGETHER: Array[StringName] = [&"snap", &"yank", &"mow", &"whirl"]
const ALONE: Array[StringName] = [&"flail", &"slam"]
const RING := Vector3(0.692, 1.363, -0.009)   ## l'anello sotto il ferro del polso, nel modello a riposo: da lì parte la catena
const SHORT := 5.3                     ## metri fra i due oltre cui la catena li ferma
const LEASH := 1.7                     ## …e quanta ne lascia fuori chi si trascina dietro l'altro
const AROUND := 2.0                    ## metri dal PG a cui gli si mettono uno per parte
const ACROSS := 0.45                   ## rad: più dritti di così ce l'hanno in mezzo
const EYES_FURY := 4.2
const FLASH := 6.5
const SCREAMS := 0.8                   ## secondo di `grief` in cui esplode l'urlo
const ANSWERS := 0.34                  ## `wake`: il primo strattona, l'altro risponde dopo tanto
const CATCHES := 0.24                  ## metri dalla catena tesa a cui prende (oltre al corpo del PG)
## In due
const EVERY := 3.0                     ## secondi dall'ultima mossa in due: poi non picchiano più da soli, e appena sono liberi scuotono la catena…
const INSISTS := 1.8                   ## …per tanto provano a mettersi per quella che hanno scelto…
const SETS_UP := 3.2                   ## …poi per un'altra qualsiasi, fino a qui
const IN_LINE := Vector2(1.7, 4.0)     ## la falciata: metri di fianco e davanti al PG a cui si mettono in riga
const TAUT := 0.95                     ## secondo di `snap` in cui la catena si tende…
const SLACK := 0.35                    ## …e quanto resta tesa
const PULLS := 0.5                     ## secondo di `yank` in cui tira: l'altro stacca da terra
const RUN := 8.5                       ## m/s della corsa con la catena tesa
const RUN_WIDE := Vector2(2.2, 5.0)    ## metri fra i due per farla
const SPINS := 1.2                     ## secondo di `pivot` in cui comincia a girare
const REELS := Vector2(0.3, 0.85)      ## parte del caricamento in cui si tira vicino l'altro
const WINDS := 1.3                     ## il giro parte piano e accelera…
const ROUNDS := 1.35                   ## …e fa almeno tanti giri
const TIGHT := 3.25                    ## metri liberi attorno per farlo: più stretto, chi vola tocca chi gira
const FEET := 1.54                     ## chi vola: metri dal nodo ai piedi
const FLUNG := 8.0                     ## m/s con cui striscia chi viene lasciato andare
## Rimasto solo
const HAULS := 4.5                     ## m/s al massimo a cui la catena tira chi è a terra
const ARM := 1.13                      ## chi è a terra: metri dal nodo alla mano incatenata
const HEAVES := 0.5                    ## `slam`: secondi in cui l'altro lascia terra…
const OVERHEAD := 1.0                  ## …in cui gli passa sopra la testa…
const SMASHES := 1.15                  ## …e in cui sbatte giù
const FALLS_AT := Vector2(0.8, 1.75)   ## metri davanti a lui a cui cade la mano dell'altro, secondo il posto che c'è…
const LONG_BODY := 2.7                 ## …e metri da quella mano ai piedi
const DROPS := 0.18                    ## secondi in cui, finito il giro, ricade a terra
## Le sorelle
const LASH := 1.15                     ## metri della catena spezzata all'altro polso, usata come una frusta…
const STUB := 0.16                     ## …e quanta ne pende di solito

@export var sisters := false

var twin: Bound                        ## l'altro (null = uno solo: prove)
var chain: GraveChain
var index := 0                         ## 0 il primo (lo specchio), 1 il secondo

var _calm := EVERY                     ## secondi dall'ultima mossa in due (li conta il primo dei due): si comincia con una…
var _sets := 0.0                       ## …da quanto si stanno preparando…
var _next := &""                       ## …e a quale
var _stage := Vector3.INF              ## dove nella sala c'è più posto per girare
var _with: Bound                       ## chi guida la mossa in due che sto facendo anch'io (null = nessuno)
var _pair: EnemyMoveData               ## la mossa: quella che guido, o quella in cui aiuto
var _struck := false                   ## il suo colpo è già partito
var _early := 0.0                      ## la mia parte arriva tanto prima del colpo
var _aloft := false                    ## sta volando attaccato alla catena
var _layer := 0
var _way := Vector3.FORWARD            ## dove corrono, o dove lo sbatte giù
var _far := 0.0                        ## la corsa: metri in tutto e già fatti
var _gone := 0.0
var _centre := Vector3.ZERO            ## il giro: attorno a dove, fin dove arrivano i piedi, da che angolo, da che parte e quanti giri
var _reach := 0.0
var _from := 0.0
var _angle := 0.0
var _turn := 1.0
var _rounds := ROUNDS
var _spun := 0.0
var _near := 0.0
var _downed := {}                      ## `slam`: com'era a terra l'altro…
var _lands_at := 0.0                   ## …e a quanti metri lo sbatte
var _since := 0.0                      ## secondi da quando l'altro è caduto
var _called := false                   ## la luce sta già correndo verso di lui
var _tomb := Vector3.INF               ## dorme: la catena esce da lì
var _out := false                      ## è sceso dalla bara
var _wrist := -1
var _ring := Vector3.ZERO
var _lash: GraveChain
var _blade: Node3D                     ## da dove a dove va: la segue la scia del colpo
var _scrape: AudioStreamPlayer3D
var _dragging := 0.0


func _ready() -> void:
	if index == 0:                         # prima di `super`, che si segna com'è girato il modello
		_model.scale.x = -absf(_model.scale.x)
	_wrist = _bones().find_bone(&"LeftLowerArm")
	_ring = _bones().get_bone_global_rest(_wrist).affine_inverse() * RING
	super()
	_part("Shift").visible = sisters
	_part("Bare").visible = not sisters
	for clip: StringName in [&"stand", &"mow_run", &"flier"]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var marks := {
		&"idle": [[2.62, &"tug", &"LeftHand"]],
		&"mow": [[0.38, &"scrape", &"RightFoot"], [0.6, &"scrape", &"RightFoot"]],
		&"mow_end": [[0.04, &"skid", &"LeftFoot"], [0.14, &"skid", &"LeftFoot"], [0.26, &"skid", &"RightFoot"]],
		&"lifted": [[0.55, &"heels", &"LeftFoot"], [0.7, &"heels", &"LeftFoot"], [0.84, &"heels", &"LeftFoot"]],
		&"flier_end": [[0.24, &"thud", &"Chest"]],
		&"death": [[0.66, &"knock", &"LeftFoot"], [0.95, &"thud", &"Chest"]],
		&"wake": [[0.72, &"tug", &"LeftHand"], [1.46, &"neck", &"Head"]],
		&"revive": [[0.2, &"tug", &"LeftHand"], [0.44, &"hoist", &"LeftHand"], [1.4, &"neck", &"Head"]],
	}
	for clip: StringName in marks:
		_anim.get_animation(clip).set_meta(&"cues", marks[clip])


func dress(who: CryptDeadData, i := 0) -> void:
	index = i
	sisters = who.sisters


func warm(holder: Node3D, at: Vector3) -> void:
	super(holder, at)
	GraveChain.warm(holder, at)


## Resta solo: l'urlo dentro il sacco è una clip del modello.
func _prepare_moves() -> void:
	fury = _anim.get_animation(&"grief").duplicate()
	fury.set_meta(&"cues", [[SCREAMS, &"burst", &"Head"]])
	super()


func _part(what: String) -> MeshInstance3D:
	return _model.find_child(what, true, false)


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.DEAD:
		return
	if _pair and not _with:
		_lead_on(delta)
	if index == 0 and is_instance_valid(_player) and _paired() and is_fighting() and twin.is_fighting():
		_set_up(delta)
	if _lone():
		_since += delta
		if not _called and _since > CryptDead.TWIN_WAIT - 1.0:      # sta per rimetterlo in piedi: la luce corre fino a lui
			_called = true
			chain.shine(index, 1.0)
		if not _pair and _since > SCREAMS:
			_drag(delta)
	if sisters:
		_whip()


# --- la catena ----------------------------------------------------------------------------------------------------------------------------

## Attaccato a `other`, un capo per uno (CryptDead). Chi viene rimesso in piedi ritrova la catena di prima.
func tie(other: Bound) -> void:
	chain = chain if chain else other.chain
	if not chain:
		chain = GraveChain.new()
		get_parent().add_child(chain)
		chain.add_to_group(&"unlit")
		chain.global_position = global_position
		chain.wear(_lit.body.albedo_color, light())
	other.chain = chain
	twin = other
	other.twin = self
	for one: Bound in [self, other]:
		chain.hold(one.index, one.wrist)
		one._no_longer_alone()


## Dov'è l'anello del suo polso.
func wrist() -> Vector3:
	return _tomb if _tomb.is_finite() and not visible else _bone_point(_wrist, _ring)


func _bone_point(bone: int, at: Vector3) -> Vector3:
	return _bones().global_transform * (_bones().get_bone_global_pose(bone) * at)


func _paired() -> bool:
	return is_instance_valid(twin) and twin.health.is_alive()


## L'altro è a terra, attaccato al suo polso.
func _lone() -> bool:
	return is_instance_valid(twin) and twin.state == State.DEAD


func cue(what: StringName, at: Transform3D) -> void:
	super(what, at)
	match what:
		&"tug":
			if chain:
				chain.flick(index, 1.4)
			sound(TUG, self, randf_range(0.92, 1.08))
		&"heels":
			_dust_at(Vector3(at.origin.x, global_position.y, at.origin.z), 4, _ahead() * 1.6)
		&"thud":
			_drops(1.0)
		&"neck":
			sound(NECK, self)
			_flare(&"body", FLASH, EYES, 1.2)
		&"hoist":
			chain.snap(3.0)
			create_tween().tween_callback(chain.set.bind(&"taut", false)).set_delay(0.7)
			sound(TUG, self, 0.8, 3.0)


## Un corpo che cade a terra coi suoi ferri.
func _drops(force: float) -> void:
	var at := bone_at(&"Chest").origin
	at.y = global_position.y
	_dust_at(at, roundi(16.0 * force), Vector3.ZERO)
	pound(at, 1.2 * force)
	shake(0.35 * force)
	sound(FALL, self, randf_range(0.94, 1.05))


func _burst_out() -> void:
	super()
	SweepRing.spawn(self, 5.0, Color(light(), 0.7), light().lerp(Color.WHITE, 0.5), 0.5)
	_flare(&"body", FLASH, EYES_FURY, 1.4)
	_motes(20, 2.6)
	if chain:
		chain.burn(3.0, 1.2)


# --- dove si mettono ----------------------------------------------------------------------------------------------------------------------

## Di quanto deve girare attorno al PG perché stia in mezzo fra sé e l'altro.
func _off() -> float:
	return (-to_prey()).signed_angle_to(_flat(prey_position() - twin.global_position), Vector3.UP)


func _way_round(to_player: Vector3) -> float:
	if not _paired():
		return super(to_player)
	var off := _off()
	return (1.0 if index == 0 else -1.0) if absf(off) > 2.6 else signf(off)      # sono dalla stessa parte: uno di qua e uno di là


func _approach(to_player: Vector3) -> Vector3:
	if not _paired() or _detour != Vector3.ZERO:
		return to_player
	return to_player - to_player.normalized().rotated(Vector3.UP, minf(absf(_off()), 0.9) * _way_round(to_player)) * AROUND


## Aggirando qualcosa la meta è il PG: se il posto di fianco a lui è dentro un sasso, ci girerebbe attorno senza fine.
func _start_detour(to_goal: Vector3, stuck := false) -> void:
	super(to_prey() if _paired() and state == State.CHASE else to_goal, stuck)


## Quando ce l'hanno in mezzo non gli girano più attorno.
func _circle(to_player: Vector3, distance: float, delta: float, at := WAIT_AT) -> void:
	if not _paired() or absf(_off()) > ACROSS:
		super(to_player, distance, delta, at)
		return
	_pose(clip_idle if _faces(to_player, 0.45) else clip_walk)
	_move(Vector3.ZERO, 0.0, delta)
	_face(to_player, delta)


## La catena è quella: quando è tesa aspetta che arrivi anche l'altro, e quello che sta aggirando lo aggira dall'altra parte.
func _move(to_goal: Vector3, speed: float, delta: float) -> void:
	if speed > 0.0 and _paired():
		var out := _flat(global_position - twin.global_position)
		var way := to_goal.normalized()
		if out.length() > SHORT and _detour.dot(out) > 0.0:
			_detour = -_detour
			_detour_side = -_detour_side
		elif out.length() > SHORT and _detour == Vector3.ZERO and way.dot(out) > 0.0:
			way -= out.normalized() * way.dot(out.normalized())
			if way.length() < 0.35:
				_pose(clip_idle)
				speed = 0.0
			to_goal = way * to_goal.length()
	super(to_goal, speed, delta)


# --- le mosse in due ----------------------------------------------------------------------------------------------------------------------

## Il ritmo dei due, che tiene il primo: picchiano un po' per uno, poi scuote la catena e si preparano a usarla. Se ne tengono fermo uno,
## aspettano.
func _set_up(delta: float) -> void:
	_the_stage()
	_calm += delta
	if _calm < EVERY or not (_free() and twin._free()):
		return
	if _sets <= 0.0:
		var deck := _moves._moves.map(func(move: EnemyMoveData) -> StringName: return move.id).filter(func(id: StringName) -> bool: return id in TOGETHER and id != _next)
		_next = deck.back() if _next == &"" else deck.pick_random()      # la prima è la loro
		cue(&"tug", global_transform)
		chain.burn(1.1, 0.9)
	_sets += delta
	if _sets > SETS_UP:
		_calm = EVERY * 0.4
		_sets = 0.0


func _first() -> Bound:
	return self if index == 0 else twin


## Ognuno al suo posto: chi farà girare l'altra (o l'altro, da solo) dove c'è spazio, i fratelli in riga davanti al PG, per il resto uno
## di qua e uno di là da lui. INF = nessuno.
func _place() -> Vector3:
	if _lone():
		return _the_stage() if _since > SCREAMS and _since < CryptDead.TWIN_WAIT - 3.4 and _moves.ready_in(&"flail") <= 0.0 else Vector3.INF
	if not _paired() or _first()._sets <= 0.0:
		return Vector3.INF
	match _first()._next if _first()._sets < INSISTS else &"":
		&"whirl":
			var here := _flat(_the_stage() - global_position).length()
			return _the_stage() if here < _flat(_the_stage() - twin.global_position).length() else Vector3.INF
		&"mow":
			var way := _flat(prey_position() - (global_position + twin.global_position) * 0.5).normalized()
			return _either_side(way.cross(Vector3.UP), IN_LINE.x, -way * IN_LINE.y)
	return _either_side(_flat(global_position - twin.global_position).normalized(), AROUND, Vector3.ZERO)


## Uno di qua e uno di là da un punto a `off` dal PG, a `far` metri: di traverso come `across`, o girati quanto basta perché ci stiano
## tutti e due. Il mio posto (INF = non ce n'è).
func _either_side(across: Vector3, far: float, off: Vector3) -> Vector3:
	var pg := prey_position()
	var us := _us()
	var mine := signf(across.dot(global_position - twin.global_position)) * far
	for i in 8:
		var turn := PI / 8.0 * ceili(i / 2.0) * (1.0 if i % 2 else -1.0)
		var middle := pg + off.rotated(Vector3.UP, turn)
		var side := across.rotated(Vector3.UP, turn) * mine
		if free_at(middle + side, us) and free_at(middle - side, us):
			return middle + side
	return Vector3.INF


func _takes_place(delta: float) -> bool:
	var goal := _place()
	if not goal.is_finite():
		return false
	var way := _flat(goal - global_position)
	if way.length() > 0.35:
		_stride(way, data.speed, delta)
	else:
		_pose(clip_idle if _faces(to_prey(), 0.45) else clip_walk)
		_move(Vector3.ZERO, 0.0, delta)
		_face(to_prey(), delta)
	return true


## Cercato una volta sola, appena cominciano, a maglie sempre più strette attorno a dove stanno (non oltre un muro).
func _the_stage() -> Vector3:
	if _stage.is_finite():
		return _stage
	var best := 0.0
	var middle := (global_position + twin.global_position) * 0.5
	_stage = middle
	var eye := Vector3.UP * 1.25
	for grid: Vector2 in [Vector2(3, 1.5), Vector2(1, 0.6), Vector2(1, 0.3)]:
		var from := _stage
		for x in range(-grid.x, grid.x + 1):
			for z in range(-grid.x, grid.x + 1):
				var at := from + Vector3(x, 0.0, z) * grid.y
				if at != middle and get_world_3d().direct_space_state.intersect_ray(_sight(middle + eye, at + eye)):
					continue
				var open := _open_at(at, 4.6) - _flat(at - middle).length() * 0.03
				if open > best:
					best = open
					_stage = at
	twin._stage = _stage
	return _stage


## Metri liberi tutto attorno ad `at`, fino a `far`: senza contare i due e il PG.
func _open_at(at: Vector3, far: float) -> float:
	var space := get_world_3d().direct_space_state
	var eye := Vector3(at.x, global_position.y + 1.25, at.z)
	var open := far
	for i in 16:
		var hit := space.intersect_ray(_sight(eye, eye + _toward(TAU * i / 16.0) * (open + 0.3)))
		if hit and not hit.collider is Enemy:
			open = minf(open, eye.distance_to(hit.position) - 0.2)
	return maxf(open, 0.0)


func _sight(from: Vector3, to: Vector3) -> PhysicsRayQueryParameters3D:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	ray.hit_from_inside = true
	ray.exclude = _us()
	return ray


## I due e il PG: quello che si cerca è il posto fra le pietre.
func _us() -> Array[RID]:
	return [get_rid(), twin.get_rid(), (_player as CollisionObject3D).get_rid()]


## Non picchiano mai insieme: il colpo dell'altro dev'essere già arrivato. Quelle in due vogliono l'altro libero e il posto per farle;
## quelle di chi è solo anche il tempo, prima che l'altro si rialzi.
func can_make(move: EnemyMoveData) -> bool:
	if move.id in ALONE:
		return _lone() and _since + move.lead() * 1.15 + (move.every if move.shape == EnemyMoveData.Shape.SWEEP else 0.0) + 0.6 < CryptDead.TWIN_WAIT and _room_for(move)
	if _paired() and twin._moves.current and not twin._moves.is_open():
		return false
	if not _paired():
		return not move.id in TOGETHER
	var first := _first()
	if move.id in TOGETHER:
		return first._sets > 0.0 and (move.id == first._next or first._sets > INSISTS) and twin._free() and _room_for(move)
	return first._calm < EVERY or twin._held > 0.0


func _free() -> bool:
	return state == State.CHASE and maxf(_held, _open_left) <= 0.0 and _with == null and not _rival and not _fury_due


func _room_for(move: EnemyMoveData) -> bool:
	var to := to_prey()
	var across := _flat(twin.global_position - global_position)
	var wide := across.length()
	match move.id:
		&"snap":
			var at := to.dot(across / wide)
			return wide > 2.4 and wide < SHORT + 0.4 and at > 0.7 and at < wide - 0.7 and absf(to.cross(across / wide).y) < 0.9
		&"yank":
			var his := across - to
			return his.length() > 1.2 and wide < SHORT + 0.7 and (-to).angle_to(his) > deg_to_rad(100.0)
		&"mow":
			return wide > RUN_WIDE.x and wide < RUN_WIDE.y and _plan_run(move, to, across / wide, wide)
		&"whirl":
			return wide > 1.4 and _plan_round(move)
		&"flail":
			return _plan_round(move)
		&"slam":
			_lands_at = minf(_clear(to.normalized(), FALLS_AT.y + LONG_BODY) - LONG_BODY, FALLS_AT.y)
			return _lands_at > FALLS_AT.x
	return true


## Quanti metri ha liberi lungo `way`, senza contare il PG e l'altro.
func _clear(way: Vector3, far: float) -> float:
	var ask := PhysicsTestMotionParameters3D.new()
	ask.from = global_transform.translated(Vector3.UP * LIFTED)
	ask.motion = way * far
	ask.exclude_bodies = [(_player as CollisionObject3D).get_rid(), twin.get_rid()]
	var hit := PhysicsTestMotionResult3D.new()
	return hit.get_travel().length() if PhysicsServer3D.body_test_motion(get_rid(), ask, hit) else far


## La falciata: di traverso alla catena, dalla parte del PG. Falso = non lo prenderebbero, o c'è qualcosa in mezzo.
func _plan_run(move: EnemyMoveData, to: Vector3, side: Vector3, wide: float) -> bool:
	var way := side.cross(Vector3.UP)
	way *= signf(way.dot(to))
	var ahead := to.dot(way)
	var along := to.dot(side)
	if ahead < 2.2 or ahead > move.reach - 1.0 or along < 0.3 or along > wide - 0.3:
		return false
	_way = way
	_far = minf(_clear(way, move.reach), twin._clear(way, move.reach))
	return _far > ahead + 0.9


## Il giro: fin dove arrivano i piedi di chi vola senza prendere un muro, e quanti giri perché cada dove c'è posto.
func _plan_round(move: EnemyMoveData) -> bool:
	var open := _open_at(global_position, move.reach)
	if open < TIGHT or to_prey().length() > open - 0.2:
		return false
	_centre = global_position
	_reach = open
	_from = _angle_of(_flat(twin.global_position - global_position))
	_turn = 1.0 if fposmod(_angle_of(to_prey()) - _from, TAU) > PI else -1.0      # dalla parte lunga: si fa in tempo a leggerlo
	for i in 16:
		_rounds = ROUNDS + i / 24.0
		if twin.free_at(_centre + _toward(_from + _turn * TAU * _rounds) * (_reach - FEET)):
			return true
	return false


static func _angle_of(way: Vector3) -> float:
	return atan2(way.x, way.z)


static func _toward(angle: float) -> Vector3:
	return Vector3(sin(angle), 0.0, cos(angle))


func aim(move: EnemyMoveData, strike: EnemyMoves.Strike) -> void:
	if not (move.id in TOGETHER or move.id in ALONE):
		return
	var across := _flat(twin.global_position - global_position)
	_pair = move
	_struck = false
	match move.id:
		&"snap":
			strike.dir = across.normalized()
			strike.reach = across.length()
			twin._join(self, &"snap", TAUT)
		&"yank":
			twin._join(self, &"yank", PULLS, EnemyMoves.FLIGHT)
		&"mow":
			_gone = 0.0
			strike.origin += across * 0.5
			strike.dir = _way
			strike.reach = _far + 0.7
			strike.width = across.length() + 0.7
			twin._way = _way
			twin._join(self, &"mow", move.windup)
		&"whirl", &"flail":
			_spun = 0.0
			_angle = _from
			_near = across.length()
			strike.dir = _toward(_from)
			strike.reach = _reach
			if move.id == &"whirl":
				twin._join(self, &"lifted", SPINS)
		&"slam":
			_way = strike.dir
			_downed = {}
			strike.reach = _lands_at + LONG_BODY + 0.15
	if move.id in TOGETHER:
		twin._moves.spend(move.id)
		_first()._calm = 0.0
		_first()._sets = 0.0


## Fa la sua parte nella mossa di `leader`: `clip`, che al secondo `at` dà il suo colpo, `early` secondi prima di quello della mossa.
func _join(leader: Bound, clip: StringName, at: float, early := 0.0) -> void:
	_with = leader
	_pair = leader._pair
	_struck = false
	_early = early
	_beside = false
	_detour = Vector3.ZERO
	_restart(clip, 0.15)
	_anim.queue(clip_idle)
	var lead := leader._moves.lead - early
	_crisp = minf(SNAP, at)
	_loading = (at - _crisp) / maxf(lead - _crisp, 0.001)
	load_up(lead)


func _live(delta: float) -> bool:
	return _with != null and _follow(delta)


## Finché dura la mossa dell'altro. Falso = finita: da qui decide di nuovo lui.
func _follow(delta: float) -> bool:
	velocity = Vector3.ZERO
	var going := is_instance_valid(_with) and _with._moves.current == _pair
	if going and not _struck:
		load_up(_with.blow_left() - _early)
		_face(_way if _pair.id == &"mow" else _flat(_with.global_position - global_position), delta)
	elif not going and _aloft:
		_fall(Vector3.ZERO)
	elif not going and (not _struck or _anim.current_animation == clip_idle):
		_leave()
		return false
	return true


## Torna libero. Interrotta prima del colpo, la catena si affloscia.
func _leave() -> void:
	if not _struck:
		_anim.play(clip_idle, 0.25)
	_anim.speed_scale = 1.0
	_cooldown = maxf(randf_range(0.3, 1.2), _with._open_left if is_instance_valid(_with) else 0.0)
	_with = null
	_pair = null


## Chi guida: quello che succede mentre si caricano, e la fine.
func _lead_on(delta: float) -> void:
	if _moves.current != _pair:            # finita, o fermata a metà
		chain.taut = false
		_let_down()
		_pair = null
		return
	if _struck:
		return
	var done := 1.0 - clampf(blow_left() / _moves.lead, 0.0, 1.0)
	match _pair.id:
		&"mow":
			chain.taut = done > 0.7
		&"whirl", &"flail":
			chain.taut = done > REELS.x
			var goal := _centre + _toward(_from) * lerpf(_near, _reach - FEET, smoothstep(REELS.x, REELS.y, done))
			if _lone():
				_haul(goal - _toward(_from) * ARM, delta)
			else:
				twin.slide(_flat(goal - twin.global_position) / delta)
		&"slam":
			_heave(_pair.windup * done if _anim.current_animation != _pair.clip_name else _anim.current_animation_position, delta)


## Il colpo parte: quello che si vede, e l'altro che lo dà con lui.
func speed_up_gesture() -> void:
	super()
	var move := _moves.current
	if move == null:
		return
	if move == _pair:
		_struck = true
		if _paired():
			twin._struck = true
			twin._loading = 1.0
			twin._anim.speed_scale = 1.0
	match move.id:
		&"cuffs", &"flog":
			var last := _moves._strikes.is_empty() and _moves._begun >= _moves._total
			var at := global_position + _ahead() * (1.1 if move.id == &"cuffs" else 1.7)
			_dust_at(at, 9 if last else 4, _ahead() * (0.4 if last else 1.4))
			if last:                       # dall'alto, per terra
				pound(at, 1.0)
				shake(0.3)
		&"snap":
			chain.snap()
			create_tween().tween_callback(chain.set.bind(&"taut", false)).set_delay(SLACK)
			shake(0.45)
			for one: Bound in [self, twin]:
				_dust_at(one.global_position + one._ahead() * 0.3, 8, -one._ahead() * 1.6)
			for i in 5:                    # sale di scatto da terra, con quello che ci stava sopra
				_dust_at(global_position.lerp(twin.global_position, (i + 1) / 6.0), 4, Vector3.ZERO)
		&"yank":
			_drops(1.1)
		&"mow":
			chain.snap(2.4)
			for one: Bound in [self, twin]:
				one._anim.play(&"mow_run", 0.08)
				_dust_at(one.global_position, 12, -_way * 2.2)
		&"whirl", &"flail":
			chain.snap(2.0)
			twin._take_off()
			shake(0.3)
		&"slam":
			chain.snap(2.4)
			create_tween().tween_callback(chain.set.bind(&"taut", false)).set_delay(SLACK)
			_lay_ahead()
			twin._drops(1.6)


func sweep(move: EnemyMoveData, delta: float) -> bool:
	return _run(delta) if move.id == &"mow" else _swing(move, delta)


## Un passo della corsa: alla pari, finché uno dei due trova un muro.
func _run(delta: float) -> bool:
	var stuck := false
	for one: Bound in [self, twin]:
		var before := one.global_position
		one.slide(_way * RUN)
		one._face(_way, delta)
		stuck = stuck or _flat(one.global_position - before).length() < RUN * delta * 0.25
	_gone += RUN * delta
	if Engine.get_physics_frames() % 5 == 0:
		_dust_at(global_position.lerp(twin.global_position, Flurry.dice.randf()), 3, -_way * 1.4)
	var at := _flat(prey_position())
	var hit := Geometry3D.get_closest_point_to_segment(at, _flat(wrist()), _flat(twin.wrist())).distance_to(at) < PREY_BODY + CATCHES
	if stuck or _gone >= _far:
		_moves.stop_sweep()
	return hit


## Un passo del giro: chi fa da perno guarda sempre chi vola, e prende tutto quello che sta fra lui e i suoi piedi.
func _swing(move: EnemyMoveData, delta: float) -> bool:
	_spun += delta
	var was := _angle
	_angle = _from + _turn * TAU * _rounds * pow(clampf(_spun / move.every, 0.0, 1.0), WINDS)
	rotation.y = _angle
	twin.global_position = Vector3(_centre.x, twin.global_position.y, _centre.z) + _toward(_angle) * (_reach - FEET)
	twin.rotation.y = _angle + PI
	if Engine.get_physics_frames() % 3 == 0:
		_dust_at(_centre + _toward(_angle) * _reach * Flurry.dice.randf_range(0.6, 1.0), 3, _toward(_angle + _turn * PI * 0.5) * 2.4)
	return _until_prey(was) <= absf(_angle - was)


## Radianti che mancano alla catena, da `angle`, per arrivare sul PG (INF = è fuori dal cerchio).
func _until_prey(angle: float) -> float:
	var to := to_prey()
	var far := to.length()
	if far > _reach + PREY_BODY:
		return INF
	var wide := asin(minf((PREY_BODY + CATCHES) / maxf(far, 0.01), 1.0))
	return maxf(fposmod((_angle_of(to) - angle) * _turn + wide, TAU) - wide * 2.0, 0.0)


func sweep_in() -> float:
	var move := _moves.current
	if move.id == &"mow":
		var to := _flat(prey_position() - (global_position + twin.global_position) * 0.5)
		var ahead := to.dot(_way)
		if ahead < 0.0 or ahead > _far - _gone + 1.0 or absf(to.cross(_way).y) > _flat(twin.global_position - global_position).length() * 0.5 + CATCHES:
			return INF
		return maxf(ahead - 1.1, 0.0) / RUN
	var full := TAU * _rounds
	var goal := absf(_angle - _from) + _until_prey(_angle)
	return pow(goal / full, 1.0 / WINDS) * move.every - _spun if goal <= full else INF


## L'hanno preso in pieno: la corsa finisce lì.
func got_prey(move: EnemyMoveData) -> void:
	if move.id == &"mow":
		_moves.stop_sweep()


func sweep_over(move: EnemyMoveData) -> void:
	chain.taut = false
	if move.id == &"mow":
		for one: Bound in [self, twin]:
			one.velocity = Vector3.ZERO
			one._anim.play(&"mow_end", 0.06)
			one._anim.queue(clip_idle)
			one._push = _way * 3.4
	elif _lone():
		_let_down()
	else:
		twin._fall(_toward(_angle + _turn * PI * 0.5))


## Dalla striscia della corsa ci si toglie di fianco, dalla parte più vicina.
func way_out() -> Vector3:
	if _pair and _pair.id == &"mow":
		var side := _way.cross(Vector3.UP)
		return side * signf(_flat(prey_position() - (global_position + twin.global_position) * 0.5).dot(side))
	return super()


## Se ne fermano uno mentre fanno una cosa in due, finisce lì anche per l'altro. Chi vola non lo ferma niente.
func hold(seconds: float) -> void:
	if _aloft:
		return
	if _with:
		_with._break_off()
	super(seconds)


func _break_off() -> void:
	if not _moves.current:
		return
	_moves.cancel()
	state = State.CHASE
	_cooldown = 0.8
	_anim.speed_scale = 1.0
	_anim.play(clip_idle, 0.25)


# --- chi vola -----------------------------------------------------------------------------------------------------------------------------

## La catena se lo porta via coi piedi per aria: finché vola non tocca nessuno e nessuno lo tocca. Vale anche per chi è a terra.
func _take_off() -> void:
	_anim.speed_scale = 1.0
	_anim.play(&"flier", 0.1 if health.is_alive() else 0.22)
	_dust_at(global_position, 12, Vector3.ZERO)
	if health.is_alive():
		_leave_ground()


func _leave_ground() -> void:
	_aloft = true
	_layer = collision_layer
	collision_layer = 0


## Lasciato andare: cade di petto, striscia verso `way` e si rialza.
func _fall(way: Vector3) -> void:
	_aloft = false
	collision_layer = _layer
	_anim.speed_scale = 1.0
	_anim.play(&"flier_end", 0.05)
	_anim.queue(clip_idle)
	_push = way * FLUNG


## Il salto di `yank`: lo tira la catena.
func fly(at: Vector3, height: float) -> void:
	if not _aloft:
		_leave_ground()
		chain.snap(1.8)
		_dust_at(global_position, 12, -_ahead() * 1.6)
		_dust_at(twin.global_position, 9, -twin._ahead() * 1.2)
	super(at, height)


func touch_down() -> void:
	if _aloft:
		_aloft = false
		collision_layer = _layer
		chain.taut = false
	super()


func push(direction: Vector3, speed: float) -> void:
	if not _aloft:
		super(direction, speed)


# --- la frusta delle sorelle --------------------------------------------------------------------------------------------------------------

## La catena spezzata che pende dall'altro polso: per frustare ne srotola un metro. La scia del colpo segue quella (BlowTrail).
func _whip() -> void:
	var on := state == State.ATTACK and _moves.current != null and _moves.current.id == &"flog"
	if on and not _lash:
		_lash = GraveChain.new()
		_lash.out = STUB
		get_parent().add_child(_lash)
		_lash.global_position = global_position
		_lash.wear(_lit.body.albedo_color, light())
		var other := _bones().find_bone(&"RightLowerArm")
		_lash.hold(0, _bone_point.bind(other, _bones().get_bone_global_rest(other).affine_inverse() * (RING * Vector3(-1.0, 1.0, 1.0))))
		_blade = Node3D.new()
		for point: Array in [["Grip", 0.15], ["Tip", LASH]]:
			var spot := Node3D.new()
			spot.name = point[0]
			spot.position.y = point[1]
			_blade.add_child(spot)
		var hand := Node3D.new()
		hand.name = "HandR"
		_bones().add_child(hand)
	if not _lash:
		return
	_lash.out = LASH if on else STUB
	var shown := on or _lash._long > STUB + 0.05
	if shown != _lash.visible or (on and not _blade.is_inside_tree()):
		_lash.visible = shown
		_bones().set_bone_pose_scale(_bones().find_bone(&"Links"), Vector3.ONE * (0.001 if shown else 1.0))
	var hand := _bones().get_node(^"HandR")
	if on and not _blade.is_inside_tree():
		hand.add_child(_blade)
	elif not on and _blade.is_inside_tree():
		hand.remove_child(_blade)
	var along := (_lash.tip(1) - _lash.tip(0)).normalized()
	if on and along != Vector3.ZERO:       # appena fatta è ancora tutta nel pugno
		_blade.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, along)) if along.y > -0.999 else Basis.FLIP_Y, _lash.tip(0))


# --- rimasto solo -------------------------------------------------------------------------------------------------------------------------

## Finché l'altro è in piedi non è finita: resta a terra dov'è, attaccato. Quando cade anche lui se ne vanno insieme.
func _pass_away(falls: float) -> void:
	if _with:
		_with._break_off()
		_with = null
	_pair = null
	_time_cues(clip_dead)
	if _paired():
		_lie_down()
		state_changed.emit()
		twin._left_alone()
		return
	super(falls)
	if _lone():
		twin._go_too()
	if chain:
		chain.let_go()


func _go_too() -> void:
	super._pass_away(1.2)


## L'altro è caduto: urla, si avvolge la catena al pugno e da qui se lo porta dietro.
func _left_alone() -> void:
	_since = 0.0
	_called = false
	_moves.phase = 2
	_on_phase(2)
	chain.out = LEASH


## È di nuovo in piedi: l'ha tirato su lui.
func _no_longer_alone() -> void:
	if _moves.phase == 1:
		return
	_moves.phase = 1
	_fury_due = false
	chain.out = GraveChain.LONG
	_flare(&"body", FLASH, EYES, 1.4)
	if _free():
		rotation.y = _angle_of(_flat(twin.global_position - global_position))
		_play_through(&"yank")


## Chi è a terra segue la catena: la mano per prima, il corpo dietro.
func _drag(delta: float) -> void:
	var to := _flat(wrist() - twin.wrist())
	var far := to.length() - LEASH
	if far > 0.0:
		_haul(twin.wrist() + to.normalized() * minf(far, HAULS * delta), delta)


## Porta la mano dell'altro in `goal`, sul piano: il corpo ci gira dietro e striscia.
func _haul(goal: Vector3, delta: float) -> void:
	var was := twin.global_position
	var way := _flat(goal - was)
	if way.length() < 0.05:
		return
	twin.rotation.y += clampf(_flat(twin.wrist() - was).signed_angle_to(way, Vector3.UP), -5.0 * delta, 5.0 * delta)
	var hand := _flat(twin.wrist() - was)
	twin.global_position = Vector3(goal.x - hand.x, was.y, goal.z - hand.z)
	var step := twin.global_position - was
	if Flurry.dice.randf() < step.length() * 5.0:
		_dust_at(twin.global_position, 2, step / maxf(delta, 0.001) * 0.3)
	_scraping(step.length() / maxf(delta, 0.001))


## Il ferro e il corpo che strisciano sulla pietra, a `speed` m/s.
func _scraping(speed: float) -> void:
	if not _scrape:
		_scrape = AudioStreamPlayer3D.new()
		_scrape.stream = DRAG
		_scrape.bus = &"SFX"
		_scrape.unit_size = 5.0
		_scrape.volume_db = -60.0
		_scrape.autoplay = true
		twin.add_child(_scrape)
	_dragging = maxf(_dragging, minf(speed / 2.0, 1.0))


func _process(delta: float) -> void:
	if is_instance_valid(_scrape):
		_dragging = maxf(_dragging - delta * 4.0, 0.0)
		_scrape.volume_db = linear_to_db(maxf(_dragging, 0.001)) - 4.0


## `slam`: se lo carica in spalla e lo fa passare sopra la testa, rigido come un maglio. `at` = secondo della clip.
func _heave(at: float, delta: float) -> void:
	chain.taut = true
	if at < HEAVES:
		var to := _flat(global_position - twin.wrist())
		_haul(twin.wrist() + to.normalized() * minf(maxf(to.length() - 0.7, 0.0), HAULS * delta), delta)
		return
	if _downed.is_empty():
		_downed = {turn = twin.global_basis.get_rotation_quaternion(), wrist = twin.wrist(), hand = twin.global_transform.affine_inverse() * twin.wrist(), floor = twin.global_position.y}
	var fists := (bone_at(&"LeftHand").origin + bone_at(&"RightHand").origin) * 0.5
	var top := Basis.looking_at(Vector3.UP, -_way).get_rotation_quaternion()      # la mano in basso, i piedi al cielo
	var turn: Quaternion
	var hand: Vector3
	if at < OVERHEAD:
		var k := smoothstep(HEAVES, OVERHEAD, at)
		turn = (_downed.turn as Quaternion).slerp(top, k)
		hand = (_downed.wrist as Vector3).lerp(fists - turn * Vector3.BACK * 0.45, minf(k * 1.6, 1.0))
	else:
		var k := pow(clampf((at - OVERHEAD) / (SMASHES - OVERHEAD), 0.0, 1.0), 1.6)
		turn = top.slerp(_lying(), k)
		hand = (fists - turn * Vector3.BACK * 0.45).lerp(_falls_at(), k * k)
	twin.global_transform = Transform3D(Basis(turn), hand - turn * _downed.hand)


## Steso davanti a lui, la mano incatenata dalla sua parte.
func _lying() -> Quaternion:
	return Quaternion(Vector3.UP, _angle_of(-_way))


func _falls_at() -> Vector3:
	return Vector3(global_position.x, _downed.floor + _downed.hand.y, global_position.z) + _way * _lands_at


func _lay_ahead() -> void:
	if _downed.is_empty():                   # colpo arrivato senza che la clip andasse avanti (prove)
		return
	twin.global_transform = Transform3D(Basis(_lying()), _falls_at() - _lying() * _downed.hand)
	_downed = {}


## Chi era in aria torna a terra: finito il giro, o se fermano chi lo faceva girare.
func _let_down() -> void:
	if not _lone():
		return
	if not _downed.is_empty():               # a metà di `slam`: cade dov'è
		twin.global_transform = Transform3D(Basis(Vector3.UP, twin.global_basis.get_euler().y), Vector3(twin.global_position.x, _downed.floor, twin.global_position.z))
		_downed = {}
	elif twin._anim.current_animation == &"flier":
		twin._anim.play(clip_dead, DROPS)
		twin._anim.seek(twin._anim.current_animation_length, true)
		create_tween().tween_callback(twin._drops.bind(1.2)).set_delay(DROPS)


## Tirato su dalla catena, non esce dal pavimento.
func rise(_seconds := 0.9) -> void:
	hold(_anim.get_animation(&"revive").length - 0.05)
	_anim.speed_scale = 1.0
	_anim.play(&"revive", 0.0)
	_anim.advance(0.0)
	_anim.queue(clip_idle)


# --- dalle bare ---------------------------------------------------------------------------------------------------------------------------

func idle_clip() -> Animation:
	return _anim.get_animation(&"stand")


## La catena esce dalla bara sotto il coperchio, ai piedi, dalla parte dell'altro: chi entra la vede prima di loro.
func bury() -> void:
	clip_idle = &"stand"
	_anim.play(&"stand", 0.0)
	if not chain:
		return
	var side := -1.0 if index == 0 else 1.0            # quella del ferro; la catena esce verso l'altro
	var foot := global_position + Vector3(-0.22 * side, 0.0, -CoffinRise.STEP_OUT)
	_tomb = foot + Vector3(0.55 * side, 0.36, -1.15)
	chain.lay(index, Vector3(global_position.x, foot.y, foot.z - CoffinRise.OUTSIDE.z), foot + Vector3(0.0, CoffinRise.OUTSIDE.y + 0.02, 0.02), foot + Vector3(-0.1 * side, 0.25, 0.3))


func take_up_lasts() -> float:
	return _anim.get_animation(&"wake").length + (0.9 if index == 0 else ANSWERS)


## In piedi tutti e due: uno guarda il ferro e strattona, dall'altra parte rispondono, e i colli si raddrizzano con uno schiocco.
func take_up() -> void:
	_out = true
	while _paired() and not twin._out:
		await get_tree().physics_frame
	if index == 1:
		await get_tree().create_timer(ANSWERS, false).timeout
	clip_idle = &"idle"
	_anim.play(&"wake", 0.15)
	_anim.queue(clip_idle)
	_time_cues(&"wake")
	await get_tree().create_timer(_anim.get_animation(&"wake").length, false).timeout


## Gli istanti di una clip mentre la sua fisica è ferma: nella bara, o da morto.
func _time_cues(clip: StringName) -> void:
	for mark: Array in _anim.get_animation(clip).get_meta(&"cues", []):
		get_tree().create_timer(mark[0], false).timeout.connect(_act_cue.bind(mark))


func _act_cue(mark: Array) -> void:
	cue(mark[1], bone_at(mark[2]))
