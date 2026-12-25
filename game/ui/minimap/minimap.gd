class_name Minimap
extends Control
## Minimappa dell'HUD (docs/ui.md → «Minimappa», canvas «Minimappa – kit D»): tonda, centrata sul PG, allineata alla
## camera (su = avanti sullo schermo). Fondo = ripresa dall'alto del solo terreno fatta una volta all'ingresso nella
## mappa (SubViewport con camera ortografica, poi liberato); sopra la pianta della base e i segnalini: i MapMarker e tutto
## quello che si apre o si usa (LootContainer.GROUP, `LootContainer.map_icon`).
## Si ridisegna REDRAW_HZ volte al secondo, mai una resa 3D in più a regime. Tocco = mappa grande: tutto il luogo, ferma.

signal enlarged(on: bool)         ## la mappa grande copre i pulsanti lì attorno: l'HUD li nasconde

const NEAR_M := 20.0              ## raggio a zoom vicino
const SMALL_PX := 156.0
const BIG_PX := 276.0             ## lato della mappa grande: sotto ci sono le mosse, a sinistra il pulsante dell'Eroe
const BIG_ICONS := 1.25
const WHOLE := 1.3                ## la mappa grande arriva a `_map_half` per questo: dentro anche gli angoli, o quasi
const ZOOM_TIME := 0.2
const GROUND_LIGHT := 0.24        ## luminosità media del terreno, uguale in ogni terra: neve e bosco fitto si leggono allo stesso modo
const USE := preload("res://data/map_icons/map_icon_use.tres")
const REDRAW_HZ := 15.0
const BAKE_PX := 512
const BAKE_MARGIN := 4.0          ## metri ripresi oltre l'uscita della mappa (dentro la nebbia)
const YOU := preload("res://assets/ui/map/map_you.svg")
const MASK_SHADER := preload("res://game/ui/minimap/minimap_mask.gdshader")
const YOU_PX := 18.0
const UNDERGROUND_FAR := 45.0     ## tumuli: raggio a zoom lontano
const BG := Color("1c242b")
const EDGE := Color("07090b")
const BRONZE := Color("c9ab74")
const FLOOR := Color("a08d6c")
const WALL := Color("ece4d2")
const WALL_M := 0.4               ## spessore dei muri in pianta
const DOOR_M := 0.8               ## varco della porta

var _player: Node3D
var _ground: Texture2D
var _ground_rect := Rect2()       ## metri, piano XZ
var _map_half := 32.0             ## dove si esce dalla mappa (MapEdge.exit_at): oltre è nebbia
var _map_center := Vector2.ZERO
var _far := false
var _wide := 0.0                  ## 0 = vicino, centrata sul PG; 1 = mappa grande, centrata sul luogo
var _zoom: Tween
var _plot: BasePlot
var _barrow: Node3D               ## sotto terra: niente ripresa né nebbia, la pianta delle stanze viste (Barrow: a nominarlo la base se ne caricherebbe i modelli)
var _floors: Array[Rect2] = []
var _walls := PackedVector2Array()   ## coppie di punti (x, z)

@onready var _mask: Control = $Mask
@onready var _content: Control = $Mask/Content
@onready var _ring: Control = $Ring


func _ready() -> void:
	var mat := ShaderMaterial.new()   # ritaglio tondo (minimap_mask.gdshader), centro e raggio aggiornati a ogni disegno
	mat.shader = MASK_SHADER
	_content.material = mat
	_content.draw.connect(_draw_content)
	_ring.draw.connect(_draw_ring)
	var timer := Timer.new()
	timer.wait_time = 1.0 / REDRAW_HZ
	timer.autostart = true
	timer.timeout.connect(_content.queue_redraw)
	add_child(timer)


func bind(player: Node3D) -> void:
	_player = player


## Nuova mappa: rifà il fondo e rilegge la base (se c'è).
func show_map(map: GameMap) -> void:
	var edge := map.get_node_or_null(^"MapEdge")
	_barrow = null if map.terrain else map
	_map_half = edge.exit_at if edge else UNDERGROUND_FAR if _barrow else 32.0
	_map_center = Vector2(map.global_position.x, map.global_position.z)
	if _plot and is_instance_valid(_plot):
		_plot.changed.disconnect(_read_plot)
	var plots := map.find_children("*", "BasePlot", true, false)
	_plot = plots[0] if plots else null
	if _plot:
		_plot.changed.connect(_read_plot)
	_read_plot()
	_ground = null
	if _barrow:
		if not _barrow.plan_changed.is_connected(_read_barrow):   # una cripta si può riaprire: è sempre la stessa
			_barrow.plan_changed.connect(_read_barrow)
		_read_barrow()
	else:
		_bake(map)


func _read_barrow() -> void:
	_floors = _barrow.floor_plan()


## Si tocca il cerchio, non il quadrato che lo contiene: agli angoli della mappa grande ci sono altri pulsanti.
func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) < size.x * 0.5


## Tocco (o clic) = vicino ↔ mappa grande.
func _gui_input(event: InputEvent) -> void:
	var touch: bool = event is InputEventScreenTouch and event.pressed
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION
	if not (touch or click):
		return
	accept_event()
	enlarge(not _far)


