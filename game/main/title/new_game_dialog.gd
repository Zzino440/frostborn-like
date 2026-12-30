extends Control
## Conferma di «Nuova partita» (schermata del titolo): quella di adesso resta, si ritrova in «Carica partita».

signal confirmed


func _ready() -> void:
	%Cancel.pressed.connect(hide)
	%Yes.pressed.connect(func() -> void:
		hide()
		confirmed.emit())
