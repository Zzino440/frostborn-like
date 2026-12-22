class_name EventSounds
extends Node
## Suoni di quello che succede al giocatore e alla partita: ascolta la vita del PG, Progress e Saga, e suona senza che loro
## lo sappiano (come GameEvents: chi vuole saperlo ascolta). Sta una volta sola in main.tscn, dopo il Player.
## Chi ha già un suono suo (runa incisa, focolare che sale, canto imparato) non passa di qui.
## Le feste stanno in una fila sola: mai due insieme, e nessuna ne taglia un'altra. Passa prima la più grande (`Fanfare`), con
## un respiro in mezzo; due uguali fanno una, e obiettivi e rune che hanno aspettato troppo tacciono.

const LOW := 0.25                      ## vita sotto cui batte il cuore: la stessa del bordo rosso sullo schermo
const HURT_PAUSE := 400                ## millisecondi fra un lamento e l'altro: nel fuoco non grida a ogni scottata
const KING_WAIT := 1.4                 ## secondi fra il colpo di grazia e il corno: prima si sente cadere il re

## Le feste, dalla più grande: chi viene prima qui suona prima.
enum Fanfare { KING, LEVEL, SEAL, FIND, RUNE, GOAL }
const GAP := 0.25                      ## respiro fra una festa e la dopo (s)
const MOST := 3                        ## in attesa al massimo: oltre, cade la più piccola
const STALE := 6000                    ## obiettivo e runa: dopo tanti millisecondi non c'entrano più con quello che si vede
const VOLUME := { Fanfare.KING: -9.0, Fanfare.LEVEL: -11.0, Fanfare.SEAL: -12.0, Fanfare.FIND: -12.0, Fanfare.RUNE: -11.0, Fanfare.GOAL: -13.0 }
const GOAL_PITCH := 0.04               ## gli obiettivi tornano spesso: mai due volte identici

@export var hurt: AudioStream
@export var death: AudioStream
@export var heartbeat: AudioStream     ## gira in cerchio finché la vita è bassa
@export var goal_done: AudioStream     ## obiettivo della saga raggiunto, gradino di un'impresa
@export var rune_ready: AudioStream    ## il livello ha portato una runa da incidere
@export var seal_get: AudioStream
@export var king_fallen: AudioStream
@export var level_up: AudioStream
@export var find_rare: AudioStream     ## pezzo raro trovato o creato (ItemData.is_treasure)
@export var find_epic: AudioStream
@export var fame_bar: Node             ## dice quando la luce del livello nuovo si accende davvero (`celebrated`)

const Keeper := preload("res://game/systems/audio/sound_keeper.gd")
var _voice := AudioStreamPlayer.new()  ## il PG
var _fanfare := AudioStreamPlayer.new()
var _heart: AudioStreamPlayer          ## sta sotto la vita del PG: si ferma con lui (mappa del mondo)
var _heart_fade: Tween
var _hurt_at := -HURT_PAUSE
var _seals := 0
var _runes := 0                        ## rune guadagnate finora, incise o no
var _rune_due := false                 ## il livello ha portato una runa: suona dopo la sua festa
var _found := ItemData.Rarity.COMMON   ## il pezzo più raro di questa azione (un «Prendi tutto» è un'azione sola)
var _waiting: Array[Dictionary] = []   ## feste in fila: kind, stream, at (ms), ready (falso = il re sta ancora cadendo)
var _resting := false                  ## respiro dopo una festa


