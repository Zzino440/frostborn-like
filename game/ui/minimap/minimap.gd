class_name Minimap
extends Control
## Minimappa dell'HUD (docs/ui.md → «Minimappa», canvas «Minimappa – kit D»): tonda, centrata sul PG, allineata alla
## camera (su = avanti sullo schermo). Fondo = ripresa dall'alto del solo terreno fatta una volta all'ingresso nella
## mappa (SubViewport con camera ortografica, poi liberato); sopra la pianta della base e i segnalini (MapMarker).
## Si ridisegna REDRAW_HZ volte al secondo, mai una resa 3D in più a regime. Tocco = zoom vicino ↔ mappa intera.

const NEAR_M := 20.0              ## raggio a zoom vicino
const FAR_ICON_SCALE := 0.85
const ZOOM_TIME := 0.2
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
var _radius_m := NEAR_M
var _far := false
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
	if _far:
		_radius_m = _map_half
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


## Tocco (o clic) = zoom vicino ↔ mappa intera.
func _gui_input(event: InputEvent) -> void:
	var touch: bool = event is InputEventScreenTouch and event.pressed
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION
	if not (touch or click):
		return
	accept_event()
	_far = not _far
	if _zoom:
		_zoom.kill()
	_zoom = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom.tween_property(self, ^"_radius_m", _map_half if _far else NEAR_M, ZOOM_TIME)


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
	image.adjust_bcs(0.8, 0.9, 0.55)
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


## Da metri relativi al PG (dx, dz) a pixel: su = avanti della camera, scala del raggio attuale.
func _world_to_screen() -> Transform2D:
	var cam := get_viewport().get_camera_3d()
	var basis := cam.global_basis if cam else Basis()
	var right := Vector2(basis.x.x, basis.x.z).normalized()
	var back := Vector2(basis.z.x, basis.z.z).normalized()   # verso la camera = giù
	var k := (size.x * 0.5 - 2.0) / _radius_m
	return Transform2D(Vector2(right.x, back.x) * k, Vector2(right.y, back.y) * k, size * 0.5)


func _draw_content() -> void:
	var xf := get_viewport().get_final_transform() * _mask.get_global_transform_with_canvas()
	_content.material.set_shader_parameter(&"center", xf * (size * 0.5))
	_content.material.set_shader_parameter(&"radius", (size.x * 0.5 - 2.0) * xf.get_scale().x)
	_content.draw_rect(Rect2(Vector2.ZERO, size), BG)
	if not _player or not is_instance_valid(_player):
		return
	var p := Vector2(_player.global_position.x, _player.global_position.z)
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
	_content.draw_set_transform(size * 0.5, dir.angle() + PI * 0.5)
	_content.draw_texture_rect(YOU, Rect2(Vector2.ONE * -YOU_PX * 0.5, Vector2.ONE * YOU_PX), false)
	_content.draw_set_transform_matrix(Transform2D.IDENTITY)


## Oltre l'uscita della mappa: scuro, come la nebbia. `o` = centro della mappa relativo al PG.
func _draw_fog(o: Vector2) -> void:
	var h := _map_half
	var far := h + 200.0
	var dark := Color(EDGE, 0.7)
	_content.draw_rect(Rect2(o.x - far, o.y - far, far * 2.0, far - h), dark)
	_content.draw_rect(Rect2(o.x - far, o.y + h, far * 2.0, far - h), dark)
	_content.draw_rect(Rect2(o.x - far, o.y - h, far - h, h * 2.0), dark)
	_content.draw_rect(Rect2(o.x + h, o.y - h, far - h, h * 2.0), dark)


## Segnalini dentro il cerchio, per strato (risorse sotto, nemici sopra).
func _draw_markers(p: Vector2, t: Transform2D) -> void:
	var center := size * 0.5
	var limit := size.x * 0.5
	var zoom_scale := lerpf(1.0, FAR_ICON_SCALE, inverse_lerp(NEAR_M, maxf(_map_half, NEAR_M + 0.01), _radius_m))
	var layers: Array[Array] = [[], [], [], []]
	for marker: MapMarker in get_tree().get_nodes_in_group(MapMarker.GROUP):
		if not marker.icon or not marker.is_visible_in_tree():
			continue
		var pos := t * (Vector2(marker.global_position.x, marker.global_position.z) - p)
		var s := marker.icon.size_px * zoom_scale
		if pos.distance_to(center) > limit + s * 0.5:
			if not marker.icon.always:
				continue
			pos = center + (pos - center).normalized() * (limit - s * 0.7)
		layers[clampi(marker.icon.layer, 0, 3)].append([marker.icon, pos, s])
	for layer in layers:
		for m: Array in layer:
			var icon: MapIconData = m[0]
			_content.draw_texture_rect(icon.icon, Rect2(m[1] - Vector2.ONE * m[2] * 0.5, Vector2.ONE * m[2]), false, icon.color)


func _draw_ring() -> void:
	var c := size * 0.5
	var r := size.x * 0.5
	_ring.draw_arc(c, r + 3.0, 0.0, TAU, 96, Color(0.0, 0.0, 0.0, 0.18), 6.0, true)    # ombra esterna morbida (kit E)
	_ring.draw_arc(c, r - 9.0, 0.0, TAU, 96, Color(0.0, 0.0, 0.0, 0.25), 14.0, true)   # ombra interna
	_ring.draw_arc(c, r - 1.25, 0.0, TAU, 96, BRONZE, 2.5, true)                         # unico filo bronzo dell'HUD
