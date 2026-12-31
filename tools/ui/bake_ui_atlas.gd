extends SceneTree
## Atlante unico di icone, segni della mappa e pezzi della HUD (art/style-guide.md → «Interfaccia»): una texture sola, così la
## scheda grafica disegna in un colpo tutto quello che sta di fila (docs/optimization.md → «HUD Intaglio»).
##
##     Godot_console.exe --headless --path . --script tools/ui/bake_ui_atlas.gd      poi --headless --import (con l'editor chiuso)
##
## Sorgenti in art/ui/: icons/ (a tratto, griglia 48), signs/ (mappa, griglia 24), kit/ (dischi, gemma, joystick: misure in pixel
## della UI), abilities/ (tools/ui/abilities/compose.py). Per cambiare un'icona si cambia il suo SVG e si rilancia.
## → assets/ui/kit/ui_icons_atlas.png e un AtlasTexture per icona: assets/ui/icons/ui_<nome>.tres, ui_ability_<nome>.tres,
##   ui_hud_<nome>.tres (con l'ombra già dentro, per stare dritta sul mondo), assets/ui/map/map_<nome>.tres, assets/ui/kit/kit_<nome>.tres

const ATLAS := "res://assets/ui/kit/ui_icons_atlas.png"
const WIDTH := 1280
const PAD := 4                    ## vuoto attorno a ogni pezzo: le mipmap non pescano dal vicino
const ICON_PX := 96               ## griglia 48 → 2 pixel per unità
const SIGN_PX := 56
const ABILITY_PX := 136           ## 88 px di disco × 1,5 del telefono, più un filo
const KIT_SCALE := 1.5            ## un pixel della UI = 1,5 pixel sul telefono
const OVER_WORLD := ["saga", "hero", "gear", "bag", "craft", "chest", "house"]
const SHADE := Color(0.027, 0.047, 0.067)
const SHADE_PX := 12              ## quanto esce l'ombra attorno all'icona

var _cells: Array = []            ## [file .tres, immagine]


func _initialize() -> void:
	for file in _files("art/ui/icons", "svg"):
		var image := _svg("art/ui/icons/%s.svg" % file, ICON_PX / 48.0)
		_cells.append(["assets/ui/icons/ui_%s.tres" % file, image])
		if file in OVER_WORLD:
			_cells.append(["assets/ui/icons/ui_hud_%s.tres" % file, _shaded(image)])
	for file in _files("art/ui/signs", "svg"):
		_cells.append(["assets/ui/map/map_%s.tres" % file, _svg("art/ui/signs/%s.svg" % file, SIGN_PX / 28.0)])
	for file in _files("art/ui/kit", "svg"):
		_cells.append(["assets/ui/kit/kit_%s.tres" % file, _svg("art/ui/kit/%s.svg" % file, KIT_SCALE)])
	for file in _files("art/ui/abilities", "png"):
		var image := Image.load_from_file(ProjectSettings.globalize_path("res://art/ui/abilities/%s.png" % file))
		image.convert(Image.FORMAT_RGBA8)
		image.premultiply_alpha()
		image.resize(ABILITY_PX, ABILITY_PX, Image.INTERPOLATE_LANCZOS)
		_cells.append(["assets/ui/icons/ui_ability_%s.tres" % file, _straight(image)])
	_pack()
	quit()


func _files(dir: String, ext: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at("res://" + dir):
		if file.get_extension() == ext:
			out.append(file.get_basename())
	return out


func _svg(path: String, scale: float) -> Image:
	var image := Image.new()
	if image.load_svg_from_string(FileAccess.get_file_as_string("res://" + path), scale) != OK:
		push_error("SVG illeggibile: " + path)
	image.convert(Image.FORMAT_RGBA8)
	return image


## Il contrario di premultiply_alpha.
func _straight(image: Image) -> Image:
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.0:
				image.set_pixel(x, y, Color(minf(c.r / c.a, 1.0), minf(c.g / c.a, 1.0), minf(c.b / c.a, 1.0), c.a))
	return image


## L'icona con la sua ombra morbida sotto: si legge sulla neve e sul bosco senza riquadro.
func _shaded(icon: Image) -> Image:
	var size := icon.get_width() + SHADE_PX * 2
	var dark := Image.create(icon.get_width(), icon.get_height(), false, Image.FORMAT_RGBA8)
	for y in icon.get_height():
		for x in icon.get_width():
			dark.set_pixel(x, y, Color(SHADE, minf(icon.get_pixel(x, y).a * 4.0, 1.0) * 0.075))
	var out := Image.create(size, size, false, Image.FORMAT_RGBA8)
	out.fill(Color(SHADE, 0.0))
	var all := Rect2i(Vector2i.ZERO, icon.get_size())
	for r in [2.0, 5.0, 9.0]:
		for k in 10:
			out.blend_rect(dark, all, Vector2i((Vector2.ONE * SHADE_PX + Vector2.from_angle(TAU * k / 10.0 + r) * r + Vector2(0, 1.5)).round()))
	out.blend_rect(icon, all, Vector2i.ONE * SHADE_PX)
	return out


## Scaffali: i pezzi più alti prima, da sinistra a destra.
func _pack() -> void:
	_cells.sort_custom(func(a: Array, b: Array) -> bool:
		return a[1].get_height() > b[1].get_height() if a[1].get_height() != b[1].get_height() else a[0] < b[0])
	var at := Vector2i(PAD, PAD)
	var row := 0
	var rects: Array[Rect2i] = []
	for cell: Array in _cells:
		var size: Vector2i = cell[1].get_size()
		if at.x + size.x + PAD > WIDTH:
			at = Vector2i(PAD, at.y + row + PAD)
			row = 0
		rects.append(Rect2i(at, size))
		at.x += size.x + PAD
		row = maxi(row, size.y)
	var atlas := Image.create(WIDTH, ceili((at.y + row + PAD) / 4.0) * 4, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(1, 1, 1, 0))
	var uid := _uid(ATLAS + ".import")
	for i in _cells.size():
		atlas.blit_rect(_cells[i][1], Rect2i(Vector2i.ZERO, rects[i].size), rects[i].position)
		_write("res://" + _cells[i][0], rects[i], uid)
	atlas.save_png(ProjectSettings.globalize_path(ATLAS))
	print("ATLAS ok: %d pezzi, %s" % [_cells.size(), atlas.get_size()])


func _write(path: String, rect: Rect2i, atlas_uid: String) -> void:
	var uid := _uid(path)
	if uid == "":
		uid = ResourceUID.id_to_text(ResourceUID.create_id())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('[gd_resource type="AtlasTexture" format=3 uid="%s"]\n\n[ext_resource type="Texture2D"%s path="%s" id="1"]\n\n[resource]\natlas = ExtResource("1")\nregion = Rect2(%d, %d, %d, %d)\n'
			% [uid, ' uid="%s"' % atlas_uid if atlas_uid else "", ATLAS, rect.position.x, rect.position.y, rect.size.x, rect.size.y])


## L'uid già scritto nel file: chi lo usa non perde il collegamento quando si rifà l'atlante.
func _uid(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var found := RegEx.create_from_string('uid="(uid://\\w+)"').search(FileAccess.get_file_as_string(path))
	return found.get_string(1) if found else ""
