class_name AskDialog
extends Control
## Domanda sì/no sopra un pannello, per le scelte che non si rifanno subito. `ask(…)` la apre, `confirmed` = ha detto sì.

signal confirmed


func _ready() -> void:
	%Cancel.pressed.connect(hide)
	%Confirm.pressed.connect(func() -> void:
		hide()
		confirmed.emit())
	visibility_changed.connect(func() -> void:
		if visible and not is_visible_in_tree():
			hide())   # chiuso il pannello sotto: riaprendolo la domanda vecchia non deve tornare


func ask(title: String, text: String, yes: String) -> void:
	%AskTitle.text = title
	%AskText.text = text
	%Confirm.text = yes
	show()
