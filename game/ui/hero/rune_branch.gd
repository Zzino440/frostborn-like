class_name RuneBranch
extends HBoxContainer
## Una famiglia di otto rune in fila, unite da un filo che si accende fino all'ultima incisa: appena incisa una runa la luce ci
## corre dentro e la raggiunge.

const OFF := Color(1.0, 1.0, 1.0, 0.12)
const RUN := 0.32                      ## secondi della corsa
const GLOW := preload("res://assets/ui/kit/kit_glow.tres")

var cells: Array[RuneCell] = []
var _ink := Ink.new()
var _run_to := -1                      ## cella che la luce sta raggiungendo (-1 = nessuna)
var _run := 1.0:                       ## a che punto è, 0–1
	set(value):
		_run = value
		queue_redraw()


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


## La luce parte dalla runa prima e accende quella appena incisa (la prima della fila si accende e basta).
func light_up(rune: RuneData) -> void:
	_run_to = cells.find_custom(func(cell: RuneCell) -> bool: return cell.rune == rune)
	var tween := create_tween()
	if _run_to > 0:
		tween.tween_property(self, ^"_run", 1.0, RUN).from(0.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(cells[_run_to].flash)


func _draw() -> void:
	for i in cells.size() - 1:
		var from := Vector2(cells[i].get_rect().end.x, cells[i].get_rect().get_center().y)
		var to := Vector2(cells[i + 1].position.x, from.y)
		var share := 0.0 if not Progress.has(cells[i + 1].rune.id) else _run if i + 1 == _run_to else 1.0
		var tip := from.lerp(to, share)
		_ink.line(from, to, 3.0, OFF)
		if share > 0.0:
			_ink.line(from, tip, 3.0, Color(Ink.ICE, 0.8))
		if share > 0.0 and share < 1.0:
			_ink.picture(GLOW, Rect2(tip, Vector2.ZERO).grow(18.0), Ink.ICE)
			_ink.gem(tip, 5.0, Color.WHITE)
	_ink.draw(self)
