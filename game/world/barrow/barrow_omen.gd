class_name BarrowOmen
extends Node3D
## Il re si fa sentire prima di farsi vedere (docs/dungeon.md → «Il re che si avvicina»). Quando attorno al PG non si muove più niente
## arriva un suo segno: il suono parte da dove sta lui, oltre le stanze che mancano, e i fuochi rispondono. Di stanza in stanza è più
## forte. L'ultimo, il più forte, è davanti alla sua porta: poi tace tutto, finché non si alza. Sta dentro `Barrow`; nelle cripte, senza
## re, dorme.

const PAUSE := Vector2(24.0, 36.0)     ## secondi fra un segno e l'altro…
const REST := 12.0                     ## …e mai più vicini di così
const ON_START := 6.0
const ON_ENTER := 3.5                  ## entrati in una stanza nuova
const ON_CLEAR := 2.0                  ## caduto l'ultimo
const AT_DOOR := 1.2                   ## entrati dove c'è la sua porta: l'ultimo segno, il più forte…
const LAST_WORD := 3.0                 ## …e dopo tanti secondi il silenzio
const DOOR := 7.0                      ## metri dalla sua porta
const OWN_FIRE := "Ov"                 ## stanze coi fuochi che dicono già qualcosa: la fonderia, e le vampate (più basse sembrerebbero innocue)
const CARRY := 40.0                    ## metri a cui un suo suono è pieno: più in là cala (10 dB in meno dall'ingresso), e la pietra gli toglie le punte
const CALM := Vector2(1.0, 0.0)        ## i fuochi di sempre (BarrowLight.stir)
const BEAT := 0.62                     ## fra un colpo di maglio e l'altro, come nella fonderia
const HOWL := preload("res://game/world/barrow/sounds/omen_howl.tres")
const HORN := preload("res://game/world/barrow/sounds/omen_horn.tres")
const GUST := preload("res://game/world/barrow/sounds/omen_gust.tres")
const ICE := preload("res://game/world/barrow/sounds/omen_ice.tres")
const STEP := preload("res://game/world/barrow/sounds/omen_step.tres")

var told := 0                          ## segni dati in questa discesa (prove)
var near := 0.0                        ## quanto era vicino all'ultimo: 0 appena scesi, 1 davanti alla sua porta
var hushed := false                    ## silenzio: si è alla sua porta, o già dentro e lui dorme ancora

var _barrow: Barrow
var _light: BarrowLight
var _wait := ON_START
var _since := REST                     ## secondi dall'ultimo segno
var _still := 0.0                      ## secondi da cui il PG è fermo
var _far := 0                          ## la stanza più avanti in cui si è entrati
var _risen := false
var _run: Tween                        ## quello che succede in fila
var _sway: Tween                       ## i fuochi


func setup(barrow: Barrow, light: BarrowLight) -> void:
	_barrow = barrow
	_light = light
	name = "Omen"
	GameEvents.boss_started.connect(_on_boss_started)


## Comincia una discesa, o un altro piano del tumulo senza fondo.
func begin() -> void:
	set_process(BarrowKit.look.tale != &"")
	for tween: Tween in [_run, _sway]:
		if tween:
			tween.kill()
	_light.stir(CALM)
	_hush(false)
	_risen = false
	_far = 0
	_wait = ON_START
	for room in _barrow.rooms:
		room.cleared.connect(_soon.bind(ON_CLEAR))


func _process(delta: float) -> void:
	var player := _barrow.visitor() as CharacterBody3D
	if not is_instance_valid(player) or not player.can_process():
		return
	_since += delta
	_still = _still + delta if player.velocity.length_squared() < 0.05 else 0.0
	if _barrow.here > _far:
		_far = _barrow.here
		_soon(AT_DOOR if _barrow.rooms[_far].ring_door else ON_ENTER)
	_hush(_at_his_door(player))
	_wait -= delta
	if _wait <= 0.0 and _alone(player):
		_wait = randf_range(PAUSE.x, PAUSE.y)
		give(player)


## Il prossimo segno fra tanti secondi, se non ce n'è appena stato uno.
func _soon(seconds: float) -> void:
	_wait = minf(_wait, maxf(seconds, REST - _since))


## Nessuno si è accorto del PG, il re dorme ancora, e i fuochi della stanza sono solo luce. Il Senza Nome aspetta che ci si fermi.
func _alone(player: CharacterBody3D) -> bool:
	var room := _barrow.rooms[_barrow.here]
	return player.health.is_alive() and not hushed and room != _barrow.hall and _king_waits() \
			and not (room.spots.has(OWN_FIRE[0]) or room.spots.has(OWN_FIRE[1])) \
			and (BarrowKit.look.tale != &"nameless" or _still > 0.6) \
			and not _barrow.rooms.any(func(one: BarrowRoom) -> bool: return one.visible and one.roused())


func _king_waits() -> bool:
	var hall := _barrow.hall
	return hall == null or not _risen and is_instance_valid(hall.king) and Health.of(hall.king).is_alive()


func _on_boss_started(enemy: Node3D) -> void:
	_risen = _risen or _barrow.hall != null and enemy == _barrow.hall.king


## Dove sta: nella sua bara, o molto più giù se per arrivarci c'è ancora da scendere.
func _his_place() -> Vector3:
	if _barrow.hall:
		return _barrow.hall.to_global(BarrowHall.COFFIN + Vector3.UP)
	var last := _barrow.rooms[-1]
	return last.to_global(last.at(last.exit_cell)) + Vector3(0.0, -4.0, -20.0)


