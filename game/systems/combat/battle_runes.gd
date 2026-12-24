class_name BattleRunes
extends Node
## Le rune e le vie di Hagall e di Týr che si sentono nello scontro (docs/progression.md → «Rune», «Vie»), tutte qui: il PG, la
## sua vita e i suoi colpi le chiamano nei pochi punti in cui possono cambiare qualcosa. Le altre rune sono statistiche o stanno
## dove si raccoglie e si costruisce. Figlio del Player. Quelle a tempo si vedono fra gli effetti (BuffStrip).

signal rind_broken                     ## la scorza ha parato: la barra si rompe (RindBar)

const STREAK := 3                      ## colpi della catena (ActionData.then): il terzo è quello di Tiwaz e della Falce
const STREAK_MEMORY := 3.0             ## secondi senza colpire e la catena riparte dal primo
const SPECIAL := 1.6                   ## Tiwaz e Laguz: +60%
const COUNTER := 1.5                   ## contrattacco, senza rune: il primo colpo dopo aver schivato davvero, entro COUNTER_TIME
const COUNTER_TIME := 3.0
const AFTER_DODGE := 3.0               ## Laguz: secondi per usare il colpo dopo la schivata
const SHELTER := 2.0                   ## Algiz: secondi di riparo dopo la schivata
const WEAK_LIFE := 0.35                ## Naudiz: sotto questa quota di vita
const HARDEN := 0.08                   ## Isa: riduzione a ogni colpo subito, fino a HARDEN_MAX
const HARDEN_MAX := 0.32
const HARDEN_TIME := 6.0
const CHILL := 0.5                     ## Hagalaz: chi colpisce va a metà velocità per CHILL_TIME secondi
const CHILL_TIME := 2.0
const KILL_LIFE := 6.0                 ## Sowilo
const FURY := 0.04                     ## via di Týr, Furia: danno in più per ogni nemico abbattuto, fino a FURY_MOST volte
const FURY_MOST := 5
const FURY_TIME := 10.0
const MARKED := 1.4                    ## Marchio: il prossimo colpo su chi si è attraversato schivando, entro MARK_TIME
const MARK_TIME := 6.0
const ROLL := 0.6                      ## secondi in cui una schivata può attraversare qualcuno
const SCYTHE := 2.6                    ## Falce: metri tutt'attorno presi dal terzo colpo di fila…
const SCYTHE_HASTE := 1.0              ## …e secondi in meno alle ricariche delle mosse, se prende qualcuno
const RIND := 0.5                      ## via di Hagall, Scorza: quanto passa del primo colpo dopo RIND_TIME secondi senza danni
const RIND_TIME := 10.0
const SONG_LIFE := 8.0                 ## Fiato
const STONE_LIFE := 0.25               ## Roccia: sotto questa quota di vita
const RUNE_ICON := preload("res://assets/third_party/game_icons/rune_stone.svg")
const SNEAK_SOUND := preload("res://assets/third_party/freesound/fight/sneak_hit.ogg")
const FURY_ICON := preload("res://assets/third_party/game_icons/muscle_up.svg")
const RIND_SOUND := preload("res://assets/third_party/freesound/fight/shield_block_01.ogg")
const DEATH_SOUND := preload("res://assets/third_party/freesound/galdr/song_stoneskin.ogg")

var strong := false                    ## l'ultimo colpo dato era speciale (suono, scossa): lo legge il Player
var rind := 0.0                        ## quanto è tornata la scorza (1 = para il prossimo colpo)
var streak := 0                        ## a che colpo della catena si è (0, 1, 2): lo legge il Player per scegliere il gesto
var in_move := false                   ## il colpo di adesso è una mossa: non è della catena, né la fa avanzare (lo dice il Player)

var _since_swing := INF
var _counter := 0.0                    ## secondi rimasti per il contrattacco
var _dodged := 0.0                     ## secondi rimasti per il colpo di Laguz
var _shelter := 0.0                    ## secondi rimasti del riparo di Algiz
var _stood := false                    ## Perthro già usata in questa uscita
var _stoned := false                   ## Roccia già usata in questa uscita
var _fury := 0
var _wide: AttackData                  ## il colpo dell'arma in mano, tutt'attorno (Falce)
var _wide_of: AttackData
var _rolling := 0.0
var _marking := false                  ## chi si attraversa adesso resta segnato (Marchio)
var _crossed := {}                     ## corpi che la schivata o il Balzo attraversa → distanza a cui si è dentro

