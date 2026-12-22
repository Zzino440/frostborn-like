class_name GaldrCaster
extends Node
## Chi canta i galdr (docs/progression.md → «Galdr»): le due caselle di Progress, la ricarica di ognuno, il bersaglio, il gesto.
## Cosa succede lo fa `GaldrData.effect`. Figlio del Player. L'HUD chiama `sing(casella)` e legge `left` / `total`.

signal sung(song: GaldrData)           ## il canto è uscito: la ricarica parte adesso
signal refilled                        ## tutti pronti in un colpo solo

const CAST: ActionData = preload("res://data/actions/action_galdr_cast.tres")
const CAST_SOUND := preload("res://game/systems/galdr/sounds/song_cast.tres")

var _left: Dictionary[StringName, float] = {}    ## galdr → secondi che mancano
var _total: Dictionary[StringName, float] = {}

@onready var _player: CharacterBody3D = get_parent()


func _ready() -> void:
	SongStone.register()               # prima che main carichi la prima terra
	GameEvents.player_respawned.connect(refill)


func _process(delta: float) -> void:
	for id in _left.keys():
		_left[id] -= delta
		if _left[id] <= 0.0:
			_left.erase(id)


## Il galdr della casella (null = vuota o ancora chiusa).
func song_in(slot: int) -> GaldrData:
	return Progress.song(Progress.slots[slot]) if slot < Progress.open_slots() and Progress.slots[slot] != &"" else null


## Secondi che mancano perché torni (0 = pronto).
func left(song: GaldrData) -> float:
	return _left.get(song.id, 0.0)


func total(song: GaldrData) -> float:
	return _total.get(song.id, song.recharge)


## Contro chi va: il bersaglio agganciato se è vivo e a tiro, altrimenti il nemico vivo più vicino a tiro (null = nessuno, o
## il canto non ne vuole).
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
	return left(song) <= 0.0 and (song.aim_range <= 0.0 or target_for(song) != null)


## Canta il galdr della casella: si gira verso il bersaglio e continua a camminare piano; il canto esce a metà del gesto.
## Interrompe un colpo a metà; una schivata prima che esca lo annulla, senza consumare la ricarica.
func sing(slot: int) -> bool:
	var song := song_in(slot)
	if not song or left(song) > 0.0:
		return false
	var target := target_for(song)
	if song.aim_range > 0.0 and not target:
		GameEvents.notice.emit(song.icon, song.title, "Nessun nemico a tiro")
		return false
	if not _player.break_off(CAST):
		return false
	if target:
		_player.face(target.get_parent())
	_player.sound_at(CAST_SOUND, _player.global_position + Vector3.UP * 1.4, -3.0)
	_player.play_action(CAST, _release.bind(song, target), false, true)
	return true


## Il canto esce. Se il bersaglio è caduto mentre si cantava va al più vicino a tiro; senza nessuno il fiato non è sprecato.
func _release(song: GaldrData, aim: Variant) -> void:
	var target: Health = aim if is_instance_valid(aim) and aim.is_alive() else target_for(song)
	if song.aim_range > 0.0 and not target:
		return
	_total[song.id] = _player.runes.recharge(song.recharge)
	_left[song.id] = _total[song.id]
	GaldrEffect.release(song, _player, target)
	Haptics.tap(0.6)
	sung.emit(song)
	GameEvents.happened.emit(&"sung", song.id)


## Tutti i galdr tornano subito: rialzandosi alla base (e per il menu cheat).
func refill() -> void:
	_left.clear()
	refilled.emit()


func _distance(health: Health) -> float:
	var to := (health.get_parent() as Node3D).global_position - _player.global_position
	return Vector2(to.x, to.z).length()