# --- i segni -----------------------------------------------------------------------------------------------------------------------------

func give(player: CharacterBody3D) -> void:
	told += 1
	_since = 0.0
	near = _barrow.rooms[_barrow.here].deep
	if _run:
		_run.kill()
	_run = create_tween()
	match BarrowKit.look.tale:
		&"smith":
			_hammer(player)
		&"hunter":
			_hunt(player)
		&"frost":
			_freeze(player)
		&"nameless":
			_follow(player)


## Il maglio sull'incudine: a ogni colpo i fuochi e le crepe si alzano, e dal soffitto scende polvere.
func _hammer(player: Node3D) -> void:
	for i in 1 + roundi(near * 2.0):
		_run.tween_callback(func() -> void:
			_call_out(BarrowKit.HAMMER, -2.5 * near)          # da vicino le code di tre colpi si sommano
			BarrowKit.rattle(self, player.global_position, 0.1 + 0.4 * near, 1 + roundi(4.0 * near))
			_stir(Vector2(1.2 + 0.4 * near, 0.0), 0.04, 0.0, 0.5)).set_delay(BEAT if i else 0.0)


## La caccia: i lupi, e da metà strada il corno. Poi arriva la folata, che piega i fuochi e porta via la polvere.
func _hunt(player: Node3D) -> void:
	_call_out(HORN if near > 0.5 and told % 2 == 0 else HOWL)
	var way := 1.0 if randf() < 0.5 else -1.0
	_run.tween_callback(func() -> void:
		var at := player.global_position
		BarrowKit.sound(self, GUST, at + Vector3(-3.0 * way, 1.5, -2.0), lerpf(-8.0, 1.0, near))
		_stir(Vector2(0.8 - 0.35 * near, (0.15 + 0.25 * near) * way), 0.8, 0.7, 1.8)
		for i in 3 + roundi(3.0 * near):
			Flurry.puff(at + Vector3(randf_range(-6.0, 6.0), 0.15, randf_range(-5.0, 3.0)), 8, {color = BarrowKit.DUST, ahead = Vector3(2.4 * way, 0.1, 0.6),
					spread = Vector3(0.8, 0.1, 0.8), speed = 0.3, lift = 0.15, size = 0.26, life = 1.2, fall = 0.2, drag = 0.8, bits = 0.5})).set_delay(2.2)


## Il ghiaccio che si spacca e geme: passa il freddo, i fuochi si fanno piccoli e dal soffitto scende brina.
func _freeze(player: Node3D) -> void:
	for i in 1 + roundi(near * 2.0):
		_run.tween_callback(func() -> void:
			_call_out(ICE, -3.0 * i)
			BarrowKit.rattle(self, player.global_position, 0.06 + 0.24 * near, 1 + roundi(3.0 * near), Flurry.SNOW)).set_delay(1.1 if i else 0.0)
	_stir(Vector2(0.75 - 0.35 * near, 0.0), 0.7, 1.4, 2.2)


## Passi come quelli del PG, quando si ferma: vengono dalla parte del re e si avvicinano; all'ultimo i fuochi calano. Se si muove, smettono.
func _follow(player: Node3D) -> void:
	var many := 3 + roundi(near * 2.0)
	var way := _his_place() - player.global_position
	way = Vector3(way.x, 0.0, way.z).normalized()
	for i in many:
		_run.tween_callback(func() -> void:
			if _still == 0.0:
				_run.kill()
				return
			var close := float(i) / (many - 1)
			BarrowKit.sound(self, STEP, player.global_position + way * lerpf(14.0, lerpf(8.0, 3.0, near), close), lerpf(-8.0, lerpf(-2.0, 4.0, near), close))
			if i == many - 1:
				_stir(Vector2(0.6 - 0.35 * near, 0.0), 0.1, 0.3, 1.0)).set_delay(0.52 if i else 0.0)


## Una voce da dove sta il re: più è lontano, più la pietra la ovatta (il filtro cresce con la distanza).
func _call_out(stream: AudioStream, louder := 0.0) -> void:
	var voice := BarrowKit.sound(self, stream, _his_place(), louder)
	voice.unit_size = CARRY
	voice.attenuation_filter_cutoff_hz = 1400.0      # più in basso, dall'altoparlante di un telefono non resterebbe niente
	voice.attenuation_filter_db = -18.0


func _stir(to: Vector2, down: float, hold: float, back: float) -> void:
	if _sway:
		_sway.kill()
	_sway = create_tween().set_trans(Tween.TRANS_SINE)
	_sway.tween_method(_light.stir, _light.stirred, to, down)
	_sway.tween_method(_light.stir, to, CALM, back).set_delay(hold)


# --- il silenzio -------------------------------------------------------------------------------------------------------------------------

func _at_his_door(player: Node3D) -> bool:
	if not _king_waits():
		return false
	var room := _barrow.rooms[_barrow.here]
	if room == _barrow.hall:
		return true
	return room.ring_door and near == room.deep and _since > LAST_WORD and not room.roused() \
			and BarrowTrap.flat(_barrow.ring_door.global_position, player.global_position) < (DOOR + 3.0 if hushed else DOOR)


func _hush(on: bool) -> void:
	if on == hushed:
		return
	hushed = on
	_barrow.get_node(^"Music").set_silenced(on, 2.5, &"door")
	_barrow.get_node(^"AmbientSound").set_silenced(on, 2.5)
