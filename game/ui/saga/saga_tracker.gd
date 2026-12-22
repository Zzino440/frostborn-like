extends Control
## Obiettivo di adesso sotto la vita: titolo, quanto manca, tocco = Saga (docs/progression.md → «Sempre un obiettivo vicino e uno lontano»).

var _player: Node


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
