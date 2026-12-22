class_name RoomyButton
extends Button
## Pulsante basso (44–60 px) che si prende bene col pollice: si vede com'è, ma il tocco vale anche appena fuori dal bordo,
## finché l'area è di almeno TOUCH pixel per lato (docs/ui.md → «Comandi»).

const TOUCH := 64.0


func _has_point(point: Vector2) -> bool:
	var spill := (Vector2(TOUCH, TOUCH) - size).max(Vector2.ZERO) * 0.5
	return Rect2(-spill, size + spill * 2.0).has_point(point)