func enlarge(on: bool) -> void:
	if on == _far:
		return
	_far = on
	enlarged.emit(on)
	if _zoom:
		_zoom.kill()
	_zoom = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom.tween_method(_widen, _wide, 1.0 if on else 0.0, ZOOM_TIME)


## Cresce verso sinistra e verso il basso: l'angolo in alto a destra resta dov'è.
func _widen(wide: float) -> void:
	_wide = wide
	var px := lerpf(SMALL_PX, BIG_PX, wide)
	offset_left = offset_right - px
	offset_bottom = offset_top + px


func radius_m() -> float:
	return lerpf(NEAR_M, UNDERGROUND_FAR if _barrow else _map_half * WHOLE, _wide)


## Il punto del mondo al centro del cerchio: il PG, o il luogo intero sulla mappa grande (sotto terra sempre il PG).
func _view(hero: Vector2) -> Vector2:
	return hero if _barrow else hero.lerp(_map_center, _wide)


## Ripresa dall'alto del terreno: una resa, poi colori smorzati. In headless non c'è immagine: resta il fondo piatto.
## Per due fotogrammi (sotto la schermata di caricamento) si vedono solo terreno e luce: alberi, rocce, nebbia ai bordi,
## costruzioni e PG spenti. (Il layer di Terrain3D cambiato a gioco avviato non arriva alle sue mesh: provato.)
func _bake(map: GameMap) -> void:
	var half := _map_half + BAKE_MARGIN
	var center := map.global_position
	var hidden: Array[Node3D] = []
	for node in map.get_children() + [_player]:
		if node is Node3D and node != map.terrain and node.name != &"Ambience" and node.visible:
			node.visible = false
			hidden.append(node)
	var vp := SubViewport.new()
	vp.size = Vector2i(BAKE_PX, BAKE_PX)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = half * 2.0
	cam.near = 1.0
	cam.far = 500.0
	cam.position = Vector3(center.x, 200.0, center.z)
	cam.rotation = Vector3(-PI * 0.5, 0.0, 0.0)   # guarda giù: in alto nell'immagine c'è -Z, a destra +X
	var env := Environment.new()                  # niente nebbia di profondità della mappa: da 200 m sarebbe tutto grigio
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.75)
	cam.environment = env
	vp.add_child(cam)
	map.add_child(vp)                             # stesso mondo 3D della mappa
	cam.current = true
	var ambience := map.get_node_or_null(^"Ambience")
	if ambience:
		ambience.show_plain(true)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(ambience):
		ambience.show_plain(false)
	for node in hidden:
		if is_instance_valid(node):
			node.visible = true
	if not is_instance_valid(vp):
		return
	var image := vp.get_texture().get_image()
	vp.queue_free()
	if image == null or image.is_empty():
		return
	var small := image.duplicate() as Image
	small.resize(8, 8, Image.INTERPOLATE_TRILINEAR)
	var light := 0.0
	for i in 64:
		light += small.get_pixel(i % 8, i / 8).get_luminance() / 64.0
	image.adjust_bcs(clampf(GROUND_LIGHT / maxf(light, 0.01), 0.3, 3.0), 1.0, 0.6)
	_ground = ImageTexture.create_from_image(image)
	_ground_rect = Rect2(center.x - half, center.z - half, half * 2.0, half * 2.0)


## Pavimenti e muri della base in metri (piano XZ), ogni volta che si costruisce o si smantella.
func _read_plot() -> void:
	_floors.clear()
	_walls.clear()
	if not _plot or not is_instance_valid(_plot):
		return
	var c := _plot.corner()
	var cell := BasePlot.CELL
	for f: Vector2i in _plot.floors:
		_floors.append(Rect2(c.x + f.x * cell, c.z + f.y * cell, cell, cell))
	for w: Vector3i in _plot.walls:
		var a := Vector2(c.x + w.x * cell, c.z + w.y * cell)
		var b := a + (Vector2(cell, 0.0) if w.z == BasePlot.EDGE_N else Vector2(0.0, cell))
		var piece: Node3D = _plot.walls[w]
		if is_instance_valid(piece) and piece.scene_file_path.contains("door"):
			var mid := (a + b) * 0.5
			var gap := (b - a).normalized() * DOOR_M * 0.5
			_walls.append_array([a, mid - gap, mid + gap, b])
		else:
			_walls.append_array([a, b])


## Da metri relativi al centro della vista (dx, dz) a pixel: su = avanti della camera, scala del raggio attuale.
func _world_to_screen() -> Transform2D:
	var cam := get_viewport().get_camera_3d()
	var basis := cam.global_basis if cam else Basis()
	var right := Vector2(basis.x.x, basis.x.z).normalized()
	var back := Vector2(basis.z.x, basis.z.z).normalized()   # verso la camera = giù
	var k := (size.x * 0.5 - 2.0) / radius_m()
	return Transform2D(Vector2(right.x, back.x) * k, Vector2(right.y, back.y) * k, size * 0.5)


