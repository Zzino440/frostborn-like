class_name BuffChip
extends RefCounted
## Come si disegna un effetto a tempo, uguale nella fila sotto la vita (BuffStrip) e nella sua scheda (BuffCard): tondo scuro, segno
## e anello. Azzurro che si consuma = ti aiuta; rosso con la freccia in giù = ti danneggia; spento, con l'anello bianco che si riempie
## = si ricarica e adesso non protegge; anello azzurro pieno = pronto.

const SIDE := 40.0
const DISC := preload("res://assets/ui/kit/kit_chip.tres")
const DISC_SHARE := 1.3                ## il pezzo dell'atlante ha il margine per l'ombra
const WIDTH := 3.0
const TRACK := Color(1.0, 1.0, 1.0, 0.2)
const BAD := Color("ff6b52")
const BAD_TEXT := Color("ff9a86")
const GOOD_TEXT := Color("bfe4f4")
const WAIT_TEXT := Color("aeb9c1")


## Tondo, anello e segno nell'inchiostro di chi chiama. Falso = l'icona è di un oggetto o di una runa, e va disegnata dopo con `icon`.
static func ink(to: Ink, buff: PlayerStats.Buff, center: Vector2, side := SIDE) -> bool:
	to.picture(DISC, _box(center, side * DISC_SHARE))
	var radius := side * 0.5 + 0.5
	to.arc(center, radius, WIDTH, 0.0, 1.0, TRACK)
	var left := clampf(buff.time_left / maxf(buff.duration, 0.01), 0.0, 1.0)
	match buff.kind:
		PlayerStats.Kind.WAIT:
			to.arc(center, radius, WIDTH, 0.0, 1.0 - left, Color(1.0, 1.0, 1.0, 0.6))
		PlayerStats.Kind.READY:
			to.arc(center, radius, WIDTH, 0.0, 1.0, Ink.ICE)
		PlayerStats.Kind.BAD:
			to.arc(center, radius, WIDTH, 0.0, left, BAD)
		_:
			to.arc(center, radius, WIDTH, 0.0, left, Ink.ICE)
	var known := Ink.has(buff.icon)
	if known:
		to.picture(buff.icon, _box(center, side * 0.64), Color(1.0, 1.0, 1.0, 0.45 if buff.kind == PlayerStats.Kind.WAIT else 1.0))
	if buff.kind == PlayerStats.Kind.BAD:
		var at := center + Vector2(side * 0.21, side * 0.26)
		to.shape([at + Vector2(-7.0, -2.0), at + Vector2(7.0, -2.0), at + Vector2(0.0, 8.0)], [Ink.NIGHT, Ink.NIGHT, Ink.NIGHT])
		to.shape([at + Vector2(-5.0, -0.8), at + Vector2(5.0, -0.8), at + Vector2(0.0, 6.2)], [BAD, BAD, BAD])
	return known


## L'icona che non sta nell'atlante: il cibo che si è mangiato, il segno di una runa.
static func icon(on: CanvasItem, buff: PlayerStats.Buff, center: Vector2, side := SIDE) -> void:
	if buff.icon:
		on.draw_texture_rect(buff.icon, _box(center, side * (0.86 if buff.id == &"food" else 0.6)), false)


static func time(buff: PlayerStats.Buff, words := false) -> String:
	if buff.kind == PlayerStats.Kind.READY:
		return "pronto" if words else ""
	if buff.time_left > 90.0:
		return ("%d min" if words else "%d m") % ceili(buff.time_left / 60.0)
	return ("%d s" if words else "%d") % ceili(buff.time_left)


static func text_color(buff: PlayerStats.Buff) -> Color:
	return {PlayerStats.Kind.BAD: BAD_TEXT, PlayerStats.Kind.WAIT: WAIT_TEXT}.get(buff.kind, GOOD_TEXT)


static func _box(center: Vector2, side: float) -> Rect2:
	return Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)
