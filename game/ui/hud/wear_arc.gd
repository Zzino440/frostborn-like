class_name WearArc
extends Control
## Quanto resta all'arma o all'attrezzo che un pulsante tondo sta per usare: filo ad arco in basso, dentro il cerchio, coi colori
## del filo delle caselle (ItemSlot.wear_color, rosso sotto WORN). C'è anche da nuovo: così si impara dove guardare.

const SPAN := 0.32                     ## quanto cerchio prende da pieno, in giri
const WIDTH := 3.0
const INSET := 8.0                     ## dal bordo del pulsante, dentro il suo filo bianco

var _left := -1.0
var _ink := Ink.new()


## Quota di vita rimasta (0–1); sotto zero = niente che si consumi, l'arco sparisce.
func show_left(left: float) -> void:
	if is_equal_approx(left, _left):
		return
	_left = left
	queue_redraw()


func _draw() -> void:
	if _left < 0.0:
		return
	var center := size * 0.5
	var radius := size.x * 0.5 - INSET
	var from := 0.5 + SPAN * 0.5               # da sinistra a destra, passando in basso
	_ink.arc(center, radius, WIDTH + 2.0, from - SPAN, from, ItemSlot.WEAR_TRACK)
	_ink.arc(center, radius, WIDTH, from - SPAN * _left, from, ItemSlot.wear_color(_left))
	_ink.draw(self)
