class_name Hunt
extends Node3D
## La caccia del branco (docs/gameplay.md → «La caccia del branco»): in una terra non si resta quanto si vuole. Dopo qualche
## minuto il branco fiuta il PG: un ululato lontano, gli uccelli tacciono, scende la sera. Poi fa buio e dalla nebbia arrivano
## i lupi di quella terra, a ondate, finché non si esce. Non lasciano niente e non contano per Fama e imprese: conviene andare.
## Sta nella mappa: sul plastico e sotto terra la mappa si ferma, e il suo tempo con lei. L'HUD legge e basta (HuntClock).

enum Phase { QUIET, SCENT, HERE }      ## pace; l'hanno fiutato; sono qui

const GROUP := &"hunt"
const ICON := preload("res://assets/third_party/game_icons/wolf_howl.svg")
const HOWL := preload("res://game/world/enemies/sounds/wolf_howl.tres")
const DRUMS := preload("res://game/systems/audio/king_music.tscn")
const EYE := preload("res://game/systems/hunt/hunter_eye.tres")
const EYES: Array[Vector3] = [Vector3(-0.04, 0.061, 0.158), Vector3(0.06, 0.061, 0.158)]   ## rispetto all'osso della testa
## Per PlaceData.Difficulty: secondi dall'ingresso all'arrivo, e chi arriva.
const ARRIVES: Array[float] = [0.0, 360.0, 330.0, 300.0]
const WOLVES: Array[String] = ["", "wolf", "wolf_black", "wolf_frost"]
const SCENT_TIME := 90.0               ## quanto prima lo fiutano: da ogni punto l'uscita è a dieci secondi di corsa
const NEARER := 35.0                   ## a tanti secondi dall'arrivo si risentono, più vicini
const EVERY := 60.0                    ## da un'ondata all'altra
const PACK: Array[int] = [2, 2, 3]     ## quanti per ondata; poi sempre come l'ultima
const MOST := 4                        ## vivi insieme
const TOUGHER := 0.1                   ## vita e danni in più a ogni ondata, dalla terza
const CLEAR := 20.0                    ## metri dal PG a cui sbucano: fuori dallo schermo
const STEP := 0.45                     ## uno dietro l'altro (s)
const APART := 2.2                     ## metri tra loro, lungo il bordo
## Il cielo di dopo (nomi in data/world/light/): di giorno la sera e poi la notte, con la neve la bufera, con la pioggia il
## temporale. Gli altri restano.
const DARKER: Dictionary[String, String] = {"overcast": "sunset", "sunset": "night", "snowfall": "blizzard", "rain": "storm"}

var phase := Phase.QUIET
var wave := 0

var _map: GameMap
var _place: PlaceData
var _player: CharacterBody3D
var _arrives := 0.0                    ## secondi dall'ingresso all'arrivo, qui e oggi
var _left := 0.0                       ## secondi alla fase (o all'ondata) dopo
var _again := false                    ## si sono già risentiti, più vicini
var _sky: AtmosphereData               ## il cielo messo da qui (null = ancora quello della giornata)
var _wolf: PackedScene
var _data: EnemyData                   ## come i lupi della terra, ma senza Fama e con un altro nome per le imprese
var _pack: Array[Enemy] = []
var _to_come := 0
var _send_in := 0.0
var _gate := Vector3.ZERO              ## da dove entra questa ondata…
var _along := Vector3.ZERO             ## …e come si allargano
var _drums: KingMusic


## La mette `main` caricando una terra. Niente caccia nella base, al chiuso, la prima volta in una terra, quando s'impara (le
## prime due nelle terre verdi, finché nessun re è caduto), e quando il gelo tiene in tana anche i lupi (OmenData): a meno di averlo
## giurato al fuoco.
static func begin(map: GameMap, where: PlaceData) -> void:
	if map.persistent or not map.terrain or where.difficulty == PlaceData.Difficulty.NONE:
		return
	var learning := Seasons.PACKS_FROM if Progress.kings.is_empty() and Seasons.FIRST_VISITS.has(where.id) else 1
	if (Saga.tally(&"place", where.id) >= learning and Seasons.omens.factor(where, &"hunt_time") > 0.0) or Hearth.oaths.factor(where, &"hunt_time") < 1.0:
		map.add_child(Hunt.new(map, where))


func _init(map: GameMap = null, where: PlaceData = null) -> void:
	name = "Hunt"
	_map = map
	_place = where


func _ready() -> void:
	add_to_group(GROUP)
	var omen: float = Seasons.omens.factor(_place, &"hunt_time")
	_arrives = (ARRIVES[_place.difficulty] + Saga.notches.quiet(_place)) * Hearth.oaths.factor(_place, &"hunt_time") * (omen if omen > 0.0 else 1.0)
	_left = _arrives - SCENT_TIME
	_wolf = load("res://game/world/enemies/%s.tscn" % WOLVES[_place.difficulty])   # adesso, sotto la schermata di caricamento
	var one := _wolf.instantiate() as Enemy
	_data = one.data.duplicate()
	_data.id = &"hunter"
	_data.fame = 0
	one.free()
	_drums = DRUMS.instantiate()
	_drums.level_db = 0.0
	_drums.leave_time = 2.0
	_drums.process_mode = Node.PROCESS_MODE_ALWAYS   # sfumano anche quando la mappa si ferma
	add_child(_drums)
	_player = get_tree().get_first_node_in_group(&"player")
	if _player:
		_player.health.died.connect(_stop)


