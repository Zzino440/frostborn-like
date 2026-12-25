class_name EnemyVoice
extends RefCounted
## La gola di un nemico (docs/gameplay.md → «Le voci dei nemici»): un verso alla volta, e in tutto lo scontro due. Prima ogni verso
## partiva per conto suo: un branco addosso erano tre avvisi, due ringhi d'attacco lunghi due secondi e un lamento a ogni colpo,
## tutti insieme. Chi non trova posto tace; il colpo si sente lo stesso, lo suona l'arma (Player._sound_blow).

enum { IDLE, ALERT, HURT, ATTACK, DEATH, ROAR }   ## in ordine: nella stessa gola un verso copre solo quelli prima di lui

const CHOIR := 2                       ## voci insieme: oltre, lamenti e avvisi tacciono. Attacchi, morti e re si sentono sempre
const APART := {ALERT: 1.6, HURT: 0.9, DEATH: 0.25}   ## secondi fra due versi dello stesso tipo, chiunque li faccia
const GROAN_AGAIN := 1.6               ## secondi prima che lo stesso nemico si lamenti ancora (il colpo d'oro non aspetta)
const SECOND := -7.0                   ## dB: attacca mentre un altro sta già attaccando
const UNDER := {HURT: -6.0, DEATH: -3.0}   ## dB: sotto il colpo che li provoca
const CUT := 0.08                      ## secondi in cui si spegne il verso che lascia il posto

static var _choir: Dictionary[int, Vector2i] = {}   ## chi sta facendo un verso (id dell'istanza) → (tick in cui finisce, tipo)
static var _next: Dictionary[int, int] = {}         ## tipo → tick di fisica da cui se ne può sentire un altro

var _me: Enemy
var _kind := IDLE
var _until := 0                        ## tick fino a cui i versi meno importanti non lo coprono
var _groan_from := 0
var _sound: AudioStreamPlayer3D


func _init(me: Enemy) -> void:
	_me = me


## Prova a fare un verso; falso = tace. `pitch` = EnemyData.voice_pitch per la voce, 1 per i colpi (montati a tempo col gesto).
## `matters` = secondi in cui i versi meno importanti non lo coprono (un attacco: fino all'ultimo impatto); 0 = finché dura.
## `wait` = secondi prima che si senta: la gola è già sua.
func cry(kind: int, stream: AudioStream, pitch := 1.0, matters := 0.0, wait := 0.0) -> bool:
	var now := Engine.get_physics_frames()
	if stream == null or (now < _until and kind < _kind):
		return false
	var others := 0
	var attacking := false
	for id: int in _choir.keys():
		if _choir[id].x <= now:
			_choir.erase(id)
		elif id != _me.get_instance_id():
			others += 1
			attacking = attacking or _choir[id].y == ATTACK
	var strong := kind == HURT and DamageNumber.strong
	if kind <= HURT and others >= CHOIR:
		return false
	if not strong and (now < _next.get(kind, 0) or (kind == HURT and now < _groan_from)):
		return false
	cut()
	_kind = kind
	_until = now + _ticks(matters if matters > 0.0 else _length(stream))
	_choir[_me.get_instance_id()] = Vector2i(now + _ticks(wait + _length(stream)), kind)
	_next[kind] = now + _ticks(APART.get(kind, 0.0))
	if kind == HURT:
		_groan_from = now + _ticks(GROAN_AGAIN)
	_sound = _me.sound(stream, _me, pitch, SECOND if kind == ATTACK and attacking else UNDER.get(kind, 0.0), wait)
	return true


## Smette: il colpo che annunciava non arriva più, o un altro verso prende il posto.
func cut() -> void:
	_until = 0
	_choir.erase(_me.get_instance_id())
	if is_instance_valid(_sound) and not _sound.is_queued_for_deletion():
		var tween := _sound.create_tween()
		tween.tween_property(_sound, ^"volume_db", -50.0, CUT)
		tween.tween_callback(_sound.queue_free)
	_sound = null


func attacking() -> bool:
	return _kind == ATTACK and Engine.get_physics_frames() < _until


static func _ticks(seconds: float) -> int:
	return int(seconds * Engine.physics_ticks_per_second)


## Un randomizer non sa quanto dura: vale il più lungo dei suoi.
static func _length(stream: AudioStream) -> float:
	var random := stream as AudioStreamRandomizer
	if random == null:
		return stream.get_length()
	var out := 0.0
	for i in random.streams_count:
		out = maxf(out, random.get_stream(i).get_length())
	return out
