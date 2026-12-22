extends Control
## Vita del signore o del nemico con un nome, in alto al centro, finché si combatte.

var _player: Node


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
