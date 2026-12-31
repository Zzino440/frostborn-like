class_name Minimap
extends Control
## Minimappa dell'HUD (docs/ui.md → «Minimappa», canvas «Minimappa»): tonda, centrata sul PG, allineata alla
## camera (su = avanti sullo schermo). Fondo = ripresa dall'alto del solo terreno fatta una volta all'ingresso nella
## mappa (SubViewport con camera ortografica, poi liberato); sopra la pianta della base e i segni: i MapMarker e tutto
## quello che si apre o si usa (LootContainer.GROUP, `LootContainer.map_icon`).
## I segni che contano (dal piano STRONG in su) non finiscono sotto la freccia né uno sull'altro, e dove stanno loro alberi e raccolta si
## tolgono; al bordo sfumano. Si aggiorna REDRAW_HZ volte al secondo, in tre disegni: fondo, pianta, segni; chi c'è attorno lo
## cerca LOOK_HZ volte al secondo. Tocco = mappa grande: tutto il luogo, ferma, coi nomi dei posti.

signal enlarged(on: bool)         ## la mappa grande copre i pulsanti lì attorno: l'HUD li nasconde

const NEAR_M := 20.0              ## raggio a zoom vicino
const SMALL_PX := 156.0
const BIG_PX := 276.0             ## lato della mappa grande: sotto ci sono le mosse, a sinistra il pulsante dell'Eroe
const WHOLE := 1.3                ## la mappa grande arriva a `_map_half` per questo: dentro anche gli angoli, o quasi
const ZOOM_TIME := 0.2
const GROUND_LIGHT := 0.4         ## luminosità media del terreno, uguale in ogni terra: neve e bosco fitto si leggono allo stesso modo
const USE := preload("res://data/map_icons/map_icon_use.tres")
const REDRAW_HZ := 15.0
const LOOK_HZ := 2.0
const LOOK_PAST := 4.0            ## metri oltre il bordo in cui si tiene d'occhio chi può entrare fra uno sguardo e l'altro
const BAKE_PX := 512
const GROUND_PX := 256            ## poi rimpicciolita: i dettagli sporcano, si devono leggere le macchie
const BAKE_MARGIN := 4.0          ## metri ripresi oltre l'uscita della mappa (dentro la nebbia)
const YOU := preload("res://assets/ui/map/map_you.tres")
const YOU_PX := 22.0
const CONE := preload("res://assets/ui/kit/kit_map_cone.tres")
const CONE_PX := Vector2(76.0, 52.0)   ## dove guarda il PG: lato sulla minimappa e sulla grande
const DOT := preload("res://assets/ui/kit/kit_map_dot.tres")
const DOT_PX := 7.6
const GLOW := preload("res://assets/ui/kit/kit_glow.tres")
const NAME_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const NAME_SIZE := 17
const UNDERGROUND_FAR := 45.0     ## tumuli: raggio a zoom lontano
const BG := Color("141b21")       ## sfondo della ripresa
const FLOOR := Color("b39c74")
const WALL := Color("f5f3ec")
const WALL_M := 0.4               ## spessore dei muri in pianta
const DOOR_M := 0.8               ## varco della porta
const PLAN_PX := 4.0              ## punti per metro con cui si disegna la pianta; poi la muove e la ingrandisce la sua trasformazione
const STRONG := 3
const ROOM := 0.45                ## quanto dei due lati deve restare fra due segni che contano
const FADE := 8.0                 ## punti in cui un segno sfuma verso il bordo
const CELL := 7.0                 ## maglia con cui si trova chi sta sotto un segno che conta


## Una cosa da segnare: un MapMarker, o il corpo di un LootContainer.
class Sign extends RefCounted:
	var node: Node3D
	var loot: LootContainer
	var icon: MapIconData
	var at := Vector2.ZERO        ## sul disegno
	var px := 0.0
	var alert := false
	var fade := 1.0


var _player: Node3D
var _ground: Texture2D
var _map_half := 32.0             ## dove si esce dalla mappa (MapEdge.exit_at): oltre è nebbia
var _map_center := Vector2.ZERO
var _far := false
var _wide := 0.0                  ## 0 = vicino, centrata sul PG; 1 = mappa grande, centrata sul luogo
var _zoom: Tween
var _plot: BasePlot
var _barrow: Node3D               ## sotto terra: niente ripresa né nebbia, la pianta delle stanze viste (Barrow: a nominarlo la base se ne caricherebbe i modelli)
var _floors: Array[Rect2] = []
var _walls := PackedVector2Array()   ## coppie di punti (x, z)
var _weak: Array[Sign] = []       ## alberi, rocce, raccolta: non si muovono
var _others: Array[Sign] = []     ## minerali, luoghi, bottino, gente, nemici
var _look_in := 0.0
var _ink := Ink.new()

@onready var _back: ColorRect = $Ground
@onready var _plan: Node2D = $Plan
@onready var _signs: Control = $Signs


