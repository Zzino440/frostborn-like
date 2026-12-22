extends Node
## Meno scambi di volume fra il gioco e il filo dell'audio (autoload). docs/optimization.md → «Crash del filo dell'audio».
## Godot, ogni volta che cambia il volume di un suono che sta suonando, ne butta la copia vecchia uno o due fotogrammi dopo senza
## chiedersi se il filo dell'audio la sta ancora leggendo: se quel filo resta fermo proprio lì per tanto, il gioco si chiude. Un
## AudioStreamPlayer3D ne fa uno a ogni passo di fisica finché suona. Qui i suoni nel mondo aggiornano posizione e volume una volta
## ogni EVERY passi (10 al secondo): a orecchio uguale, sei volte meno occasioni. Vale da solo per ogni suono 3D che entra in scena.
## Per i volumi che sfumano a mano: `SoundKeeper.slide`, che scrive solo quando il cambiamento si sentirebbe.

const EVERY := 6                       ## passi di fisica fra un aggiornamento e l'altro
const START := 2                       ## passi lasciati liberi dopo un `play()`: il suono parte lì dentro
const AUDIBLE := 0.1                   ## dB: sotto questa differenza non si riscrive il volume

enum { FREE, HELD, LOOK }              ## come l'ha lasciato il motore · fermato da qui · riacceso per un passo

var _players: Dictionary[AudioStreamPlayer3D, Vector2i] = {}   ## suono → (stato, passi liberi rimasti)
var _tick := 0


func _ready() -> void:
	process_physics_priority = 1000        # dopo chi fa partire i suoni in questo passo
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		_on_node_added(node)


func _on_node_added(node: Node) -> void:
	var player := node as AudioStreamPlayer3D
	if player and not _players.has(player):
		_players[player] = Vector2i(FREE, START)
		player.tree_exiting.connect(_forget.bind(player), CONNECT_ONE_SHOT)


func _forget(player: AudioStreamPlayer3D) -> void:
	if _players.get(player, Vector2i(FREE, 0)).x == HELD:
		player.set_physics_process_internal(true)   # spostato in un altro posto dell'albero: riparte com'era
	_players.erase(player)


## Il passo interno del suono è acceso solo mentre suona: `play()` lo accende, il motore lo spegne alla fine (e manda `finished`).
func _physics_process(_delta: float) -> void:
	_tick += 1
	for player in _players:
		var now := _players[player]
		var on := player.is_physics_processing_internal()
		if now.x == HELD:
			if on:
				_players[player] = Vector2i(FREE, START)        # un altro `play()`
			elif (_tick + player.get_instance_id() / 64) % EVERY == 0:
				player.set_physics_process_internal(true)
				_players[player] = Vector2i(LOOK, 0)
		elif not on:
			_players[player] = Vector2i(FREE, START)            # finito, o mai partito
		elif now.y > 0:
			_players[player] = Vector2i(now.x, now.y - 1)
		else:
			player.set_physics_process_internal(false)
			_players[player] = Vector2i(HELD, 0)


## Scrive il volume solo se la differenza si sente (o se è il silenzio, o il valore d'arrivo `goal`).
static func slide(db: float, player: AudioStreamPlayer, goal := INF) -> void:
	if not is_instance_valid(player):
		return
	db = maxf(db, -80.0)
	if absf(db - player.volume_db) >= AUDIBLE or (db != player.volume_db and (is_equal_approx(db, goal) or db == -80.0)):
		player.volume_db = db
