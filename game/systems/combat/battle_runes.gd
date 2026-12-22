class_name BattleRunes
extends Node
## Le rune che si sentono nello scontro (docs/progression.md → «Rune»), tutte qui: il PG, la sua vita e i suoi colpi le chiamano
## nei pochi punti in cui possono cambiare qualcosa. Le altre rune sono statistiche o stanno dove si raccoglie e si costruisce.
## Figlio del Player. Quelle a tempo si vedono fra gli effetti (BuffStrip).

const STREAK := 3                      ## Tiwaz: ogni quanti colpi andati a segno
const STREAK_MEMORY := 3.0             ## secondi senza colpire e la serie riparte
const SPECIAL := 1.6                   ## Tiwaz e Laguz: +60%
const AFTER_DODGE := 3.0               ## Laguz: secondi per usare il colpo dopo la schivata
const SHELTER := 2.0                   ## Algiz: secondi di riparo dopo la schivata
const WEAK_LIFE := 0.35                ## Naudiz: sotto questa quota di vita
const HARDEN := 0.08                   ## Isa: riduzione a ogni colpo subito, fino a HARDEN_MAX
const HARDEN_MAX := 0.32
const HARDEN_TIME := 6.0
const CHILL := 0.5                     ## Hagalaz: chi colpisce va a metà velocità per CHILL_TIME secondi
const CHILL_TIME := 2.0
const KILL_LIFE := 6.0                 ## Sowilo
const RUNE_ICON := preload("res://assets/third_party/game_icons/rune_stone.svg")
const SNEAK_SOUND := preload("res://assets/third_party/freesound/fight/sneak_hit.ogg")
const DEATH_SOUND := preload("res://assets/third_party/freesound/galdr/song_stoneskin.ogg")

var strong := false                    ## l'ultimo colpo dato era speciale (suono, scossa): lo legge il Player

var _streak := 0
var _since_swing := INF
var _dodged := 0.0                     ## secondi rimasti per il colpo di Laguz
var _shelter := 0.0                    ## secondi rimasti del riparo di Algiz
var _stood := false                    ## Perthro già usata in questa uscita

@onready var _player: CharacterBody3D = get_parent()


func _ready() -> void:
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	GameEvents.place_entered.connect(func(_place: Resource) -> void: _stood = false)


func _process(delta: float) -> void:
	_since_swing += delta
	if _since_swing > STREAK_MEMORY:
		_streak = 0
	_dodged -= delta
	_shelter -= delta


# --- colpi dati -----------------------------------------------------------

## Quanto fa in più questo colpo contro `foe`, oltre al danno delle armi (Melee lo moltiplica). Chi non ti ha visto si riconosce
## adesso, prima che il colpo lo svegli.
func against(foe: Health) -> float:
	var out := 1.0
	if _streak == STREAK - 1 and Progress.has(&"rune_tiwaz"):
		out *= SPECIAL
	if _dodged > 0.0 and Progress.has(&"rune_laguz"):
		out *= SPECIAL
	var enemy := foe.get_parent()
	var data := enemy.get(&"data") as EnemyData
	if data and data.biped and Progress.has(&"rune_mannaz"):
		out *= 1.2
	if Progress.has(&"rune_dagaz") and enemy.has_method(&"unaware") and enemy.unaware():
		out *= 3.0
		_player.sound_at(SNEAK_SOUND, enemy.global_position, -2.0)
	strong = strong or out >= Melee.STRONG
	return out


## Danno delle armi: statistiche di vestiti, livello e doni, più Othala.
func weapon_factor() -> float:
	return _player.stats.factor(StatModifier.Stat.WEAPON_DAMAGE) + _extra(&"rune_othala", StatModifier.Stat.WEAPON_DAMAGE, 0.15)


## Dopo ogni colpo d'arma: `hits` = quanti ne ha presi. Un colpo a vuoto o una pausa lunga interrompono la serie.
func swung(hits: int) -> void:
	if hits == 0:
		_streak = 0
		return
	_streak = (_streak + 1) % STREAK
	_since_swing = 0.0
	_dodged = 0.0


# --- colpi subiti ---------------------------------------------------------

## Quanto del colpo passa dopo la protezione dei vestiti (Health.guard).
func guard(amount: float) -> float:
	if _player.stats.has_buff(&"galdr_stoneskin"):
		amount *= 1.0 - Progress.song(&"galdr_stoneskin").power
	if _shelter > 0.0 and Progress.has(&"rune_algiz"):
		amount *= 0.6
	if _player.health.health < _player.health.max_health * WEAK_LIFE and Progress.has(&"rune_naudiz"):
		amount *= 0.7
	return amount


