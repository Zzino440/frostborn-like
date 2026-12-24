class_name WearArc
extends Control
## Quanto resta all'arma o all'attrezzo che un pulsante tondo sta per usare: arco in basso, dentro il cerchio, coi colori del
## filo degli slot (ItemSlot.WEAR_COLOR, rosso sotto WORN). C'è anche da nuovo: così si impara dove guardare.

const SPAN := PI * 0.64                ## quanto cerchio prende da pieno
const WIDTH := 6.0
const INSET := 9.0                     ## dal bordo del pulsante, dentro il filo azzurro di Attacco
const TRACK := Color(0.04, 0.05, 0.07, 0.7)

var _left := -1.0


## Quota di vita rimasta (0–1); sotto zero = niente che si consumi, l'arco sparisce.
func show_left(left: float) -> void:
	if is_equal_approx(left, _left):
		return
	_left = left
	queue_redraw()


func _draw() -> void:
	if _left < 0.0:
		return
	_arc(1.0, WIDTH + 2.0, TRACK)
	_arc(_left, WIDTH, ItemSlot.WEAR_COLOR if _left > ItemSlot.WORN else ItemSlot.WORN_COLOR)


func _arc(share: float, width: float, color: Color) -> void:
	var center := size * 0.5
	var radius := size.x * 0.5 - INSET
	var from := PI * 0.5 + SPAN * 0.5          # da sinistra a destra, passando in basso
	var to := from - SPAN * share
	draw_arc(center, radius, from, to, 24, color, width, true)
	for end in [from, to]:
		draw_circle(center + Vector2.from_angle(end) * radius, width * 0.5, color, true, -1.0, true)
