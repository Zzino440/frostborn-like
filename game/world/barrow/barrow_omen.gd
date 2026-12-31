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
const LOOK := 0.4                      ## passato il tempo, ogni quanto si guarda se è il momento
const AT_DOOR := 1.2                   ## tornati alla sua porta coi tre segni: l'ultimo richiamo, il più forte…
const LAST_WORD := 3.0                 ## …e dopo tanti secondi il silenzio
const DOOR := 7.0                      ## metri dalla sua porta
const OWN_FIRE := "Ov"                 ## stanze coi fuochi che dicono già qualcosa: la fonderia, e le vampate (più basse sembrerebbero innocue)
const CARRY := 40.0                    ## metri a cui un suo suono è pieno: più in là cala (10 dB in meno dall'ingresso), e la pietra gli toglie le punte
const CALM := Vector2(1.0, 0.0)        ## i fuochi di sempre (BarrowLight.stir)
const BEAT := 0.62                     ## fra un colpo di maglio e l'altro, come nella fonderia
const STRIDES := 6                     ## la corsa dietro ai muri: falcate dentro `omen_run`…
const STRIDE := 0.5                    ## …e secondi fra una e l'altra (tools/audio/build_omen_sounds.py)
const SNIFFS := 0.5                    ## da quanto vicino al re si ferma ad annusare
const RUN := preload("res://game/world/barrow/sounds/omen_run.tres")
const SNIFF := preload("res://game/world/barrow/sounds/omen_sniff.tres")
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
var _been: Dictionary[BarrowRoom, bool] = {}      ## stanze in cui si è già entrati
var _ready_to_go := false              ## tornati alla sua porta con tutti i segni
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
	_been = {_barrow.rooms[0]: true}
	_ready_to_go = false
	_wait = ON_START
	for room in _barrow.rooms:
		room.cleared.connect(_soon.bind(ON_CLEAR))


func _process(delta: float) -> void:
	var player := _barrow.visitor() as CharacterBody3D
	if not is_instance_valid(player) or not player.can_process():
		return
	_since += delta
	_still = _still + delta if player.velocity.length_squared() < 0.05 else 0.0
	var room := _barrow.rooms[_barrow.here]
	if not _been.has(room):
		_been[room] = true
		_soon(ON_ENTER)
	elif not _ready_to_go and room.ring_door and _barrow.closeness() == 1.0:
		_ready_to_go = true
		_soon(AT_DOOR)
	_hush(_at_his_door(player))
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK                       # c'è qualcuno sveglio, o non è il momento: si riguarda fra poco, non a ogni fotogramma
		if _alone(player):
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
	near = _barrow.closeness()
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


## La muta: qualcosa di grosso corre dietro al muro, da un fianco del PG fino alla porta che va dal re, e a ogni falcata dalla parete
## scende terra. Dalla metà strada in poi lì si ferma e annusa, e il filo di luce sotto la porta si spegne: c'è qualcuno davanti.
func _hunt(player: Node3D) -> void:
	var room := _barrow.rooms[_barrow.here]
	var here := player.global_position
	var leaves := _barrow.door_ahead()
	var door := leaves.global_position + Vector3(0.0, 1.0, -2.0) if leaves else _wall(room, here, here.direction_to(_his_place()) * Vector3(1.0, 0.0, 1.0)) + Vector3.UP
	var ahead := Vector3(door.x - here.x, 0.0, door.z - here.z - 0.01).normalized()
	var side := deg_to_rad(105.0) * (1.0 if randf() < 0.5 else -1.0)
	var trail: Array[Vector3] = []
	for i in STRIDES:
		trail.append(_wall(room, here, ahead.rotated(Vector3.UP, side * (1.0 - float(i) / (STRIDES - 1)))))
	var voice := BarrowKit.sound(self, RUN, trail[0], lerpf(-8.0, 2.0, near))
	var along := voice.create_tween()  # suo: finisce con lui, e le falcate restano a tempo
	for i in STRIDES:
		_run.tween_callback(_stride.bind(trail[i], player)).set_delay(STRIDE if i else 0.0)
		along.tween_property(voice, ^"global_position", trail[mini(i + 1, STRIDES - 1)], STRIDE)
	_stir(Vector2(0.9 - 0.25 * near, -0.06 * signf(side)), 0.4, 1.8, 0.9)
	if near < SNIFFS:
		return
	_run.tween_callback(func() -> void:
		BarrowKit.sound(self, SNIFF, door, lerpf(-5.0, 1.0, near))
		if is_instance_valid(leaves) and leaves is BarrowDoor:
			leaves.loom(2.0)).set_delay(STRIDE + 0.5)


## Una falcata: terra che cola dalla parete, e la polvere dove arriva.
func _stride(at: Vector3, player: Node3D) -> void:
	var inside := at.direction_to(player.global_position) * 0.5
	var foot := at + Vector3(inside.x, 0.0, inside.z)
	Flurry.puff(foot + Vector3.UP * 2.1, 9 + roundi(12.0 * near), {color = BarrowKit.DUST, spread = Vector3(0.5, 0.35, 0.5), speed = 0.15, lift = 0.0,
			size = 0.24, life = 1.0, fall = 3.4, drag = 0.3, bits = 0.8})
	Flurry.puff(foot + Vector3.UP * 0.3, 3 + roundi(4.0 * near), {color = BarrowKit.DUST, spread = Vector3(0.6, 0.1, 0.6), speed = 0.4, lift = 0.25,
			size = 0.3, life = 1.5, fall = 0.4, bits = 0.0})
	if near > 0.3:
		BarrowKit.shake(self, 0.12 * near)


## Dove finisce la stanza guardando da `from` verso `way`: ai piedi della parete.
func _wall(room: BarrowRoom, from: Vector3, way: Vector3) -> Vector3:
	var at := from
	for i in 40:
		if not room.holds(at + way * 0.35):
			break
		at += way * 0.35
	return at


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
	return room.ring_door and near == 1.0 and _since > LAST_WORD and not room.roused() \
			and BarrowTrap.flat(_barrow.ring_door.global_position, player.global_position) < (DOOR + 3.0 if hushed else DOOR)


func _hush(on: bool) -> void:
	if on == hushed:
		return
	hushed = on
	_barrow.get_node(^"Music").set_silenced(on, 2.5, &"door")
	_barrow.get_node(^"AmbientSound").set_silenced(on, 2.5)
