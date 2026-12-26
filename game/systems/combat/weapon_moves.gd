class_name WeaponMoves
extends Node
## Le mosse delle armi (docs/combat.md → «Giro e Balzo»): quali si sanno, se l'arma in mano le fa, quanto manca a ognuna. Con
## l'arco gli stessi due pulsanti fanno altro: è la mossa con lo stesso `id` fra quelle dell'arma (`now`), e la ricarica è una. Il
## colpo lo dà il Player (`use_move`), come quelli della catena. Figlio del Player. La ricarica è della mossa, non dell'arma:
## cambiandola in mano non torna.

signal changed                         ## una in più, usata, o ricariche accorciate: i pulsanti si rileggono

const ALL: Array[WeaponMoveData] = [preload("res://data/moves/move_leap.tres"), preload("res://data/moves/move_spin.tres")]

var _left: Dictionary[StringName, float] = {}    ## mossa → secondi che mancano
var _total: Dictionary[StringName, float] = {}

@onready var _player: CharacterBody3D = get_parent()


func _ready() -> void:
	GameEvents.player_respawned.connect(refill)
	GameEvents.player_respawned.connect(_learn)   # anche un'uscita finita male insegna
	GameEvents.place_entered.connect(_learn.unbind(1))


func _process(delta: float) -> void:
	for id in _left.keys():
		_left[id] -= delta
		if _left[id] <= 0.0:
			_left.erase(id)


## Durante un caricamento le ricariche stanno ferme, i pulsanti no: finito, si rileggono.
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED:
		changed.emit()


func known(move: WeaponMoveData) -> bool:
	return Seasons.days >= move.outings


## Quello che `move` è con l'arma in mano (null = non la fa).
func now(move: WeaponMoveData) -> WeaponMoveData:
	if _player.can_attack():
		for one: WeaponMoveData in _player.held.action.moves:
			if one.id == move.id:
				return one
	return null


## L'arma in mano la fa.
func fits(move: WeaponMoveData) -> bool:
	return now(move) != null


## Secondi che mancano perché torni (0 = pronta).
func left(move: WeaponMoveData) -> float:
	return _left.get(move.id, 0.0)


func total(move: WeaponMoveData) -> float:
	return _total.get(move.id, move.recharge)


## È andata a segno: la ricarica parte adesso.
func spend(move: WeaponMoveData) -> void:
	_total[move.id] = _player.runes.recharge(move.recharge)
	_left[move.id] = _total[move.id]
	changed.emit()


## Tornano tutte prima di `seconds` (via di Týr, Falce).
func hasten(seconds: float) -> void:
	for id in _left:
		_left[id] -= seconds
	changed.emit()


func refill() -> void:
	_left.clear()
	changed.emit()


## Tornando da un'uscita se ne può sapere una in più: si dice una volta sola.
func _learn() -> void:
	for move in ALL:
		if known(move) and Progress.first("move:%s" % move.id):
			var mine := now(move) if fits(move) else move
			GameEvents.announced_with.emit("Nuova mossa · %s" % mine.title, mine.text, [mine.icon])
	changed.emit()
