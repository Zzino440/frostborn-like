extends Control
## Stagione in alto a destra: segno, giornate che mancano all'inverno, focolare (docs/winter.md).

var _player: Node


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