@onready var _player: CharacterBody3D = get_parent()


func _ready() -> void:
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	GameEvents.place_entered.connect(func(_place: Resource) -> void:
		_stood = false
		_stoned = false)
	_player.get_node(^"Galdr").sung.connect(func(_song: GaldrData) -> void:
		if Progress.has_step(&"hagall_breath"):
			_player.cure(SONG_LIFE))
	set_physics_process(false)             # solo mentre una schivata attraversa qualcuno


func _process(delta: float) -> void:
	if Progress.has_step(&"hagall_rind"):
		rind = minf(rind + delta / RIND_TIME, 1.0)
	else:
		rind = 0.0
	_since_swing += delta
	if _since_swing > STREAK_MEMORY:
		streak = 0
	_counter -= delta
	_dodged -= delta
	_shelter -= delta


# --- colpi dati -----------------------------------------------------------

## Quanto fa in più questo colpo contro `foe`, oltre al danno delle armi (Melee lo moltiplica). Chi non ti ha visto si riconosce
## adesso, prima che il colpo lo svegli.
func against(foe: Health) -> float:
	var out := 1.0
	if streak == STREAK - 1 and not in_move and Progress.has(&"rune_tiwaz"):
		out *= SPECIAL
	if _counter > 0.0:
		out *= COUNTER
	if _dodged > 0.0 and Progress.has(&"rune_laguz"):
		out *= SPECIAL
	var enemy := foe.get_parent()
	var data := enemy.get(&"data") as EnemyData
	if data and data.biped and Progress.has(&"rune_mannaz"):
		out *= 1.2
	if Progress.has(&"rune_dagaz") and enemy.has_method(&"unaware") and enemy.unaware():
		out *= 3.0
		_player.sound_at(SNEAK_SOUND, enemy.global_position, -2.0)
	if WayMark.take(enemy):
		out *= MARKED
	strong = strong or out >= Melee.STRONG
	return out


## Danno delle armi: statistiche di vestiti, livello e doni, più Othala.
func weapon_factor() -> float:
	return _player.stats.factor(StatModifier.Stat.WEAPON_DAMAGE) + _extra(&"rune_othala", StatModifier.Stat.WEAPON_DAMAGE, 0.15)


## Falce: il terzo colpo di fila prende chiunque stia attorno. Restituisce il colpo da dare al posto di `attack`.
func sweep(attack: AttackData) -> AttackData:
	if in_move or streak != STREAK - 1 or not Progress.has_step(&"tyr_scythe"):
		return attack
	if _wide_of != attack:
		_wide_of = attack
		_wide = attack.duplicate()
		_wide.arc_deg = 400.0              # più di un giro: chi sta esattamente dietro è a 180°
		_wide.reach = maxf(attack.reach, SCYTHE)
	SweepRing.spawn(_player, _wide.reach)
	return _wide


## Un colpo è partito: la catena non scade mentre arriva.
func keep_streak() -> void:
	_since_swing = 0.0


## Dopo ogni colpo d'arma: `hits` = quanti ne ha presi. La catena va avanti anche a vuoto: la interrompe solo una pausa lunga.
func swung(hits: int) -> void:
	_since_swing = 0.0
	if hits > 0:
		_dodged = 0.0
		_counter = 0.0
	if in_move:
		return
	if hits > 0 and streak == STREAK - 1 and Progress.has_step(&"tyr_scythe"):
		_player.moves.hasten(SCYTHE_HASTE)
	streak = (streak + 1) % STREAK


# --- colpi subiti ---------------------------------------------------------

## Quanto del colpo passa dopo la protezione dei vestiti (Health.guard).
func guard(amount: float) -> float:
	if _player.stats.has_buff(&"galdr_stoneskin"):
		amount *= 1.0 - Progress.song(&"galdr_stoneskin").power
	if _shelter > 0.0 and Progress.has(&"rune_algiz"):
		amount *= 0.6
	if _player.health.health < _player.health.max_health * WEAK_LIFE and Progress.has(&"rune_naudiz"):
		amount *= 0.7
	if rind >= 1.0:
		_crack(amount * (1.0 - RIND))
		amount *= RIND
	rind = 0.0
	return amount


