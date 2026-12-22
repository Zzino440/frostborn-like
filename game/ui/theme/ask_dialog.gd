class_name AskDialog
extends Control
## Domanda sì/no sopra un pannello, per le scelte che non si rifanno subito. `ask(…)` la apre, `confirmed` = ha detto sì.

signal confirmed


func _ready() -> void:
	%Cancel.pressed.connect(hide)
	%Confirm.pressed.connect(func() -> void:
		hide()
		confirmed.emit())


func ask(title: String, text: String, yes: String) -> void:
	%AskTitle.text = title
	%AskText.text = text
	%Confirm.text = yes
	show()