func _ready() -> void:
	for player: AudioStreamPlayer in [_voice, _fanfare]:
		player.bus = &"SFX"
		add_child(player)
	_fanfare.finished.connect(_on_fanfare_over)
	var progress := get_node(^"/root/Progress")   # per percorso: le prove si compilano prima degli autoload
	_seals = _count(progress)
	_runes = progress.runes_earned()
	progress.changed.connect(func() -> void: _runes = progress.runes_earned())   # salvataggio riletto, re caduto
	progress.level_up.connect(func(_level: int) -> void:
		_rune_due = _rune_due or progress.runes_earned() > _runes
		_runes = progress.runes_earned())
	if fame_bar:
		fame_bar.connect(&"celebrated", _on_celebrated)
	progress.seals_changed.connect(func() -> void:
		var now := _count(progress)
		if now > _seals:               # spenderli per una porta non è una festa
			_celebrate(Fanfare.SEAL, seal_get)
		_seals = now)
	progress.king_beaten.connect(func(_king: StringName) -> void: _celebrate(Fanfare.KING, king_fallen, KING_WAIT))
	get_node(^"/root/Saga").completed.connect(func(_objective: Resource) -> void: _celebrate(Fanfare.GOAL, goal_done))
	get_node(^"/root/Saga").feats.step_reached.connect(func(_feat: Resource, _step: int) -> void: _celebrate(Fanfare.GOAL, goal_done))
	for fact: Signal in [GameEvents.looted, GameEvents.crafted, GameEvents.produced]:
		fact.connect(_on_found)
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
		_heart_fade.tween_method(Keeper.slide.bind(_heart, -4.0), _heart.volume_db, -4.0, 0.6)
	else:
		_heart_fade.tween_method(Keeper.slide.bind(_heart, -50.0), _heart.volume_db, -50.0, 0.8)
		_heart_fade.tween_callback(_heart.stop)
	_heart_fade.tween_callback(func() -> void: _heart_fade = null)


# --- feste ----------------------------------------------------------------

## Una festa in fila. `wait` = secondi prima che possa suonare: intanto le altre aspettano lei, se è più grande.
func _celebrate(kind: Fanfare, stream: AudioStream, wait := 0.0) -> void:
	if not stream:
		return
	for other in _waiting:
		if other.kind == kind:                 # due uguali = una: dei pezzi trovati resta il suono più grande
			other.stream = find_epic if find_epic in [other.stream, stream] else stream
			return
	var entry := {kind = kind, stream = stream, at = Time.get_ticks_msec(), ready = wait <= 0.0}
	_waiting.append(entry)
	_waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.kind < b.kind)
	if _waiting.size() > MOST:
		_waiting.pop_back()
	if wait > 0.0:
		get_tree().create_timer(wait, false).timeout.connect(func() -> void:
			entry.ready = true
			_next())
	_next.call_deferred()                      # quelle dello stesso momento arrivano tutte, poi parte la più grande


func _next() -> void:
	if _fanfare.playing or _resting:
		return
	var now := Time.get_ticks_msec()
	_waiting = _waiting.filter(func(entry: Dictionary) -> bool: return entry.kind < Fanfare.RUNE or now - entry.at < STALE)
	if _waiting.is_empty() or not _waiting[0].ready:
		return
	var entry: Dictionary = _waiting.pop_front()
	_fanfare.pitch_scale = randf_range(1.0 - GOAL_PITCH, 1.0 + GOAL_PITCH) if entry.kind == Fanfare.GOAL else 1.0
	_play(_fanfare, entry.stream, VOLUME[entry.kind])


func _on_fanfare_over() -> void:
	_resting = true
	await get_tree().create_timer(GAP, false).timeout
	_resting = false
	_next()


## La luce del livello nuovo è accesa adesso: il suo suono, e la runa se ne ha portata una.
func _on_celebrated() -> void:
	_celebrate(Fanfare.LEVEL, level_up)
	if _rune_due and get_node(^"/root/Progress").rune_points() > 0:
		_celebrate(Fanfare.RUNE, rune_ready)
	_rune_due = false


## Bottino, creazione, prodotto di una stazione: suona solo il pezzo più raro, se è roba da portare addosso o da appendere.
func _on_found(item: ItemData, _quantity: int) -> void:
	if not item.is_treasure():
		return
	if _found == ItemData.Rarity.COMMON:
		_tell_found.call_deferred()
	_found = maxi(_found, item.rarity) as ItemData.Rarity


func _tell_found() -> void:
	_celebrate(Fanfare.FIND, find_epic if _found == ItemData.Rarity.EPIC else find_rare)
	_found = ItemData.Rarity.COMMON
	Haptics.buzz(40)


func _play(player: AudioStreamPlayer, stream: AudioStream, volume_db: float) -> void:
	player.stream = stream
	player.volume_db = volume_db
	player.play()


## Sigilli di tutti gli anelli.
func _count(progress: Node) -> int:
	return progress.seals.values().reduce(func(sum: int, n: Variant) -> int: return sum + int(n), 0)
