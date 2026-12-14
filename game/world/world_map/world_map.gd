class_name WorldMap
extends Node3D
## Mappa del mondo (docs/world.md → «Mappa del mondo: decisioni della prima versione»): un plastico con i luoghi fissi.
## Si apre entrando nella nebbia ai bordi di una mappa. Toccando un altro luogo lo si seleziona (anello a terra nel colore
## della difficoltà, scheda in basso con nome, difficoltà, tempo di viaggio e «Viaggia»; le zone non ancora costruite hanno
## «In arrivo» spento); «Viaggia» fa partire il viaggio (qualche secondo: il segnalino scorre su un sentiero tratteggiato
## che si disegna, a schermo da dove a dove e quanto manca); arrivati, toccando il luogo si apre la modale con
## descrizione, risorse ed «Entra». «Torna» (solo finché non si è viaggiato) rimette nella
## mappa da cui si è usciti. Trascinare sposta la vista, pinch e rotella fanno lo zoom.
## main la mette in scena e ascolta i due segnali; il plastico sta lontano dalla mappa lasciata, che resta ferma e nascosta.

signal back_requested
signal place_entered(place: PlaceData)

const TAP_SLOP := 12.0          ## pixel: oltre, la pressione è un trascinamento e non un tocco
const PICK_RADIUS := 80.0       ## pixel attorno al luogo (o al suo nome) che contano come tocco sul luogo
const DASH_EVERY := 0.7         ## m tra un trattino e l'altro del sentiero
const SECONDS_PER_METER := 0.3  ## durata del viaggio, tra 3 e 8 s
const TOKEN_COLOR := Color(0.89, 0.64, 0.29)
const TOKEN_OFFSET := Vector3(0, 0, 2.6)   ## il segnalino sta davanti al modellino (verso la camera), non sopra

var current: PlaceData          ## dove si trova il PG: main lo imposta prima di metterla in scena

var _origin: PlaceData
var _here: WorldPlace
var _selected: WorldPlace
var _ring: MeshInstance3D
var _ring_tween: Tween
var _traveling := false
var _pressing := false
var _dragged := false
var _press_pos := Vector2.ZERO
var _touches := {}              ## indice del dito → posizione (per il pinch)
var _pinch := 0.0
var _token := Node3D.new()
var _route := Node3D.new()

@onready var _camera: WorldMapCamera = $Camera
@onready var _diorama: MeshInstance3D = $Diorama


func _ready() -> void:
	_camera.make_current()
	# Luce e cielo sono quelli della mappa lasciata; la nebbia di profondità, tarata sui 14 m della camera di gioco,
	# sbiadirebbe il plastico.
	var env := get_viewport().find_world_3d().environment
	if env:
		_camera.environment = env.duplicate()
		_camera.environment.fog_enabled = false
	_origin = current
	_here = _find(current)
	_make_token()
	add_child(_route)
	_token.position = _ground(_here.position + TOKEN_OFFSET)
	_camera.focus = _here.position
	_camera._place(1.0)
	%Back.pressed.connect(back_requested.emit)
	%Enter.pressed.connect(func() -> void: place_entered.emit(_here.place))
	%Close.pressed.connect(%Modal.hide)
	%TravelButton.pressed.connect(_on_travel_pressed)
	_make_ring()
	%Modal.hide()
	%Travel.hide()
	%Selection.hide()


