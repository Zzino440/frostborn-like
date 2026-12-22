extends Control
## Schivata: capriola nella direzione del joystick (docs/gameplay.md). Tasto Maiusc.

var _player: Node


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