## La scorza si rompe al posto del PG: schegge, suono, e quanto ha tolto al colpo.
func _crack(spared: float) -> void:
	rind_broken.emit()
	var at := _player.global_position + Vector3.UP
	Burst.spawn(_player.get_parent(), at, {count = 16, color = Color(0.8, 0.9, 0.95, 0.95), size = 0.17, speed = 4.2, seconds = 0.55,
			fall = -5.0, radius = 0.45})
	_player.sound_at(RIND_SOUND, at, -2.0)
	DamageNumber.word(_player.get_parent(), at + Vector3.UP * 1.5, "Scorza −%d" % roundi(spared), RuneCell.ICE)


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
	GameEvents.notice.emit(_glyph(&"rune_perthro"), "Perthro ti ha salvato", "Il colpo era mortale: sei rimasto in piedi. Una volta a uscita")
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
				[StatModifier.make(StatModifier.Stat.DAMAGE_REDUCTION, hard)] as Array[StatModifier], HARDEN_TIME, "−%d%%" % roundi(hard * 100.0))
	if not _stoned and _player.health.health < _player.health.max_health * STONE_LIFE and Progress.has_step(&"hagall_stone") \
			and not _player.stats.has_buff(&"galdr_stoneskin"):
		_stoned = true
		var skin: GaldrData = Progress.song(&"galdr_stoneskin")
		GaldrEffect.release(skin, _player)
		GameEvents.notice.emit(skin.icon, skin.title, "Eri quasi a terra: è partita da sola (via di Hagall)")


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


# --- schivata, cure, urli -------------------------------------------------

## Un colpo è andato a vuoto grazie alla schivata: il prossimo del PG fa di più.
func slipped() -> void:
	_counter = COUNTER_TIME


func dodged() -> void:
	_dodged = AFTER_DODGE
	if Progress.has(&"rune_algiz"):
		_shelter = SHELTER
		_player.stats.add_buff(&"rune_algiz", "Algiz", _glyph(&"rune_algiz"), [] as Array[StatModifier], SHELTER)
	if Progress.has_step(&"tyr_mark"):
		pass_through(ROLL, true)


## Per `seconds` i nemici vicini non fanno da ostacolo: la schivata del Marchio (`marking`: chi si attraversa resta segnato) e il
## Balzo. Poi tornano solidi appena non ci si è più dentro.
func pass_through(seconds: float, marking := false) -> void:
	_rolling = seconds
	_marking = marking
	for body: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP):
		if body is PhysicsBody3D and body.global_position.distance_to(_player.global_position) < 6.0 and not _crossed.has(body):
			_crossed[body] = TargetRing.diameter_around(body) * 0.5 + 0.2
			_player.add_collision_exception_with(body)
	set_physics_process(not _crossed.is_empty())


func _physics_process(delta: float) -> void:
	_rolling -= delta
	for body in _crossed.keys():
		if not is_instance_valid(body):
			_crossed.erase(body)
			continue
		var to: Vector3 = body.global_position - _player.global_position
		var inside: bool = Vector2(to.x, to.z).length() < _crossed[body]
		if _rolling > 0.0:
			if inside and _marking and Health.of(body).is_alive():
				WayMark.put(body, MARK_TIME)
		elif not inside or _rolling < -1.0:
			_player.remove_collision_exception_with(body)
			_crossed.erase(body)
	set_physics_process(not _crossed.is_empty())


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


## Sowilo (e la statistica KILL_HEAL): ogni nemico abbattuto ridà vita. Furia: e fa colpire più forte per un po'.
func _on_enemy_killed(_data: Resource, _enemy: Node3D) -> void:
	if Progress.has_step(&"tyr_fury"):
		_fury = mini(_fury + 1, FURY_MOST) if _player.stats.has_buff(&"tyr_fury") else 1
		_player.stats.add_buff(&"tyr_fury", "Furia", FURY_ICON,
				[StatModifier.make(StatModifier.Stat.WEAPON_DAMAGE, FURY * _fury)] as Array[StatModifier], FURY_TIME, "+%d%%" % roundi(FURY * _fury * 100.0))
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
