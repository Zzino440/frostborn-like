class_name Ink
extends RefCounted
## Archi, righe, losanghe e figure dell'atlante raccolti e disegnati in un colpo solo: ogni pezzo dell'HUD costa una chiamata di
## disegno, quanti che siano i suoi tratti (un `draw_arc` ne costa fino a tre, uno StyleBoxFlat due: docs/optimization.md →
## «HUD Intaglio»). Uso, dentro `_draw`: `_ink.arc(…)`, `_ink.bar(…)`, poi `_ink.draw(self)`, che svuota e si riparte.
## Gli archi si danno in giri: 0 in alto, 0,25 a destra, in senso orario.
## `write` scrive sul mondo: l'ombra attorno alle lettere usa la stessa texture delle lettere, il contorno di Godot un'altra.

const SOFT := 0.8        ## punti in cui il bordo sfuma
const SAG := 0.2         ## quanti punti la corda di un arco può stare dentro la curva: decide in quanti pezzi è fatto
const ICE := Color("8fd6f2")                       ## quello che conta adesso: si può fare, c'è, sale; e la Fama
const TEXT := Color("f3f5f6")
const DIM := Color("cfd8de")
const FAINT := Color("a9b6bf")                     ## quello che non si può ancora
const EMBER := Color("f0b06a")                     ## il fuoco e basta: acceso, riposo, giuramenti
const SHORT := Color("ec8069")                     ## manca, non basta, è finito (come MissingLabel)
const NIGHT := Color(0.027, 0.047, 0.067)          ## ombre e fondi scuri sul mondo
const SHADE := Color(0.02, 0.04, 0.055, 0.4)
const BACK := Color(0.027, 0.047, 0.063, 0.62)      ## il fondo di una linea che si consuma
const LIFE: Array[Color] = [Color("a8382d"), Color("d8543f"), Color("f0795c")]
const LOST := Color(1.0, 0.91, 0.84, 0.8)
const SHADES: Array[Vector2] = [Vector2(-1.2, 0.2), Vector2(1.2, 0.2), Vector2(0.0, -0.8), Vector2(0.0, 1.6)]
const WHITE := preload("res://assets/ui/kit/kit_white.tres")

static var _blank := Vector2(-1, -1)               ## un punto bianco dell'atlante: il colore pieno
static var _spots := {}                            ## texture → dove sta nell'atlante (quattro angoli)

var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _indices := PackedInt32Array()


func arc(center: Vector2, radius: float, width: float, from: float, to: float, color: Color) -> void:
	if to <= from:
		return
	var steps := maxi(ceili((to - from) * TAU / sqrt(8.0 * SAG / radius)), 2)
	var clear := Color(color, 0.0)
	var radii := [radius + width / 2.0 + SOFT, radius + width / 2.0, radius - width / 2.0, radius - width / 2.0 - SOFT]
	for i in steps + 1:
		var angle := lerpf(from, to, float(i) / steps) * TAU
		var way := Vector2(sin(angle), -cos(angle))
		var at := _points.size()
		for k in 4:
			_add(center + way * radii[k], color if k == 1 or k == 2 else clear)
		if i > 0:
			for k in 3:
				_indices.append_array([at - 4 + k, at + k, at + k + 1, at - 4 + k, at + k + 1, at - 3 + k])


## Riga inclinata: `slant` = quanti punti il lato alto sta più a destra di quello basso. Sfuma da `left` a `right`.
func bar(rect: Rect2, slant: float, left: Color, right := left) -> void:
	if rect.size.x <= 0.0:
		return
	var a := rect.position
	var b := rect.end
	shape([Vector2(a.x + slant, a.y), Vector2(b.x + slant, a.y), b, Vector2(a.x, b.y)], [left, right, right, left])


## Linea della vita: il fondo, quello che si è appena perso (`ghost`), quello che resta (`share`) che si accende verso la punta.
func life(rect: Rect2, slant: float, share: float, ghost := 0.0, colors := LIFE) -> void:
	var full := rect.size.x * share
	bar(rect, slant, BACK)
	if ghost > share:
		bar(Rect2(rect.position + Vector2(full, 0.0), Vector2(rect.size.x * (ghost - share), rect.size.y)), slant, LOST)
	bar(Rect2(rect.position, Vector2(full * 0.8, rect.size.y)), slant, colors[0], colors[1])
	bar(Rect2(rect.position + Vector2(full * 0.8, 0.0), Vector2(full * 0.2, rect.size.y)), slant, colors[1], colors[2])
	bar(Rect2(rect.position + Vector2(slant * 0.9, 0.0), Vector2(full, 1.0)), 0.0, Color(1.0, 1.0, 1.0, 0.3))