func _draw_content() -> void:
	var xf := get_viewport().get_final_transform() * _mask.get_global_transform_with_canvas()
	_content.material.set_shader_parameter(&"center", xf * (size * 0.5))
	_content.material.set_shader_parameter(&"radius", (size.x * 0.5 - 2.0) * xf.get_scale().x)
	_content.draw_rect(Rect2(Vector2.ZERO, size), BG)
	if not _player or not is_instance_valid(_player):
		return
	var hero := Vector2(_player.global_position.x, _player.global_position.z)
	var p := _view(hero)
	var t := _world_to_screen()
	_content.draw_set_transform_matrix(t)
	if _ground:
		_content.draw_texture_rect(_ground, Rect2(_ground_rect.position - p, _ground_rect.size), false)
	if not _barrow:
		_draw_fog(-p)
	for f in _floors:
		_content.draw_rect(Rect2(f.position - p, f.size), FLOOR)
	for i in range(0, _walls.size(), 2):
		_content.draw_line(_walls[i] - p, _walls[i + 1] - p, WALL, WALL_M)
	_content.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_markers(p, t)
	var face := (_player.get_node(^"Visual") as Node3D).global_basis.z * -1.0 if _player.has_node(^"Visual") else Vector3.FORWARD
	var dir := t.basis_xform(Vector2(face.x, face.z))
	_content.draw_set_transform(t * (hero - p), dir.angle() + PI * 0.5)
	_content.draw_texture_rect(YOU, Rect2(Vector2.ONE * -YOU_PX * 0.5, Vector2.ONE * YOU_PX), false)
	_content.draw_set_transform_matrix(Transform2D.IDENTITY)


## Oltre l'uscita della mappa: scuro, come la nebbia. `o` = centro della mappa relativo al centro della vista. Mask ritaglia
## (`clip_contents`): senza, questi rettangoli coprivano quasi tutto lo schermo, invisibili ma pagati (0,7 ms sul telefono).
func _draw_fog(o: Vector2) -> void:
	var h := _map_half
	var far := h + 200.0
	var dark := Color(EDGE, 0.7)
	_content.draw_rect(Rect2(o.x - far, o.y - far, far * 2.0, far - h), dark)
	_content.draw_rect(Rect2(o.x - far, o.y + h, far * 2.0, far - h), dark)
	_content.draw_rect(Rect2(o.x - far, o.y - h, far - h, h * 2.0), dark)
	_content.draw_rect(Rect2(o.x + h, o.y - h, far - h, h * 2.0), dark)


## Segnalini dentro il cerchio, per strato (risorse sotto, nemici sopra) e, nello strato, raggruppati per icona: la stessa
## texture di fila si disegna in una volta sola.
func _draw_markers(p: Vector2, t: Transform2D) -> void:
	var grow := lerpf(1.0, BIG_ICONS, _wide)
	var layers: Array[Dictionary] = [{}, {}, {}, {}]
	for marker: MapMarker in get_tree().get_nodes_in_group(MapMarker.GROUP):
		if marker.icon:
			_place(layers, marker, marker.icon, grow * marker.grow, p, t, marker.alert)
	for body: Node3D in get_tree().get_nodes_in_group(LootContainer.GROUP):   # stazioni, bauli di casa, gente, porte, leve…
		if not body.has_node(^"MapMarker"):
			var loot := LootContainer.of(body)
			if loot and loot.on_map:
				_place(layers, body, loot.map_icon if loot.map_icon else USE, grow, p, t, false)
	for layer in layers:
		for icon: MapIconData in layer:
			for rect: Rect2 in layer[icon]:
				_content.draw_texture_rect(icon.icon, rect, false, icon.color)


func _place(layers: Array[Dictionary], what: Node3D, icon: MapIconData, grow: float, p: Vector2, t: Transform2D, alert: bool) -> void:
	var at := what.global_position
	var pos := t * (Vector2(at.x, at.z) - p)
	var center := size * 0.5
	var limit := size.x * 0.5
	var s := icon.size_px * grow
	var out := pos.distance_to(center) > limit + s * 0.5
	if (out and not icon.always) or not what.is_visible_in_tree():
		return
	if out:
		pos = center + (pos - center).normalized() * (limit - s * 0.7)
	if alert:
		_content.draw_circle(pos, s * 0.8, Color(icon.color, 0.4))
	var layer: Dictionary = layers[clampi(icon.layer, 0, 3)]
	if not layer.has(icon):
		layer[icon] = []
	layer[icon].append(Rect2(pos - Vector2.ONE * s * 0.5, Vector2.ONE * s))


func _draw_ring() -> void:
	var c := size * 0.5
	var r := size.x * 0.5
	_ring.draw_arc(c, r + 3.0, 0.0, TAU, 96, Color(0.0, 0.0, 0.0, 0.18), 6.0, true)    # ombra esterna morbida (kit E)
	_ring.draw_arc(c, r - 9.0, 0.0, TAU, 96, Color(0.0, 0.0, 0.0, 0.25), 14.0, true)   # ombra interna
	_ring.draw_arc(c, r - 1.25, 0.0, TAU, 96, BRONZE, 2.5, true)                         # unico filo bronzo dell'HUD
