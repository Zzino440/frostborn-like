class_name LordKing
extends Enemy
## I re dei tumuli che hanno il corpo del signore (docs/dungeon.md → «I gesti dei re»): Vemund artiglia, ulula e carica a quattro zampe,
## Ketill batte i pugni come sull'incudine e lancia le braci, Skarde tira su il gelo con le mani. Mosse e numeri stanno in
## data/enemies/enemy_king_*.tres, i gesti li cuoce tools/godot/bake_king_clips.gd. Qui quello che si vede attorno, ognuno del suo
## colore: quello che esce da mani e bocca (`cue`), i colpi che arrivano, la corsa che frena o si schianta, la furia a metà vita.

enum Soul { WIND, EMBERS, FROST }

const GLOW := {Soul.WIND: Color(0.62, 0.86, 0.92), Soul.EMBERS: Color(1.0, 0.34, 0.06), Soul.FROST: Color(0.42, 0.78, 1.0)}
const BREATH := {Soul.WIND: Color(0.95, 1.0, 1.05, 0.4), Soul.EMBERS: Color(0.3, 0.22, 0.17, 0.6), Soul.FROST: Color(0.8, 1.05, 1.3, 0.36)}   ## Flurry la scurisce
const SPARKS := {Soul.WIND: {size = 0.05, seconds = 0.7, fall = -0.5, drag = 1.6}, Soul.EMBERS: {size = 0.04, seconds = 0.7, fall = -5.0, drag = 0.8},
		Soul.FROST: {size = 0.065, seconds = 0.6, fall = -5.0, drag = 0.8}}
const PUSHES := 3.2                    ## m/s con cui scivola ancora quando frena
const STUNNED := 2.2                   ## secondi a terra dopo aver preso in pieno un pilastro: è il momento per colpirlo
const BUTTS := 0.5                     ## finita la corsa a mezzo metro da un pilastro, ci sbatte lo stesso
const SHAKES := 2.4                    ## un suo colpo a terra fa ballare i pilastri fino a tanti metri oltre il segno
const DIM := 0.1                       ## occhi e crepe mentre si raccoglie, prima della furia…
const FLARE := 3.0                     ## …quando esplode…
const FURIOUS := 1.6                   ## …e da lì in poi
const GRAVEL := preload("res://game/player/footstep_gravel.tres")
const FIRE := preload("res://game/world/enemies/sounds/fire_burst.tres")
const ICE := preload("res://game/world/enemies/sounds/ice_crack.tres")
const PILLAR_ICON := preload("res://assets/ui/icons/ui_rock.tres")

@export var soul := Soul.WIND
@export var dashes: Dictionary[StringName, Animation] = {}     ## la corsa di chi carica: `run`, `brake`, `crash`, `stun` (contro un pilastro)

var _eyes: Array[BaseMaterial3D] = []  ## quello che in lui fa luce, su copie sue
var _lit := 1.0
var _dust_in := 0.0
var _rammed: BarrowPillar              ## il pilastro contro cui sta finendo la corsa


func _ready() -> void:
	super()
	var library := AnimationLibrary.new()
	for id in dashes:
		library.add_animation(id, dashes[id])
	_anim.add_animation_library(&"dash", library)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var was := mesh.get_active_material(i) as BaseMaterial3D
			if mesh.visible and was and was.emission_enabled:
				_eyes.append(was.duplicate())
				_lit = was.emission_energy_multiplier
				mesh.set_surface_override_material(i, _eyes[-1])


func _physics_process(delta: float) -> void:
	super(delta)
	if _moves._dash_left > 0.0:
		_dust_in -= delta
		if _dust_in <= 0.0:
			_dust_in = 0.06
			Passing.stir(self, global_position - _ahead() * 0.5, 6, -_ahead() * 1.6, 0.4)


func _ahead() -> Vector3:
	return _flat(global_basis.z).normalized()


# --- la furia -----------------------------------------------------------------------------------------------------------------------------

## Gli occhi si spengono mentre si raccoglie, e da quando esplode restano più accesi.
func _rage() -> void:
	super()
	create_tween().tween_method(_shine, 1.0, DIM, 0.15)


func _shine(much: float) -> void:
	for eye in _eyes:
		eye.emission_energy_multiplier = _lit * much


# --- la sala combatte con lui -------------------------------------------------------------------------------------------------------------

## Quello che fa fare alla sala lo sa fare solo nella sua (nel tumulo senza fondo può stare in un'altra).
func can_make(move: EnemyMoveData) -> bool:
	return super(move) and (move.id != &"flood" or get_parent() is BarrowForgeHall)


## Ketill: a ogni martellata la gola trabocca dove dice la sala. Vemund: il pilastro che ha sulla strada trema già mentre punta i piedi,
## e la striscia a terra arriva fin lì: dietro non passa.
func aim(move: EnemyMoveData, strike: EnemyMoves.Strike) -> void:
	super(move, strike)
	var forge := get_parent() as BarrowForgeHall
	if move.id == &"flood" and forge:
		forge.overflow(strike, prey_position(), _moves.lead)
	if move.shape == EnemyMoveData.Shape.CHARGE:
		var pillar := BarrowPillar.on_the_way(self, strike.origin, strike.dir, strike.reach, _girth)
		if pillar:
			strike.reach = maxf(_flat(pillar.global_position - strike.origin).dot(strike.dir), 1.0)
			pillar.tremble(_moves.lead)