func _ready() -> void:
	_plan.draw.connect(_draw_plan)
	_signs.draw.connect(_draw_signs)
	var timer := Timer.new()
	timer.wait_time = 1.0 / REDRAW_HZ
	timer.autostart = true
	timer.timeout.connect(_update)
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
	_back.material.set_shader_parameter(&"has_ground", false)
	_back.material.set_shader_parameter(&"land", _map_half)
	if _barrow:
		if not _barrow.plan_changed.is_connected(_read_barrow):   # una cripta si può riaprire: è sempre la stessa
			_barrow.plan_changed.connect(_read_barrow)
		_read_barrow()
	else:
		_bake(map)


func _read_barrow() -> void:
	_floors = _barrow.floor_plan()
	_plan.queue_redraw()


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
	_update()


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
	image.resize(GROUND_PX, GROUND_PX, Image.INTERPOLATE_TRILINEAR)
	image.adjust_bcs(clampf(GROUND_LIGHT / maxf(light, 0.01), 0.3, 4.5), 1.05, 0.55)
	_ground = ImageTexture.create_from_image(image)
	_back.material.set_shader_parameter(&"ground", _ground)
	_back.material.set_shader_parameter(&"image", half)
	_back.material.set_shader_parameter(&"has_ground", true)


## Pavimenti e muri della base in metri (piano XZ), ogni volta che si costruisce o si smantella.
func _read_plot() -> void:
	_floors.clear()
	_walls.clear()
	_plan.queue_redraw()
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
	var k := size.x * 0.5 / radius_m()
	return Transform2D(Vector2(right.x, back.x) * k, Vector2(right.y, back.y) * k, size * 0.5)


func _hero() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _update() -> void:
	if not is_instance_valid(_player) or not is_visible_in_tree():
		return
	var t := _world_to_screen()
	var p := _view(_hero())
	var back := t.affine_inverse()
	_back.material.set_shader_parameter(&"turn", Transform2D(back.x * size.x * 0.5, back.y * size.x * 0.5, Vector2.ZERO))
	_back.material.set_shader_parameter(&"at", p - _map_center)
	_plan.transform = Transform2D(t.x / PLAN_PX, t.y / PLAN_PX, t * -p)
	_plan.material.set_shader_parameter(&"center", p * PLAN_PX)
	_plan.material.set_shader_parameter(&"radius", radius_m() * PLAN_PX)
	_look_in -= 1.0 / REDRAW_HZ
	if _look_in <= 0.0:
		_look_in = 1.0 / LOOK_HZ
		_look_around(p)
	_signs.queue_redraw()


## Pavimenti e muri, una volta ogni volta che cambiano.
func _draw_plan() -> void:
	for f in _floors:
		_ink.bar(Rect2(f.position * PLAN_PX, f.size * PLAN_PX), 0.0, FLOOR)
	for i in range(0, _walls.size(), 2):
		_ink.line(_walls[i] * PLAN_PX, _walls[i + 1] * PLAN_PX, WALL_M * PLAN_PX, WALL)
	_ink.draw(_plan)


## Chi c'è attorno, o resta sul bordo da qualunque distanza (`always`).
func _look_around(p: Vector2) -> void:
	_weak.clear()
	_others.clear()
	var reach := radius_m() + LOOK_PAST
	for marker: MapMarker in get_tree().get_nodes_in_group(MapMarker.GROUP):
		if marker.icon:
			_keep(marker, null, marker.icon, p, reach)
	for body: Node3D in get_tree().get_nodes_in_group(LootContainer.GROUP):   # stazioni, bauli di casa, gente, porte, leve…
		if not body.has_node(^"MapMarker"):
			var loot := LootContainer.of(body)
			if loot and loot.on_map:
				_keep(body, loot, loot.map_icon if loot.map_icon else USE, p, reach)


func _keep(node: Node3D, loot: LootContainer, icon: MapIconData, p: Vector2, reach: float) -> void:
	var at := node.global_position
	if not icon.always and Vector2(at.x, at.z).distance_squared_to(p) > reach * reach:
		return
	var sign := Sign.new()
	sign.node = node
	sign.loot = loot
	sign.icon = icon
	(_others if icon.layer > 1 or icon.always else _weak).append(sign)


## Dove cade adesso; falso = non si vede.
func _put(sign: Sign, t: Transform2D, p: Vector2) -> bool:
	if not is_instance_valid(sign.node) or not sign.node.is_inside_tree() or not sign.node.is_visible_in_tree():
		return false
	var at := sign.node.global_position
	sign.at = t * (Vector2(at.x, at.z) - p)
	sign.px = lerpf(sign.icon.size_px, sign.icon.big_px, _wide)
	var center := size * 0.5
	var room := size.x * 0.5 - 3.0 - sign.at.distance_to(center)
	sign.fade = clampf(room / FADE, 0.0, 1.0)
	if sign.icon.always and room < FADE:
		sign.at = center + (sign.at - center).limit_length(size.x * 0.5 - 3.0 - FADE)
		sign.fade = 1.0
	return sign.fade > 0.0


