extends Control
## Fama: filo in fondo allo schermo, livello e «+N» quando sale (docs/progression.md).

var _player: Node


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