## Un pilastro è tondo: preso non proprio in mezzo ci scivolava attorno. Qui la corsa finisce lì.
func slide(at_speed: Vector3) -> void:
	_rammed = BarrowPillar.on_the_way(self, global_position, at_speed.normalized(), at_speed.length() * get_physics_process_delta_time(), _girth)
	super(at_speed)
	if _rammed:
		_moves._dash_left = 0.0


func _brake() -> void:
	pass


## Finita la corsa: contro un muro ci sbatte la testa, all'aperto pianta mani e piedi e scivola.
func end_dash() -> void:
	super()
	if not health.is_alive():
		return
	var pillar := _rammed if _rammed else BarrowPillar.on_the_way(self, global_position, _ahead(), BUTTS, _girth)
	_rammed = null
	if pillar:
		_ram(pillar)
		return
	_tell_pillars()
	var wall := _against_wall()
	_anim.play(&"dash/crash" if wall else &"dash/brake", 0.06)
	_anim.queue(clip_idle)
	if not wall:
		_push = _ahead() * PUSHES
		return
	BarrowKit.sound(self, BarrowKit.SLAB, global_position + Vector3.UP, 2.0, 0.9)
	shake(0.8)
	BarrowKit.rattle(self, global_position, 0.0, 5)
	Flurry.puff(global_position + _ahead() * 0.9 + Vector3.UP * 1.4, 26, {color = Color(Flurry.STONE, 0.45), speed = 1.2, lift = 0.2, size = 0.42, life = 1.2, fall = 1.4,
			spread = Vector3(0.5, 0.7, 0.5), bits = 0.35})


## Un pilastro preso di testa: crolla lui, e il re va giù con un ginocchio a terra. Le cariche che restavano non partono (`hold`).
func _ram(pillar: BarrowPillar) -> void:
	Progress.first("pillars")              # l'ha visto coi suoi occhi: non serve più dirlo
	voice(_moves.current.impact_sound)
	pillar.topple(_ahead())
	hold(STUNNED)
	_cooldown = _held                      # la pausa dopo la carica è questa: appena in piedi ricomincia
	_anim.speed_scale = 1.0
	_anim.play(&"dash/stun", 0.06)
	_anim.queue(clip_idle)
	_open_left = _held
	HoldMark.put(self, _held, OPEN)
	_voice.cry(EnemyVoice.ROAR, data.hit_sound, 0.8)
	shake(1.1)
	BarrowKit.rattle(self, global_position, 0.0, 6)


## La prima carica che gli va a vuoto: una volta sola si dice cosa può fare la sala.
func _tell_pillars() -> void:
	if get_tree().get_first_node_in_group(BarrowPillar.GROUP) and Progress.first("pillars"):
		GameEvents.notice.emit(PILLAR_ICON, "Le colonne ballano", "Quando carica, mettine una fra te e lui")


# --- i colpi arrivano ---------------------------------------------------------------------------------------------------------------------

func speed_up_gesture() -> void:
	super()
	var move := _moves.current
	match move.id:
		&"swing":
			var hand := bone_at(&"LeftHand" if String(_anim.current_animation).ends_with("_b") else &"RightHand").origin
			Passing.stir(self, global_position + _ahead() * 1.8, 10, _ahead() * 1.4, 0.7)
			_sparks(hand, 10, 2.6)
			shake(0.18)
		&"slam", &"slams", &"ring", &"flood":
			_sparks(global_position + _ahead() * move.ahead + Vector3.UP * 0.15, 20, 4.5)
			if soul == Soul.FROST:         # il ghiaccio non alza polvere da sé (EnemyMoves.impact)
				pound(global_position, move.reach)
		&"howl":
			SweepRing.spawn(self, 6.0, Color(GLOW[soul], 0.5), GLOW[soul], 0.7)
			pound(global_position, 1.6)
			shake(0.4)
		&"dead":
			pound(global_position, 2.2)
			shake(0.3)
		&"embers", &"freeze":
			shake(0.15)


func _on_died() -> void:
	super()
	get_tree().create_timer(_anim.get_animation(clip_dead).length * LANDS, false).timeout.connect(func() -> void:
		pound(global_position, 2.4)
		shake(0.7))


# --- quello che si vede attorno ------------------------------------------------------------------------------------------------------------