func _draw_signs() -> void:
	var center := size * 0.5
	var here: Array[Sign] = []
	if is_instance_valid(_player):
		var t := _world_to_screen()
		var p := _view(_hero())
		var me := t * (_hero() - p)
		for sign in _others:
			if _put(sign, t, p):
				if is_instance_valid(sign.loot):       # aperto, o cadavere: l'icona cambia sotto gli occhi
					sign.icon = sign.loot.map_icon if sign.loot.map_icon else USE
				elif sign.node is MapMarker:
					sign.icon = sign.node.icon
					sign.px *= sign.node.grow
					sign.alert = sign.node.alert
				here.append(sign)
		here.sort_custom(func(a: Sign, b: Sign) -> bool: return a.icon.layer < b.icon.layer)
		_make_room(here, me)
		var face := (_player.get_node(^"Visual") as Node3D).global_basis.z * -1.0 if _player.has_node(^"Visual") else Vector3.FORWARD
		var turn := t.basis_xform(Vector2(face.x, face.z)).angle() + PI * 0.5
		_ink.picture(CONE, _box(me, lerpf(CONE_PX.x, CONE_PX.y, _wide)), Color.WHITE, turn)
		_ink_weak(here, me, t, p)
		for sign in here:
			if sign.alert:
				_ink.picture(GLOW, _box(sign.at, sign.px * 2.3), Color(sign.icon.color, sign.fade))
			_ink.picture(sign.icon.icon, _box(sign.at, sign.px), Color(sign.icon.color, sign.fade))
		_ink.picture(YOU, _box(me, YOU_PX), Color.WHITE, turn)
	_ink.arc(center, center.x - 0.6, 1.3, 0.0, 1.0, Color(1.0, 1.0, 1.0, 0.52))
	_ink.draw(_signs)
	if _wide >= 1.0:
		_write_names(here)


static func _box(center: Vector2, px: float) -> Rect2:
	return Rect2(center - Vector2.ONE * px * 0.5, Vector2.ONE * px)


## Chi conta si scosta dalla freccia del PG e dagli altri che contano.
func _make_room(signs: Array[Sign], me: Vector2) -> void:
	var strong := signs.filter(func(sign: Sign) -> bool: return sign.icon.layer >= STRONG)
	for turn in 2 if _far else 4:
		for i in strong.size():
			var a: Sign = strong[i]
			var from := a.at - me
			var least := 8.0 + a.px * 0.5
			if from.length_squared() < least * least:
				a.at = me + (from.normalized() if from else Vector2.UP) * least
			for j in range(i + 1, strong.size()):
				var b: Sign = strong[j]
				var gap := b.at - a.at
				var need := (a.px + b.px) * ROOM
				if gap.length_squared() < need * need:
					var push := (gap.normalized() if gap else Vector2.RIGHT) * (need - gap.length()) * 0.5
					a.at -= push
					b.at += push


## Alberi, rocce e raccolta: spenti, sotto a tutto, e non dove c'è già qualcosa che conta.
func _ink_weak(here: Array[Sign], me: Vector2, t: Transform2D, p: Vector2) -> void:
	var taken := {}
	for at: Vector2 in here.map(func(sign: Sign) -> Vector2: return sign.at) + [me]:
		var cell := Vector2i((at / CELL).floor())
		for x in 3:
			for y in 3:
				taken[cell + Vector2i(x - 1, y - 1)] = true
	for sign in _weak:
		if not _put(sign, t, p) or taken.has(Vector2i((sign.at / CELL).floor())):
			continue
		var dot: bool = sign.icon.dot and _wide < 0.5
		_ink.picture(DOT if dot else sign.icon.icon, _box(sign.at, DOT_PX if dot else sign.px * (sign.node.grow if sign.node is MapMarker else 1.0)),
				Color(sign.icon.color, sign.fade * (0.8 if sign.icon.layer == 0 else 0.88)))


## I nomi dei posti, sotto al loro segno; uno che finirebbe su un altro non si scrive.
func _write_names(here: Array[Sign]) -> void:
	var written: Array[Rect2] = []
	for sign in here:
		if not sign.icon.title or sign.fade < 1.0:
			continue
		var wide := NAME_FONT.get_string_size(sign.icon.title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_SIZE).x
		var at := sign.at + Vector2(-wide * 0.5, sign.px * 0.5 + 14.0)
		var box := Rect2(at - Vector2(2.0, 14.0), Vector2(wide + 4.0, 19.0))
		if written.any(func(other: Rect2) -> bool: return other.intersects(box)):
			continue
		written.append(box)
		_signs.draw_string_outline(NAME_FONT, at, sign.icon.title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_SIZE, 5, Color("0a1015"))
		_signs.draw_string(NAME_FONT, at, sign.icon.title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_SIZE, Color.WHITE)
