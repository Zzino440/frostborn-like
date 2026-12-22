class_name EventSounds
extends Node
## Suoni di quello che succede al giocatore e alla partita: ascolta la vita del PG, Progress e Saga, e suona senza che loro
## lo sappiano (come GameEvents: chi vuole saperlo ascolta). Sta una volta sola in main.tscn, dopo il Player.
## Chi ha già un suono suo (livello nuovo, runa incisa, focolare che sale, canto imparato) non passa di qui.

const LOW := 0.25                      ## vita sotto cui batte il cuore: la stessa del bordo rosso sullo schermo
const HURT_PAUSE := 400                ## millisecondi fra un lamento e l'altro: nel fuoco non grida a ogni scottata
const KING_WAIT := 1.4                 ## secondi fra il colpo di grazia e il corno: prima si sente cadere il re
const RUNE_WAIT := 2.4                 ## secondi fra il livello nuovo, che ha il suo suono, e la runa che aspetta

@export var hurt: AudioStream
@export var death: AudioStream
@export var heartbeat: AudioStream     ## gira in cerchio finché la vita è bassa
@export var goal_done: AudioStream     ## obiettivo della saga raggiunto, gradino di un'impresa
@export var rune_ready: AudioStream    ## il livello ha portato una runa da incidere
@export var seal_get: AudioStream
@export var king_fallen: AudioStream

var _voice := AudioStreamPlayer.new()  ## il PG
var _fanfare := AudioStreamPlayer.new()
var _heart: AudioStreamPlayer          ## sta sotto la vita del PG: si ferma con lui (mappa del mondo)
var _heart_fade: Tween
var _hurt_at := -HURT_PAUSE
var _seals := 0
var _runes := 0                        ## rune guadagnate finora, incise o no


func _ready() -> void:
	for player: AudioStreamPlayer in [_voice, _fanfare]:
		player.bus = &"SFX"
		add_child(player)
	_fanfare.max_polyphony = 2
	var progress := get_node(^"/root/Progress")   # per percorso: le prove si compilano prima degli autoload
	_seals = _count(progress)
	_runes = progress.runes_earned()
	progress.changed.connect(func() -> void: _runes = progress.runes_earned())   # salvataggio riletto, re caduto
	progress.level_up.connect(func(_level: int) -> void:
		if progress.runes_earned() > _runes:
			_runes = progress.runes_earned()
			await get_tree().create_timer(RUNE_WAIT, false).timeout
			_play(_fanfare, rune_ready, -11.0))
	progress.seals_changed.connect(func() -> void:
		var now := _count(progress)
		if now > _seals:               # spenderli per una porta non è una festa
			_play(_fanfare, seal_get, -12.0)
		_seals = now)
	progress.king_beaten.connect(func(_king: StringName) -> void:
		await get_tree().create_timer(KING_WAIT, false).timeout
		_play(_fanfare, king_fallen, -9.0))
	get_node(^"/root/Saga").completed.connect(func(_objective: Resource) -> void: _play(_fanfare, goal_done, -13.0))
	get_node(^"/root/Saga").feats.step_reached.connect(func(_feat: Resource, _step: int) -> void: _play(_fanfare, goal_done, -13.0))
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player:
		bind(player.get_node(^"Health"))


## La vita da ascoltare: quella del PG.
func bind(health: Health) -> void:
	_heart = AudioStreamPlayer.new()
	_heart.stream = heartbeat
	_heart.bus = &"SFX"
	health.add_child(_heart)
	health.damaged.connect(func(_amount: float, _from: Vector3) -> void:
		if health.is_alive() and Time.get_ticks_msec() - _hurt_at >= HURT_PAUSE:
			_hurt_at = Time.get_ticks_msec()
			_play(_voice, hurt, -6.0))
	health.died.connect(func() -> void: _play(_voice, death, -4.0))
	health.health_changed.connect(_on_health_changed)
	_on_health_changed(health.health, health.max_health)


func _on_health_changed(health: float, max_health: float) -> void:
	var low := health > 0.0 and health < max_health * LOW
	if low == _heart.playing and not _heart_fade:
		return
	if _heart_fade:
		_heart_fade.kill()
	_heart_fade = create_tween()
	if low:
		if not _heart.playing:
			_heart.volume_db = -30.0
			_heart.play()
		_heart_fade.tween_property(_heart, ^"volume_db", -4.0, 0.6)
	else:
		_heart_fade.tween_property(_heart, ^"volume_db", -50.0, 0.8)
		_heart_fade.tween_callback(_heart.stop)
	_heart_fade.tween_callback(func() -> void: _heart_fade = null)


func _play(player: AudioStreamPlayer, stream: AudioStream, volume_db: float) -> void:
	player.stream = stream
	player.volume_db = volume_db
	player.play()


## Sigilli di tutti gli anelli.
func _count(progress: Node) -> int:
	return progress.seals.values().reduce(func(sum: int, n: Variant) -> int: return sum + int(n), 0)