func cue(what: StringName, at: Transform3D) -> void:
	super(what, at)
	var spot := at.origin
	match what:
		&"knock":                          # nocche a terra
			sound(data.step_sound, self, 0.8)
			shake(0.12)
			if soul != Soul.WIND:
				_sparks(spot, 5, 1.8)
		&"scrape":                         # il piede raspa
			sound(GRAVEL, self, 0.7, 3.0)
		&"slide":
			sound(GRAVEL, self, 0.6, 4.0)
		&"bang":                           # un pugno sul petto, o sull'altro come sull'incudine
			sound(BarrowKit.HAMMER if soul == Soul.EMBERS else data.bite_hit_sound, self, 0.9, 2.0)
			shake(0.2)
			if soul == Soul.EMBERS:
				_sparks(spot, 18, 3.4)
			else:
				Flurry.puff(spot + _ahead() * 0.15, 8, {color = BarrowKit.DUST, ahead = _ahead() * 0.8, speed = 0.9, lift = 0.2, size = 0.26, life = 0.8, fall = 1.4, bits = 0.3})
		&"gather":                         # la forza gli si raccoglie addosso
			Burst.spawn(get_parent(), spot, {count = 12, color = Color(GLOW[soul], 0.9), size = 0.055, speed = 0.2, seconds = 0.4, fall = 0.0, radius = 0.75, lift = 0.0, pull = 9.0, glow = true})
		&"scoop":
			sound(GRAVEL, self, 1.15, -2.0)
			_sparks(spot, 8, 1.6)
		&"throw":
			sound(FIRE, self, 1.5, -9.0)
			_sparks(spot, 8, 2.4)
		&"crack":
			sound(ICE, self, 1.2, -4.0)
		&"drag":                           # il ghiaccio nasce sotto la mano che striscia
			_sparks(Vector3(spot.x, global_position.y + 0.1, spot.z), 7, 2.2)
			Flurry.puff(Vector3(spot.x, global_position.y + 0.1, spot.z), 4, {color = BREATH[soul], speed = 0.7, lift = 0.4, size = 0.22, life = 0.8, fall = 0.6, spread = 0.2, bits = 0.4})
		&"pull":                           # tira su le punte
			shake(0.1)
			Burst.spawn(get_parent(), spot, {count = 10, color = Color(GLOW[soul], 0.9), size = 0.06, speed = 3.6, seconds = 0.6, fall = -4.0, radius = 0.12, spread = 26.0, way = Vector3.UP, glow = true})
		&"rise":
			_sparks(global_position + Vector3.UP * 0.2, 6, 1.4)
		&"wake":
			sound(BarrowKit.WAKE, self, 0.85, -2.0)
		&"roar":
			_breathe(at)


## Il fiato, dalla parte in cui guarda la testa: faville e fumo per il Fabbro.
func _breathe(head: Transform3D) -> void:
	var way := head.basis.z.normalized()
	var mouth := head.origin + way * 0.3
	if soul == Soul.EMBERS:
		Burst.spawn(get_parent(), mouth, {count = 18, color = GLOW[soul], end = Color(0.7, 0.06, 0.0, 0.0), size = 0.045, speed = 9.0, seconds = 0.45, fall = 0.6,
				radius = 0.1, spread = 13.0, drag = 1.0, way = way, glow = true})
	Flurry.puff(mouth, 6, {color = BREATH[soul], ahead = way * 3.0, speed = 0.8, lift = 0.1, size = 0.22, life = 1.0, fall = -0.1, spread = 0.1, drag = 1.6, bits = 0.0})


func _burst_out() -> void:
	_voice.cry(EnemyVoice.ROAR, data.phase_sound)
	if soul != Soul.WIND:
		sound(FIRE if soul == Soul.EMBERS else ICE, self, 0.8)
	SweepRing.spawn(self, 5.0, Color(GLOW[soul], 0.7), GLOW[soul].lerp(Color.WHITE, 0.5), 0.5)
	pound(global_position, 2.6)
	shake(0.7)
	Burst.spawn(get_parent(), global_position + Vector3.UP * 1.4, {count = 30, color = Color(GLOW[soul], 0.95), size = 0.075, speed = 4.2, seconds = 1.1, fall = -1.0, radius = 0.4, lift = 0.5, drag = 1.6, glow = true})
	var eyes := create_tween()
	eyes.tween_method(_shine, DIM, FLARE, 0.1)
	eyes.tween_method(_shine, FLARE, FURIOUS, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Nella sua sala qualcosa cade anche dal soffitto; se è uno che carica, i pilastri lì vicino ballano.
func pound(at: Vector3, reach: float) -> void:
	super(at, reach)
	BarrowKit.rattle(self, at, 0.0, 3)
	if dashes.is_empty():
		return
	for pillar: BarrowPillar in get_tree().get_nodes_in_group(BarrowPillar.GROUP):
		if pillar.global_position.distance_to(at) < reach + SHAKES:
			pillar.tremble(0.7)


func _sparks(at: Vector3, many: int, at_speed: float) -> void:
	Burst.spawn(get_parent(), at, SPARKS[soul].merged({count = many, color = Color(GLOW[soul], 0.95), speed = at_speed, radius = 0.12, lift = 0.7, spread = 80.0, glow = true}))


## Un passo suo: polvere sotto il piede, e quello che si porta dentro.
func _leave_prints() -> void:
	super()
	var left := bone_at(&"LeftToes").origin
	var right := bone_at(&"RightToes").origin
	var foot := left if left.y < right.y else right
	Passing.stir(self, foot, 4, Vector3.ZERO, 0.12)
	if soul == Soul.EMBERS:
		_sparks(foot, 3, 1.2)
