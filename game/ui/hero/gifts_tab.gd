extends GridContainer
## Linguetta «Forze dei re» della schermata Eroe: un riquadro per re. Abbattuto = la forza che si è presa (o il pulsante per
## sceglierla); in piedi = la sagoma, dove aspetta e cosa si può prendere da lui; quelli più lontani restano senza nome.

signal choose_pressed

var _cards: Array[KingCard] = []


func _ready() -> void:
	for king: StringName in Progress.KINGS:
		var card := KingCard.new(king)
		card.choose_pressed.connect(choose_pressed.emit)
		add_child(card)
		_cards.append(card)


func refresh() -> void:
	for card in _cards:
		card.refresh()
