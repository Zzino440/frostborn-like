class_name RuneBranch
extends HBoxContainer
## Una famiglia di otto rune in fila, unite da un filo che si accende fino all'ultima incisa.

const OFF := Color(1.0, 1.0, 1.0, 0.12)

var cells: Array[RuneCell] = []


func _init(aett: RuneData.Aett) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 8)
	for rune in Progress.runes():
		if rune.aett == aett:
			var cell := RuneCell.new(rune)
			cells.append(cell)
			add_child(cell)
	sort_children.connect(queue_redraw)


## `next` = la prossima da incidere (null = finita), `ready` = c'è una runa da spendere, `picked` = quella nella scheda.
func show_runes(next: RuneData, can_carve: bool, picked: RuneData) -> void:
	for cell in cells:
		var state := RuneCell.State.CARVED if Progress.has(cell.rune.id) else RuneCell.State.LATER
		if cell.rune == next:
			state = RuneCell.State.READY if can_carve else RuneCell.State.NEXT
		cell.show_state(state, cell.rune == picked)
	queue_redraw()


func _draw() -> void:
	for i in cells.size() - 1:
		var from := cells[i].get_rect()
		var to := cells[i + 1].get_rect()
		var lit := Progress.has(cells[i + 1].rune.id)
		draw_line(Vector2(from.end.x, from.get_center().y), Vector2(to.position.x, to.get_center().y),
				Color(RuneCell.ICE, 0.8) if lit else OFF, 3.0)
