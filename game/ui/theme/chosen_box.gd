@tool
class_name ChosenBox
extends StyleBox
## Il segno «scelto» del kit Intaglio, uguale ovunque: il riquadro di sempre, il bordo bianco e la losanga di ghiaccio a cavallo
## del bordo sotto. Nel tema: caselle, schede e scelte accese, slot rapido in mano (art/style-guide.md → «Interfaccia»).

const GEM := preload("res://assets/ui/kit/kit_gem.tres")

@export var base: StyleBox
@export var frame: StyleBox      ## sopra la base, dove il bordo non è già suo (caselle colorate dalla rarità)
@export var gem := 34.0          ## lato della losanga col suo alone


func _draw(to: RID, rect: Rect2) -> void:
	if base:
		base.draw(to, rect)
	if frame:
		frame.draw(to, rect)
	GEM.draw_rect(to, Rect2(rect.get_center().x - gem / 2.0, rect.end.y - gem / 2.0, gem, gem), false)
