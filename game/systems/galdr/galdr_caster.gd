class_name GaldrCaster
extends Node
## Chi grida gli urli (docs/progression.md → «Urli», docs/combat.md → «Urli»): quello sul pulsante, le parole una dopo l'altra,
## la ricarica di ognuno, il bersaglio, il gesto. Cosa succede lo fa `GaldrData.effect`. Figlio del Player. L'HUD chiama
## `press` quando il dito scende e `let_go` quando si alza, e legge `left` / `total` / `spoken`.

signal sung(song: GaldrData)           ## l'urlo è uscito: la ricarica parte adesso
signal refilled                        ## tutti pronti in un colpo solo, o finito un caricamento: il pulsante si rilegge

const CAST: ActionData = preload("res://data/actions/action_galdr_cast.tres")   ## il gesto, uno per parola (`then`), sempre più grande; ogni parola dura il suo `impact_time`
const OPENS := 0.24                    ## secondo dei gesti in cui le braccia si aprono: un urlo lasciato a metà parola esce da lì
const SCARES := 9.0                    ## metri per parola entro cui i corvi si alzano
const CAST_SOUND := preload("res://game/systems/galdr/sounds/song_cast.tres")
const LINE_AT := 2.35                  ## metri da terra della riga delle parole, sopra la testa
const LINE_IN := 24.0                  ## punti di cui la riga, messa di lato, torna sopra la testa
const FREE_EVERY := 5                  ## con l'oro degli urli, uno ogni tanti torna subito
const FLY_TIME := 0.45                 ## secondi in cui le parole volano via

var said := 0                          ## parole dette fino in fondo nell'urlo in corso (o nell'ultimo)
var waiting := false                   ## il pulsante è giù e questa pressione non ha ancora gridato: parte appena può

var _shouts := 0                                 ## usciti finora
var _left: Dictionary[StringName, float] = {}    ## galdr → secondi che mancano
var _total: Dictionary[StringName, float] = {}
var _held := false                     ## il pulsante è ancora premuto: finita una parola se ne dice un'altra
var _breath := 0.0                     ## secondi dall'inizio della parola di adesso
var _breathed := false                 ## …il fiato che si vede è già uscito
var _line: Label3D                     ## le parole sopra la testa, finché l'urlo non esce

@onready var _player: CharacterBody3D = get_parent()


func _ready() -> void:
	SongStone.register()               # prima che main carichi la prima terra
	GameEvents.player_respawned.connect(refill)
	_player.dodged.connect(_hush.unbind(1))


func _process(delta: float) -> void:
	_breath += delta
	if _line and not _breathed and _breath >= OPENS:
		_breathed = true
		_breathe(said + 1)
	for id in _left.keys():
		_left[id] -= delta
		if _left[id] <= 0.0:
			_left.erase(id)
	if waiting and chosen() and ready_to_sing(chosen()):
		waiting = not sing(true)


## Durante un caricamento la ricarica sta ferma, il pulsante no.
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED:
		refilled.emit()


## L'urlo sul pulsante (null = vuoto).
func chosen() -> GaldrData:
	return Progress.song(Progress.slots[0])


## Le parole dette fin qui, con la frazione di quella che si sta dicendo (-1 = non sta gridando).
func spoken() -> float:
	return said + minf(_breath / CAST.impact_time, 1.0) if _line else -1.0


## Secondi che mancano perché torni (0 = pronto).
func left(song: GaldrData) -> float:
	return _left.get(song.id, 0.0)


func total(song: GaldrData) -> float:
	return _total.get(song.id, song.recharge)


## Contro chi va: il bersaglio agganciato se è vivo e a tiro, altrimenti il nemico vivo più vicino a tiro (null = nessuno, o
## l'urlo non ne vuole).
func target_for(song: GaldrData) -> Health:
	if song.aim_range <= 0.0:
		return null
	var locked: Variant = _player.enemy_target      # Variant: può essere appena sparito dalla scena
	if is_instance_valid(locked) and locked.is_alive() and _distance(locked) <= song.aim_range:
		return locked
	var best: Health
	var best_distance := song.aim_range
	for body in get_tree().get_nodes_in_group(Targeting.GROUP):
		var health := Health.of(body)
		if health and health.is_alive() and _distance(health) <= best_distance:
			best = health
			best_distance = _distance(health)
	return best


func ready_to_sing(song: GaldrData) -> bool:
	return left(song) <= 0.0 and not Hearth.oaths.forbids(&"shout") and (song.aim_range <= 0.0 or target_for(song) != null)


## Grida l'urlo del pulsante: si gira verso il bersaglio e continua a camminare piano; con una parola esce a metà del gesto.
## `hold` = finché non arriva `let_go` dice anche le altre che si sanno; lasciato prima, esce subito con quelle dette.
## Interrompe un colpo a metà; una schivata prima che esca lo annulla, senza consumare la ricarica.
func sing(hold := false) -> bool:
	var song := chosen()
	if not song or left(song) > 0.0:
		return false
	if Hearth.oaths.forbids(&"shout"):
		GameEvents.notice.emit(song.icon, song.title, "Hai giurato di non alzare la voce")
		return false
	var target := target_for(song)
	if song.aim_range > 0.0 and not target:
		GameEvents.notice.emit(song.icon, song.title, "Nessun nemico a tiro")
		return false
	if not _player.break_off(CAST):
		return false
	if target:
		_player.face(target.get_parent())
	_held = hold
	_shout(song, target)
	return true


## Il pulsante va giù. Se adesso non può (rotola, mangia, raccoglie, manca poco alla ricarica) parte appena può, finché resta giù:
## una volta sola per pressione. Premuto di nuovo mentre dice la prima parola, è come se non fosse mai stato lasciato.
func press() -> void:
	waiting = not _line and not sing(true)
	_held = true


