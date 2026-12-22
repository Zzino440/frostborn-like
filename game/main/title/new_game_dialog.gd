extends Control
## Conferma di «Nuova partita» (schermata del titolo): quella di adesso resta da parte, ma dal gioco non ci si torna.

signal confirmed


func _ready() -> void:
	%Cancel.pressed.connect(hide)
	%Yes.pressed.connect(func() -> void:
		hide()
		confirmed.emit())