func _unhandled_input(event: InputEvent) -> void:
	if %Modal.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		if _touches.size() < 2:
			_pinch = 0.0
	elif event is InputEventScreenDrag and _touches.size() >= 2:
		_touches[event.index] = event.position
		var pts: Array = _touches.values()
		var d: float = pts[0].distance_to(pts[1])
		if _pinch > 0.0 and d > 0.0:
			_camera.zoom_by(_pinch / d)
		_pinch = d
		_dragged = true
	elif event is InputEventMouseButton:   # anche il primo dito su mobile (mouse emulato dal tocco)
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_camera.zoom_by(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				_camera.zoom_by(1.1)
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_pressing = true
					_dragged = false
					_press_pos = event.position
				elif _pressing:
					_pressing = false
					if not _dragged:
						_tap(event.position)
	elif event is InputEventMouseMotion and _pressing and _touches.size() < 2:
		if not _dragged and event.position.distance_to(_press_pos) > TAP_SLOP:
			_dragged = true
		if _dragged and not _traveling:
			_camera.pan(event.relative)


func _tap(screen: Vector2) -> void:
	if _traveling:
		return
	var best: WorldPlace = null
	var best_d := PICK_RADIUS
	for p: WorldPlace in $Places.get_children():
		for h in [0.0, p.label_height * 0.5, p.label_height]:
			var at := p.global_position + Vector3(0, h, 0)
			if _camera.is_position_behind(at):
				continue
			var d := _camera.unproject_position(at).distance_to(screen)
			if d < best_d:
				best_d = d
				best = p
	if not best:
		_deselect()
	elif best == _here:
		_deselect()
		_open_modal()
	else:
		_select(best)


## Zona scelta ma non ancora partiti: anello che pulsa, camera sopra, scheda con «Viaggia».
func _select(place: WorldPlace) -> void:
	_selected = place
	var data := place.place
	_ring.position = _ground(place.position) + Vector3(0, 0.08, 0)
	(_ring.material_override as StandardMaterial3D).albedo_color = data.color()
	_ring.show()
	if _ring_tween:
		_ring_tween.kill()
	_ring.scale = Vector3.ONE
	_ring_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_ring_tween.tween_property(_ring, "scale", Vector3(1.08, 1, 1.08), 0.7)
	_ring_tween.tween_property(_ring, "scale", Vector3.ONE, 0.7)
	_camera.focus = place.position
	%SelName.text = data.title
	%SelName.add_theme_color_override(&"font_color", data.color())
	%SelInfo.text = "%s · ~%d s" % [data.summary(), roundi(_duration(_route_curve(_here, place)))]
	%TravelButton.disabled = not data.is_open()
	%TravelButton.text = "Viaggia" if data.is_open() else "In arrivo"
	%Selection.show()


func _deselect() -> void:
	_selected = null
	_ring.hide()
	if _ring_tween:
		_ring_tween.kill()
	%Selection.hide()


func _on_travel_pressed() -> void:
	if _selected and _selected.place.is_open() and not _traveling:
		var to := _selected
		_deselect()
		_travel(to)


## Viaggio fino a `to`: sentiero ad arco che si disegna mentre il segnalino lo percorre, camera che lo segue.
func _travel(to: WorldPlace) -> void:
	_traveling = true
	%Back.hide()
	for c in _route.get_children():
		c.queue_free()
	var curve := _route_curve(_here, to)
	var length := curve.get_baked_length()
	var dashes: Array[MeshInstance3D] = []
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TOKEN_COLOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.14, 0.05, 0.38)
	dash_mesh.material = mat
	var s := DASH_EVERY
	while s < length - DASH_EVERY * 0.5:
		var dash := MeshInstance3D.new()
		dash.mesh = dash_mesh
		dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p := _ground(curve.sample_baked(s)) + Vector3(0, 0.04, 0)
		var ahead := curve.sample_baked(minf(s + 0.1, length))
		dash.position = p
		dash.look_at_from_position(p, Vector3(ahead.x, p.y, ahead.z))
		dash.visible = false
		dash.set_meta(&"at", s)
		_route.add_child(dash)
		dashes.append(dash)
		s += DASH_EVERY
	var duration := _duration(curve)
	%TravelRoute.text = "%s  →  %s" % [_here.place.title, to.place.title]
	%Travel.show()
	_camera.follow = _token
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:   # t lineare nel tempo: il conto alla rovescia scende regolare
		var d := ease(t, -1.6) * length          # il segnalino parte e arriva piano
		_token.position = _ground(curve.sample_baked(d))
		for dash in dashes:
			dash.visible = dash.get_meta(&"at") <= d
		%TravelTime.text = "Arrivo tra %d s" % ceili(duration * (1.0 - t))
	, 0.0, 1.0, duration)
	tween.tween_callback(_arrive.bind(to))


## Sentiero ad arco da un luogo all'altro (davanti ai modellini, dove sta il segnalino).
func _route_curve(from: WorldPlace, to: WorldPlace) -> Curve3D:
	var a := from.position + TOKEN_OFFSET
	var b := to.position + TOKEN_OFFSET
	var side := (b - a).cross(Vector3.UP).normalized() * a.distance_to(b) * 0.18
	var curve := Curve3D.new()
	curve.add_point(a, Vector3.ZERO, (side + (b - a) * 0.3))
	curve.add_point(b, (side - (b - a) * 0.3), Vector3.ZERO)
	return curve


func _duration(curve: Curve3D) -> float:
	return clampf(curve.get_baked_length() * SECONDS_PER_METER, 3.0, 8.0)


func _arrive(to: WorldPlace) -> void:
	_here = to
	_traveling = false
	_camera.follow = null
	%Travel.hide()
	%Back.visible = to.place == _origin


func _open_modal() -> void:
	var place := _here.place
	%ModalTitle.text = place.title
	%Difficulty.text = place.summary()
	%Difficulty.add_theme_color_override(&"font_color", place.color())
	%Description.text = place.description
	%Preview.texture = place.preview
	%Preview.visible = place.preview != null
	for c in %Resources.get_children():
		c.queue_free()
	for item in place.resources:
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.custom_minimum_size = Vector2(56, 56)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(icon)
		var label := Label.new()
		label.theme_type_variation = &"DimLabel"
		label.text = item.display_name
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
		%Resources.add_child(box)
	%Modal.show()


func _find(place: PlaceData) -> WorldPlace:
	for p: WorldPlace in $Places.get_children():
		if p.place == place:
			return p
	return $Places.get_child(0)


## Punto sul plastico sotto (x, z).
func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _diorama.height_at(p.x, p.z), p.z)


## Anello della selezione: un toro schiacciato a terra attorno al luogo scelto, colore della difficoltà, sempre visibile.
func _make_ring() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 3.1
	mesh.outer_radius = 3.5
	mesh.rings = 48
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true   # non sparisce dietro colline e modellini
	_ring = MeshInstance3D.new()
	_ring.mesh = mesh
	_ring.material_override = mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.hide()
	add_child(_ring)


## Segnalino: un disco e una punta color ambra con «Tu» sopra.
func _make_token() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TOKEN_COLOR
	mat.roughness = 0.5
	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.45
	disc_mesh.bottom_radius = 0.5
	disc_mesh.height = 0.12
	disc_mesh.material = mat
	disc.mesh = disc_mesh
	disc.position.y = 0.06
	_token.add_child(disc)
	var pin := MeshInstance3D.new()
	var pin_mesh := CylinderMesh.new()
	pin_mesh.top_radius = 0.32
	pin_mesh.bottom_radius = 0.0
	pin_mesh.height = 0.9
	pin_mesh.material = mat
	pin.mesh = pin_mesh
	pin.position.y = 0.6
	_token.add_child(pin)
	var label := Label3D.new()
	label.text = "Tu"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0012
	label.font_size = 30
	label.outline_size = 10
	label.modulate = TOKEN_COLOR.lightened(0.3)
	label.outline_modulate = Color(0.03, 0.035, 0.045, 0.85)
	label.position.y = 1.45
	_token.add_child(label)
	add_child(_token)