func let_go() -> void:
	_held = false
	waiting = false


func _shout(song: GaldrData, target: Health) -> void:
	said = 0
	_say(song)
	await _player.play_action(CAST, _release.bind(song, target), false, true, _goes_on.bind(song))
	_hush()


## Finita la prima parola, a ogni fotogramma (Player.play_action): vero = l'urlo non esce ancora, se ne sta dicendo un'altra.
func _goes_on(song: GaldrData) -> bool:
	if said == 0 or _breath >= CAST.impact_time:
		said += 1
		if said == Progress.words_known():
			return false
		if _held:
			_say(song)
	return _held


## Comincia la prossima parola: compare sopra la testa dopo le altre, il gesto si fa più grande, il fiato più basso e più forte.
func _say(song: GaldrData) -> void:
	_breath = 0.0
	_breathed = false
	if said == 0:
		_line = SongStone.glowing("")
		_line.modulate.a = 1.0
		_line.outline_modulate.a = 0.9
		_line.position.y = LINE_AT
		_make_room()
		_player.add_child(_line)
	else:
		_player.model.chain_strike(0.0, CAST.links()[said])
	_line.text = _words(song, said + 1)
	_line.create_tween().tween_property(_line, ^"pixel_size", SongStone.VERSE_PIXEL, 0.16).from(SongStone.VERSE_PIXEL * 1.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var voice := AudioStreamPlayer3D.new()
	voice.stream = CAST_SOUND
	voice.bus = &"SFX"
	voice.unit_size = 6.0
	voice.volume_db = -3.0 + 1.5 * said
	voice.pitch_scale = 1.0 - 0.1 * said
	voice.finished.connect(voice.queue_free)
	_player.get_parent().add_child(voice)
	voice.global_position = _player.global_position + Vector3.UP * 1.4
	voice.play()
	Haptics.tap(0.15 * (said + 1))
	_player.nudge_camera(-_player.visual.global_basis.z, 0.1 * (said + 1))


## Il fiato esce quando la bocca si apre, più lungo a ogni parola.
func _breathe(word: int) -> void:
	var skeleton: Skeleton3D = _player.model.skeleton
	var ahead := skeleton.global_basis.z.normalized()
	var mouth := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"Head")).origin + ahead * 0.16 + Vector3.UP * 0.05
	Flurry.puff(mouth, 6 + 5 * word, {color = Color(Flurry.BREATH, 0.6), speed = 0.5 + 0.2 * word, lift = 0.1, ahead = ahead * (2.5 + 1.5 * word),
			spread = 0.05, size = 0.09 + 0.05 * word, life = 0.45, fall = -0.2, drag = 2.6, bits = 0.0})


## Con un bersaglio la riga parte dalla testa e va dall'altra parte: in mezzo gli coprirebbe il nome e la vita (TargetBar).
func _make_room() -> void:
	var foe: Variant = _player.enemy_target         # Variant: può essere appena sparito dalla scena
	if not is_instance_valid(foe):
		return
	var to: Vector3 = foe.get_parent().global_position - _player.global_position
	var on_the_right := to.dot(get_viewport().get_camera_3d().global_basis.x) > 0.0
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if on_the_right else HORIZONTAL_ALIGNMENT_LEFT
	_line.offset.x = LINE_IN if on_the_right else -LINE_IN


func _words(song: GaldrData, count: int) -> String:
	return " ".join(song.words.slice(0, count)).to_upper()


## L'urlo esce. Se il bersaglio è caduto mentre si gridava va al più vicino a tiro; senza nessuno il fiato non è sprecato.
func _release(song: GaldrData, aim: Variant) -> void:
	var target: Health = aim if is_instance_valid(aim) and aim.is_alive() else target_for(song)
	if song.aim_range > 0.0 and not target:
		return
	if _breath < OPENS:                # lasciato mentre raccoglieva il fiato per un'altra parola
		_player.model.chain_strike(OPENS, CAST.links()[said - 1])
	_total[song.id] = _player.runes.recharge(song.recharge * GaldrEffect.RECHARGE[said - 1])
	_left[song.id] = _total[song.id]
	_shouts += 1
	Crow.startle(_player.global_position, SCARES * said, _player)
	if _shouts % FREE_EVERY == 0 and Saga.feats.golden(&"feat_songs"):
		_left.erase(song.id)
		GameEvents.notice.emit(song.icon, song.title, "Pronto di nuovo subito, senza ricarica")
	GaldrEffect.release(song, _player, target, said)
	Haptics.tap(0.6)
	_fly(song)
	sung.emit(song)
	GameEvents.happened.emit(&"sung", song.id)


## Le parole dette fino in fondo volano via in avanti; quella lasciata a metà non c'è più.
func _fly(song: GaldrData) -> void:
	_line.text = _words(song, said)
	var tween := _line.create_tween().set_parallel()
	tween.tween_property(_line, ^"position", _line.position + Vector3.UP * 0.5 - _player.visual.global_basis.z * 1.2, FLY_TIME)
	tween.tween_property(_line, ^"modulate:a", 0.0, FLY_TIME)
	tween.tween_property(_line, ^"outline_modulate:a", 0.0, FLY_TIME)
	tween.chain().tween_callback(_line.queue_free)
	_line = null


## Le parole di un urlo che non è uscito spariscono.
func _hush() -> void:
	if _line:
		_line.queue_free()
		_line = null


## Tutti gli urli tornano subito: rialzandosi alla base (e per il menu cheat).
func refill() -> void:
	_left.clear()
	refilled.emit()


func _distance(health: Health) -> float:
	var to := (health.get_parent() as Node3D).global_position - _player.global_position
	return Vector2(to.x, to.z).length()
