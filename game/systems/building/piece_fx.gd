class_name PieceFx
## Il peso dei pezzi della casa (docs/gameplay.md → «Il peso dei pezzi»): posati scendono e si assestano fra la polvere, smantellati si disfano in
## schegge. Solo aspetto: collisione, caselle e salvataggio sono già a posto quando si chiama.

const DROP := 0.3                      ## metri da cui scende
const FALL := 0.11
const DUST := Color(0.6, 0.53, 0.44, 0.8)
const SPLINTER := Color(0.62, 0.47, 0.31)
const STONE := Color(0.5, 0.49, 0.46)


## Appena messo in `area` (BasePlot.footprint): scende di colpo, un sobbalzo e la polvere che scappa dai bordi.
static func land(piece: Node3D, area: Rect2) -> void:
	for part in piece.get_children():
		if not part is Node3D or part is CollisionShape3D or part is CollisionObject3D:
			continue
		var y: float = part.position.y
		part.position.y = y + DROP
		var tween: Tween = part.create_tween()
		tween.tween_property(part, ^"position:y", y, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(part, ^"position:y", y + 0.03, 0.045).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(part, ^"position:y", y, 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	piece.get_tree().create_timer(FALL).timeout.connect(_dust.bind(area, piece.global_position.y, 16))


## Tolto da `area`: schegge di legno o di pietra da metà altezza, e la polvere che si sposta.
static func crumble(map: Node, area: Rect2, y: float, tall: float, stone: bool) -> void:
	var middle := area.get_center()
	Burst.spawn(map, Vector3(middle.x, y + maxf(tall * 0.45, 0.15), middle.y), {count = 20, color = STONE if stone else SPLINTER, size = 0.11, speed = 2.6,
			seconds = 0.7, fall = -8.0, radius = maxf(minf(area.size.x, area.size.y), 0.9) * 0.5, drag = 0.6})
	_dust(area, y, 12)


## `many` sbuffi lungo il bordo di `area`, verso fuori.
static func _dust(area: Rect2, y: float, many: int) -> void:
	for i in many:
		var along := (i + Flurry.dice.randf()) / many * (area.size.x + area.size.y)   # mezzo giro: l'altro mezzo è lo stesso dal lato opposto
		var side := along > area.size.x
		var at := Vector2(0.0, along - area.size.x) if side else Vector2(along, 0.0)
		var out := Vector2.LEFT if side else Vector2.UP
		if i % 2:
			at = area.size - at
			out = -out
		at += area.position
		Flurry.puff(Vector3(at.x, y + 0.1, at.y), 2, {color = DUST, ahead = Vector3(out.x, 0.0, out.y) * 1.4, speed = 0.6, lift = 0.5, size = 0.42, life = 0.9,
				fall = 0.5, drag = 2.0, spread = 0.12, bits = 0.25})
