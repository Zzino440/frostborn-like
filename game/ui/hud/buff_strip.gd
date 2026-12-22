extends HBoxContainer
## Effetti a tempo del PG (PlayerStats.buffs): pasto, Scaldato, galdr; icona e tempo che resta.

var _player: Node


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
