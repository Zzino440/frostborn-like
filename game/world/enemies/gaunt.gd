class_name Gaunt
extends CryptFigure
## Lo Scarno (docs/dungeon.md → «Le figure delle cripte»): pelle e ossa, va a quattro zampe e colpisce con gli artigli. Due modi di
## combattere. Chi salta (capelli lunghi e sudario): piomba addosso a chi si allontana, si toglie di lato, poi tre salti di fila. Chi
## beve (calvo, le vene accese): si tuffa lungo una striscia, morde, aspira l'aria davanti a sé; quello che toglie al PG se lo riprende
## (CryptDead). A metà vita urla e da lì si sfianca: finita una raffica, o se la si schiva, resta a testa bassa senza fiato.
## Modello e clip da script (tools/sculpt). Mosse di tutti e due in data/enemies/enemy_gaunt.tres, di ognuno in
## data/crypts/moves/gaunt_*.tres.

const BLOOD := Color(1.0, 0.11, 0.05)
const DRAWN := Color(5.5, 0.55, 0.3)   ## le gocce che si beve: laggiù Flurry le scurisce (`Flurry.INDOORS`)
const SWALLOWS := 0.4                  ## secondi in cui il sangue gli arriva in bocca
const VEINS := preload("res://assets/creatures/gaunt/creature_gaunt_base_veins_v01.jpg")
const DROP := preload("res://assets/third_party/freesound/crypts/gaunt_drop_01.ogg")        ## ossa che si rimontano, poi le mani a terra: a tempo con la clip
const BREATH := preload("res://assets/third_party/freesound/crypts/gaunt_breath_01.ogg")
const DRINK := preload("res://game/world/enemies/sounds/gaunt_drink.tres")
const VEINS_FULL := 6.0
const HEART := 1.3                     ## secondi fra un battito e l'altro di chi beve; in furia la metà
const EYES_FURY := 4.2
const SPENT := {&"frenzy": 1.55, &"leaps": 3.55}   ## secondo della clip da cui è senza fiato
const DROPS := 1.18                    ## secondo di `drop` in cui cade sulle mani…
const HISSES := 1.44                   ## …e in cui alza la testa e prende la prima aria
const LEAVES := 0.10                   ## `hop_l` e `hop_r`: quando stacca da terra…
const LANDS_AT := 0.40                 ## …e quando la ritocca
const SKIDS := 3.4                     ## m/s con cui scivola ancora, finito il tuffo
const SCREAMS := 0.58                  ## secondo di `shriek` in cui esplode l'urlo…
const FALLS_BACK := 1.66               ## …e in cui ricade sulle mani

@export var drinks := false            ## beve invece di saltare

var _aloft := false
var _trail_in := 0.0
var _beat := 0.0
var _fan: BreathFan


func _ready() -> void:
	super()
	_model.find_child("Hair", true, false).visible = not drinks
	if drinks:
		_lit.body.emission_texture = VEINS
	_anim.get_animation(&"stand").loop_mode = Animation.LOOP_LINEAR


func dress(who: CryptDeadData, _i := 0) -> void:
	drinks = who.attitude == CryptDeadData.Attitude.DRINKS


func light() -> Color:
	return BLOOD if drinks else super()


func warm(holder: Node3D, at: Vector3) -> void:
	super(holder, at)
	if drinks:
		BreathFan.warm(holder, at)


## L'urlo a metà vita è una clip del modello.
func _prepare_moves() -> void:
	fury = _anim.get_animation(&"shriek").duplicate()
	fury.set_meta(&"cues", [[0.02, &"breath", &"Head"], [SCREAMS, &"burst", &"Head"], [FALLS_BACK, &"land", &"Hips"]])
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	if drinks:
		_beat = fposmod(_beat + delta / HEART * _moves.phase, 1.0)
		_lit.body.emission = BLOOD * (0.7 + 0.8 * _thump(_beat - 0.1) + 0.5 * _thump(_beat - 0.35))
	var move := _moves.current if state == State.ATTACK else null
	if move and move.id == &"inhale" and not _moves._strikes.is_empty():
		_breathe_in(move)
	elif _fan:
		_fan.stop()
		_fan = null
	if move and move.id == &"pounce" and _moves._dash_left > 0.0:
		_rip(delta)