## Perthro: una volta a uscita il colpo mortale lascia in piedi (Health.last_stand).
func last_stand() -> bool:
	if _stood or not Progress.has(&"rune_perthro"):
		return false
	_stood = true
	_player.shield(1.2)
	Burst.spawn(_player.get_parent(), _player.global_position + Vector3.UP, {count = 30, color = Color(0.56, 0.84, 0.95, 0.9),
			size = 0.28, speed = 4.5, seconds = 0.8, fall = 0.6, glow = true})
	_player.sound_at(DEATH_SOUND, _player.global_position, -4.0)
	Melee.hitstop(get_tree(), 0.35, 0.25)
	GameEvents.notice.emit(_glyph(&"rune_perthro"), "Perthro", "La sorte ti ha lasciato in piedi")
	return true


## Dopo un colpo subito: chi l'ha dato rallenta (Hagalaz), la pelle si indurisce (Isa).
func hurt(from: Vector3) -> void:
	if Progress.has(&"rune_hagalaz"):
		var foe := _striker(from)
		if foe:
			foe.slow(CHILL, CHILL_TIME)
			Burst.spawn(foe.get_parent(), foe.global_position + Vector3.UP * 0.7, {count = 12, color = Color(0.7, 0.9, 1.0, 0.9),
					size = 0.16, speed = 1.4, seconds = 0.7, fall = -2.5})
	if Progress.has(&"rune_isa"):
		var hard := minf(HARDEN + _hardened(), HARDEN_MAX)
		_player.stats.add_buff(&"rune_isa", "Isa", _glyph(&"rune_isa"),
				[StatModifier.make(StatModifier.Stat.DAMAGE_REDUCTION, hard)] as Array[StatModifier], HARDEN_TIME)


func _hardened() -> float:
	for buff in _player.stats.buffs():
		if buff.id == &"rune_isa":
			return buff.modifiers[0].value
	return 0.0


## Chi ha dato l'ultimo colpo; se chi colpisce non lo dice, il nemico più vicino al punto da cui è arrivato.
func _striker(from: Vector3) -> Node3D:
	if is_instance_valid(_player.health.attacker) and _player.health.attacker.has_method(&"slow"):
		return _player.health.attacker
	var best: Node3D
	var best_distance := 2.0
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		var distance := enemy.global_position.distance_to(from)
		if distance < best_distance and enemy.has_method(&"slow"):
			best = enemy
			best_distance = distance
	return best


# --- schivata, cure, canti ------------------------------------------------

func dodged() -> void:
	_dodged = AFTER_DODGE
	if Progress.has(&"rune_algiz"):
		_shelter = SHELTER
		_player.stats.add_buff(&"rune_algiz", "Algiz", _glyph(&"rune_algiz"), [] as Array[StatModifier], SHELTER)


## Ehwaz: la schivata torna in due terzi del tempo.
func dodge_wait(seconds: float) -> float:
	return seconds * (2.0 / 3.0 if Progress.has(&"rune_ehwaz") else 1.0)


## Berkano: le cure rendono il 35% in più.
func healing(amount: float) -> float:
	return amount * (1.35 if Progress.has(&"rune_berkano") else 1.0)


## Ingwaz (e la statistica GALDR_HASTE): i galdr tornano prima.
func recharge(seconds: float) -> float:
	var haste: float = _player.stats.value(StatModifier.Stat.GALDR_HASTE) + _extra(&"rune_ingwaz", StatModifier.Stat.GALDR_HASTE, 0.25)
	return seconds * maxf(1.0 - haste, 0.4)


## Sowilo (e la statistica KILL_HEAL): ogni nemico abbattuto ridà vita.
func _on_enemy_killed(_data: Resource, _enemy: Node3D) -> void:
	var life: float = _player.stats.value(StatModifier.Stat.KILL_HEAL) + _extra(&"rune_sowilo", StatModifier.Stat.KILL_HEAL, KILL_LIFE)
	if life > 0.0 and not _player.dead:
		_player.cure(life)


## Quello che la runa dà e che i suoi dati (`RuneData.modifiers`, già dentro le statistiche) non danno ancora: mai due volte.
func _extra(id: StringName, stat: StatModifier.Stat, amount: float) -> float:
	if not Progress.has(id):
		return 0.0
	var data := _rune(id)
	return 0.0 if data and data.modifiers.any(func(m: StatModifier) -> bool: return m.stat == stat) else amount


func _rune(id: StringName) -> RuneData:
	for rune in Progress.runes():
		if rune.id == id:
			return rune
	return null


func _glyph(id: StringName) -> Texture2D:
	var data := _rune(id)
	return data.glyph if data and data.glyph else RUNE_ICON
