extends Control
## I due galdr pronti (Progress.slots): icona, ricarica, tocco = canta (docs/progression.md → «Galdr»). Tasti Q e R.

var _player: Node


## Lo chiama l'HUD una volta, col PG.
func bind(player: Node) -> void:
	_player = player