# --- i colpi arrivano ---------------------------------------------------------------------------------------------------------------------

func speed_up_gesture() -> void:
	super()
	if _moves.current == null:
		return
	match _moves.current.id:
		&"rake", &"frenzy":
			_dust_at(global_position + _ahead() * 1.1, 5, _ahead() * 1.4)
			shake(0.12)
		&"bite":
			shake(0.2)
		&"leap", &"leaps":
			_touches(1.0)
		&"inhale":
			_flare(&"body", VEINS_FULL, _burning(), 0.9)


func cue(what: StringName, at: Transform3D) -> void:
	super(what, at)
	match what:
		&"land":
			_touches(0.8)
		&"breath":
			sound(BREATH, self)


## Un battito, forte in `at` 0.
func _thump(at: float) -> float:
	return exp(-pow(at / 0.07, 2.0))


## Quanto sono accesi occhi e vene quando non succede niente.
func _burning() -> float:
	return EYES_FURY if _moves.phase > 1 else EYES


## Cade sulle mani: polvere tutto attorno, la camera trema.
func _touches(force: float) -> void:
	pound(global_position, 1.3 * force)
	_dust_at(global_position + _ahead() * 0.5, roundi(18.0 * force), Vector3.ZERO)
	shake(0.5 * force)


func _burst_out() -> void:
	super()
	SweepRing.spawn(self, 5.0, Color(light(), 0.7), light().lerp(Color.WHITE, 0.5), 0.5)
	_flare(&"body", VEINS_FULL, EYES_FURY, 1.4)
	_motes(20, 2.6)


## Tornato al suo posto a vita piena si calma.
func _set_state(value: State) -> void:
	super(value)
	if value == State.IDLE:
		_lit.body.emission_energy_multiplier = EYES


## Schivato mentre si sfianca: il resto della raffica non c'è più, gli mancano le forze adesso.
func overreach(window := WINDOW, parried := false) -> void:
	var move := _moves.current
	var was := _open_left
	super(window, parried)
	if move and _open_left > was and SPENT.has(move.id):
		_anim.play(move.clip_name, 0.22)
		_anim.seek(SPENT[move.id])
		_anim.queue(clip_idle)


# --- salti, scarti, tuffi -----------------------------------------------------------------------------------------------------------------

func fly(at: Vector3, height: float) -> void:
	if not _aloft:
		_aloft = true
		_dust_at(global_position, 12, -_ahead() * 1.6)
	super(at, height)


func touch_down() -> void:
	_aloft = false
	super()


## Lo scarto ha una clip per parte, già alla velocità della strada che fa.
func step_pose(way: Vector3, seconds: float) -> void:
	_restart(&"hop_l" if way.dot(global_basis.x) > 0.0 else &"hop_r", 0.06)
	_anim.seek(LEAVES)
	_anim.speed_scale = (LANDS_AT - LEAVES) / seconds
	_anim.queue(clip_idle)
	_dust_at(global_position, 7, -way * 1.8)


func end_dash() -> void:
	if _moves.current.shape == EnemyMoveData.Shape.STEP:      # la clip dello scarto va avanti da sé
		velocity = Vector3.ZERO
		_anim.speed_scale = 1.0
		_dust_at(global_position, 6, Vector3.ZERO)
		return
	super()
	_push = _ahead() * SKIDS
	_anim.play(&"skid", 0.06)
	_anim.queue(clip_idle)
	_dust_at(global_position + _ahead() * 0.6, 16, _ahead() * 1.8)
	sound(data.step_sound, self, 0.7)