## Losanga: il segno del kit.
func gem(center: Vector2, half: float, color: Color) -> void:
	shape([center + Vector2(0, -half), center + Vector2(half, 0), center + Vector2(0, half), center + Vector2(-half, 0)], [color, color, color, color])


## Linea spezzata dritta, spessa `width`.
func line(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var side := (to - from).normalized().orthogonal() * width / 2.0
	shape([from + side, to + side, to - side, from - side], [color, color, color, color])


## Punta sul bordo dello schermo verso qualcosa che non si vede: due ali strette, con la loro ombra.
func arrow(at: Vector2, way: Vector2, color: Color) -> void:
	var side := way.orthogonal()
	for part: Array in [[2.5, Color(NIGHT, 0.7 * color.a)], [0.0, color]]:
		var grow: float = part[0]
		var tip := at + way * (20.0 + grow * 1.6)
		for wing: Vector2 in [side, -side]:
			var points: Array[Vector2] = [tip, at - way * (14.0 + grow) + wing * (28.0 + grow * 1.4), at + way * (4.0 - grow * 1.6)]
			shape(points if wing == side else ([points[0], points[2], points[1]] as Array[Vector2]), [part[1], part[1], part[1]])


## Forma convessa, in senso orario, un colore per vertice.
func shape(points: Array[Vector2], colors: Array[Color]) -> void:
	var at := _points.size()
	var n := points.size()
	for i in n:
		var before := (points[i] - points[i - 1]).normalized()
		var after := (points[(i + 1) % n] - points[i]).normalized()
		var out := Vector2(before.y, -before.x) + Vector2(after.y, -after.x)   # fuori, a metà fra i due lati
		_add(points[i], colors[i])
		_add(points[i] + out / maxf(out.length_squared() / 2.0, 0.5) * SOFT, Color(colors[i], 0.0))
	for i in n:
		var a := at + i * 2
		var b := at + ((i + 1) % n) * 2
		if i > 1:
			_indices.append_array([at, a - 2, a])
		_indices.append_array([a, a + 1, b + 1, a, b + 1, b])


## Un'icona o un pezzo del kit (un AtlasTexture dell'atlante delle icone), nello stesso disegno di archi e righe; `angle` la gira
## attorno al centro.
func picture(texture: Texture2D, rect: Rect2, color := Color.WHITE, angle := 0.0) -> void:
	if not _spots.has(texture):
		var piece := texture as AtlasTexture
		var all := piece.atlas.get_size()
		var from := piece.region.position / all
		var to := piece.region.end / all
		_spots[texture] = PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])
	var at := _points.size()
	var center := rect.get_center()
	var right := Vector2(rect.size.x * 0.5, 0.0).rotated(angle)
	var down := Vector2(0.0, rect.size.y * 0.5).rotated(angle)
	_points.append_array([center - right - down, center + right - down, center + right + down, center - right + down])
	_colors.append_array([color, color, color, color])
	_uvs.append_array(_spots[texture])
	_indices.append_array([at, at + 1, at + 2, at, at + 2, at + 3])


## Se quella texture sta nell'atlante delle icone, e quindi può entrare in `picture` (le icone degli oggetti no).
static func has(texture: Texture2D) -> bool:
	return texture is AtlasTexture and (texture as AtlasTexture).atlas == WHITE.atlas


func _add(point: Vector2, color: Color) -> void:
	if _blank.x < 0.0:
		_blank = WHITE.region.get_center() / WHITE.atlas.get_size()
	_points.append(point)
	_colors.append(color)
	_uvs.append(_blank)


func draw(on: CanvasItem) -> void:
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _indices, _points, _colors, _uvs, PackedInt32Array(), PackedFloat32Array(), WHITE.atlas.get_rid())
	_points.clear()
	_colors.clear()
	_uvs.clear()
	_indices.clear()


## Scritta che si legge sulla neve come nel bosco. `at` = inizio della riga di base; con `width` si allinea in quella larghezza.
static func write(on: CanvasItem, font: Font, at: Vector2, text: String, size: int, color := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var shade := Color(SHADE, SHADE.a * color.a)
	for way in SHADES:
		on.draw_string(font, at + way, text, align, width, size, shade)
	on.draw_string(font, at, text, align, width, size, color)


## Come `write`, per un testo già impaginato (TextLine o TextParagraph); `at` è l'angolo in alto a sinistra.
static func lay(on: CanvasItem, text: RefCounted, at: Vector2, color := TEXT) -> void:
	var shade := Color(SHADE, SHADE.a * color.a)
	for way in SHADES:
		text.draw(on.get_canvas_item(), at + way, shade)
	text.draw(on.get_canvas_item(), at, color)