func _notification(what: int) -> void:
	if phase == Phase.QUIET or not is_node_ready():
		return
	if what == NOTIFICATION_DISABLED:
		_drums.finish()
	elif what == NOTIFICATION_ENABLED and is_processing():   # «Torna»: la giornata intanto può essere passata, e il cielo con lei
		_look_up(0.0)
		if phase == Phase.HERE:
			_drums.begin()


func _process(delta: float) -> void:
	_left -= delta
	for wolf in _pack:
		wolf.home = wolf.global_position   # niente territorio: dovunque vada il PG gli stanno dietro
		if not wolf.is_fighting():
			wolf.hunt()
	if _to_come > 0:
		_send_in -= delta
		if _send_in <= 0.0:
			_send()
	if phase == Phase.SCENT and not _again and _left < NEARER:
		_again = true
		_howl(_far_point(24.0), 1.04)
	if _left > 0.0:
		return
	if phase == Phase.QUIET:
		_smell()
	else:
		_arrive()


## Secondi a quando arrivano (o, se sono già qui, all'ondata dopo).
func seconds() -> float:
	return maxf(_left, 0.0) + (SCENT_TIME if phase == Phase.QUIET else 0.0)


## Lo stesso, da 1 (appena entrati, o appena arrivata un'ondata) a 0.
func share() -> float:
	return clampf(seconds() / (EVERY if phase == Phase.HERE else _arrives), 0.0, 1.0)


## Un fuoco acceso li tiene lontani: il prossimo arrivo è `time` secondi più in là.
func hold_off(time: float) -> void:
	_left += time


## Debug (menu cheat): l'hanno fiutato, e arrivano fra `time` secondi.
func hurry(time: float) -> void:
	if phase == Phase.QUIET:
		_smell()
	_left = time


func _smell() -> void:
	phase = Phase.SCENT
	_left += SCENT_TIME
	_darken(25.0)
	for sounds: AmbiencePlayer in get_tree().get_nodes_in_group(AmbiencePlayer.GROUP):
		sounds.quiet_birds()
	_howl(_far_point(34.0), 0.94)
	GameEvents.notice.emit(ICON, "Un ululato lontano", "Il branco ti ha fiutato. Prendi quello che puoi e vai")


func _arrive() -> void:
	wave += 1
	_left += EVERY
	if phase != Phase.HERE:
		phase = Phase.HERE
		GameEvents.happened.emit(&"hunt", _place.id)
		_darken(8.0)
		_drums.begin()
		GameEvents.announced.emit("Il branco è qui", "Esci dalla nebbia, o tieni pronta l'arma")
	_choose_gate()
	_howl(_gate, 1.0)
	_to_come = mini(PACK[mini(wave, PACK.size()) - 1], MOST - _pack.size())
	_send_in = 0.0


func _send() -> void:
	_to_come -= 1
	_send_in = STEP
	var wolf := _wolf.instantiate() as Enemy
	wolf.data = _data
	wolf.spoils = false
	wolf.might = _map.get_node(^"Props").enemy_might * (1.0 + TOUGHER * maxi(wave - 2, 0))
	var at := _gate + _along * APART * (_to_come - 1)
	wolf.position = Vector3(at.x, Ground.height(_map.terrain.data, at), at.z)
	add_child(wolf)
	wolf.health.display_name = "Lupo in caccia"
	wolf.health.died.connect(_pack.erase.bind(wolf))
	_light_eyes(wolf)
	_pack.append(wolf)
	wolf.wake(true)


## Gli occhi brillano: al buio si vedono prima di loro. Morto il lupo si spengono.
func _light_eyes(wolf: Enemy) -> void:
	var head := BoneAttachment3D.new()
	head.bone_name = "head"
	wolf.find_children("*", "Skeleton3D", true, false)[0].add_child(head)
	for at in EYES:
		var eye := MeshInstance3D.new()
		eye.mesh = EYE
		eye.position = at
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(eye)
	wolf.health.died.connect(head.hide)


## Un punto nella nebbia ai bordi: il più vicino al PG fra alcuni a caso, ma sempre fuori dallo schermo.
func _choose_gate() -> void:
	var edge: float = _map.get_node(^"MapEdge").exit_at
	var best := INF
	for i in 12:
		var out := edge if randf() < 0.5 else -edge
		var along := randf_range(-edge, edge) * 0.9
		var sideways := randf() < 0.5
		var at := Vector3(out, 0.0, along) if sideways else Vector3(along, 0.0, out)
		var far := Vector2(at.x - _player.global_position.x, at.z - _player.global_position.z).length()
		if far > CLEAR and far < best:
			best = far
			_gate = at
			_along = Vector3.BACK if sideways else Vector3.RIGHT


## Dove si sente un ululato senza vedere nessuno.
func _far_point(meters: float) -> Vector3:
	return _player.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * meters


func _howl(at: Vector3, pitch: float) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = HOWL
	voice.bus = &"SFX"
	voice.unit_size = 14.0
	voice.pitch_scale = pitch
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.global_position = at
	voice.play()


## Un cielo più in là: sera, poi notte (o bufera).
func _darken(time: float) -> void:
	var now := _sky if _sky else Seasons.atmosphere_at(_place)
	var next := now.resource_path.get_file().get_basename()
	_sky = load(Seasons.LIGHT % DARKER.get(next, next))
	_look_up(time)


func _look_up(time: float) -> void:
	_map.get_node(^"Ambience").set_atmosphere(_sky, time)


## Caduto il PG, basta: la mappa sta per andarsene con lui.
func _stop() -> void:
	set_process(false)
	_drums.finish()