## Le unghie nel pavimento mentre corre: polvere dietro e qualche favilla.
func _rip(delta: float) -> void:
	_trail_in -= delta
	if _trail_in > 0.0:
		return
	_trail_in = 0.05
	_dust_at(global_position - _ahead() * 0.4, 4, -_ahead() * 1.2)
	var side := _flat(global_basis.x) * (0.3 if Flurry.dice.randf() < 0.5 else -0.3)
	Burst.spawn(get_parent(), global_position + _ahead() * 0.7 + side + Vector3.UP * 0.05, {count = 4, color = Color(1.0, 0.66, 0.28), size = 0.03, speed = 2.4, seconds = 0.25, fall = -7.0, radius = 0.04, lift = 0.8, spread = 50.0, glow = true})


# --- chi beve -----------------------------------------------------------------------------------------------------------------------------

## Aspira: aria e polvere del ventaglio davanti a lui corrono verso la bocca, sempre più in fretta.
func _breathe_in(move: EnemyMoveData) -> void:
	var left := blow_left()
	var dir := _moves._strikes[0].dir
	if not _fan:
		_fan = BreathFan.spawn(self, _mouth(), dir, move.reach, move.arc_deg, left, {near = BLOOD})
	_fan.follow(_mouth())
	if left < 0.8:
		var way := dir.rotated(Vector3.UP, deg_to_rad(Flurry.dice.randf_range(-0.5, 0.5) * move.arc_deg))
		_draw_in(global_position + way * Flurry.dice.randf_range(1.5, move.reach) + Vector3.UP * 0.1, _mouth(), lerpf(0.3, 0.55, left), false)


## Ha ferito il PG: quello che gli ha tolto gli corre in bocca e le vene si accendono.
func drank(from: Vector3) -> void:
	var mouth := _mouth()
	var way := _flat(from - mouth)
	BreathFan.spawn(self, mouth, way, way.length() + 0.4, 24.0, SWALLOWS, {near = BLOOD, far = BLOOD, thick = 0.45, fast = 2.2})
	for i in 10:
		var spot := from + Vector3(Flurry.dice.randf_range(-0.25, 0.25), Flurry.dice.randf_range(0.6, 1.5), Flurry.dice.randf_range(-0.25, 0.25))
		_draw_in(spot, mouth, Flurry.dice.randf_range(0.25, 0.5), true)
	_flare(&"body", VEINS_FULL, _burning(), 1.1)
	sound(DRINK, self)


func _mouth() -> Vector3:
	return bone_at(&"Head").origin + _ahead() * 0.12


## Una goccia di sangue, o uno sbuffo di polvere, che in `seconds` arriva da `from` a `to`.
func _draw_in(from: Vector3, to: Vector3, seconds: float, blood: bool) -> void:
	Flurry.puff(from, 1, {color = DRAWN if blood else BarrowKit.DUST, ahead = (to - from) / seconds, speed = 0.0, lift = 0.0, fall = 0.0, drag = 0.0,
			size = 0.2 if blood else 0.3, life = seconds, spread = 0.0, bits = 1.0 if blood else 0.0})


# --- dalla bara ---------------------------------------------------------------------------------------------------------------------------

## Dalla bara scende in piedi, come chiunque.
func idle_clip() -> Animation:
	return _anim.get_animation(&"stand")


func bury() -> void:
	clip_idle = &"stand"
	_anim.play(&"stand", 0.0)


func take_up_lasts() -> float:
	return _anim.get_animation(&"drop").length


## La testa si piega di lato, le ossa scrocchiano, e cade in avanti sulle mani: da qui va a quattro zampe.
func take_up() -> void:
	clip_idle = &"idle"
	_anim.play(&"drop", 0.12)
	_anim.queue(clip_idle)
	sound(DROP, self)
	await get_tree().create_timer(DROPS, false).timeout
	_touches(1.0)
	await get_tree().create_timer(HISSES - DROPS, false).timeout
	sound(BREATH, self)
	_flare(&"body", VEINS_FULL, EYES, 1.2)
	await get_tree().create_timer(take_up_lasts() - HISSES, false).timeout
