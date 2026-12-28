class_name WorldMap
extends Node3D
## Mappa del mondo (docs/world.md → «Mappa del mondo: decisioni della prima versione»): un plastico con i luoghi fissi.
## Si apre entrando nella nebbia ai bordi di una mappa. Toccando un altro luogo lo si seleziona (anello a terra nel colore
## della difficoltà, scheda in basso con nome, difficoltà, tempo di viaggio, Forza consigliata e «Viaggia»; un luogo ancora
## chiuso dice cosa lo apre, `Progress.is_open`); «Viaggia» fa partire il viaggio (qualche secondo: il medaglione «Tu» scorre su un sentiero di
## frecce che si accendono, con sopra quanto manca); arrivati si apre da sola la modale con
## descrizione, risorse ed «Entra». «Torna» (solo finché non si è viaggiato) rimette nella
## mappa da cui si è usciti. Trascinare sposta la vista, pinch e rotella fanno lo zoom.
## La scheda e la modale mostrano cosa si trova: un anello azzurro sulle cose che mancano a quello che si è segnato
## (Saga.pin_wanted), e lo stesso azzurro sul segnalino dei luoghi dove andare (Saga.places_to_mark). Sotto, le richieste dei
## corvi che si fanno lì col loro conto (Ravens.by_place), e sul segnalino il corvo con quante sono. Di una terra già vista anche
## le sue tacche (Notches), accese quelle fatte, e il presagio che ci è caduto sopra (Omens).
## I tumuli stanno fra una terra e l'altra, ognuno col suo modellino che si muove (king_mound.gdshader e gli altri king_*): il segnalino
## dice i sigilli, la modale (BarrowCard) li spende; entrando la camera scende nella porta (`step_in`), uscendone riparte da lì.
## Caduto un re, la terra che teneva si accende la prima volta che si rivede la mappa (`_show_new_lands`).
## main la mette in scena e ascolta i due segnali; il plastico sta lontano dalla mappa lasciata, che resta ferma e nascosta.

signal back_requested
signal place_entered(place: PlaceData)

const TAP_SLOP := 12.0          ## pixel: oltre, la pressione è un trascinamento e non un tocco
const PICK_RADIUS := 80.0       ## pixel attorno al luogo (o al suo nome) che contano come tocco sul luogo
const LAND_SECONDS := 2.0       ## quanto resta la riga di una terra nuova: la dopo entra quando lei è andata via
const DASH_EVERY := 1.6         ## m tra una freccia e l'altra del sentiero
const SECONDS_PER_METER := 0.3  ## durata del viaggio, tra 3 e 8 s
const SIGNS := 5                ## render_priority di anello e frecce: dopo boschi e nebbia del plastico (0–4)
const ROUTE_COLOR := Color(0.95, 0.93, 0.89)
const TRAILS: JSON = preload("res://assets/ui/world_map/ui_world_map_trails_v01.res")   ## i sentieri dipinti: id del luogo → da dove ci si arriva, punti (x, z)
const DIVE := 1.3               ## secondi per scendere nella porta di un tumulo
const PORCH := 15.0             ## m da cui riparte la vista quando se ne esce
const IN_FRONT := Vector3(0, 0, 2.6)   ## un luogo di passaggio si attraversa davanti al modellino (verso la camera), non sopra

var current: PlaceData          ## dove si trova il PG: main lo imposta prima di metterla in scena
var power := 0                  ## Forza del PG (Player.power), da confrontare con quella dei luoghi
var resumed := false            ## riavvio dopo una chiusura in zona: si apre con la modale del luogo («Entra»)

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
var _token := Node3D.new()       ## punto a terra dove sta il medaglione «Tu» (%Token, in UI)
var _route := Node3D.new()
var _wanted: Array[ItemData] = []   ## i materiali che mancano a quello che si è segnato
var _asked := {}                 ## id del luogo → richieste dei corvi che si fanno lì
var _badges := {}                ## WorldPlace → PlaceBadge (segnalini nella UI, sopra i luoghi)

@onready var _camera: WorldMapCamera = $Camera
@onready var _diorama: MeshInstance3D = $Diorama


func _ready() -> void:
	_camera.make_current()
	_diorama.stand($Places.get_children())
	_diorama.show_today($Places.get_children())
	for p: WorldPlace in $Places.get_children():
		_pastelize(p, 0.9 if Seasons.is_winter() else Seasons.snow_at(p.place))
	_origin = current
	_here = _find(current)
	add_child(_token)
	add_child(_route)
	_camera.focus = _here.position
	_camera._place(1.0)
	if current.kind == PlaceData.Kind.BARROW and not resumed:
		_camera.pull_back(PORCH, 1.8)
	%Back.pressed.connect(back_requested.emit)
	%Enter.pressed.connect(_on_enter_pressed)
	%BarrowCard.deeper_requested.connect(func() -> void:
		BarrowLog.go_deeper = true
		place_entered.emit(_here.place))
	%Close.pressed.connect(%Modal.hide)
	%TravelButton.pressed.connect(_on_travel_pressed)
	_make_ring()
	_make_badges()
	%Token.hide()   # da fermo il PG è il segnalino «sei qui» del luogo; il medaglione «Tu» si vede solo in viaggio
	%Modal.hide()
	%TokenTime.hide()
	%Selection.hide()
	%Back.visible = _can_go_back()
	if resumed:
		_open_modal()
	else:
		await _show_new_lands()
		_show_omens()


## «Torna» rimette nella mappa lasciata. Dopo una chiusura dietro c'è una mappa rifatta da capo: per un tumulo sarebbe una discesa
## nuova senza passare dalla porta (e dai sigilli), quindi lì resta solo «Entra».
func _can_go_back() -> bool:
	return not (resumed and _origin.kind == PlaceData.Kind.BARROW)


## «Entra»; davanti a un tumulo «Apri ed entra» spende prima i sigilli.
func _on_enter_pressed() -> void:
	var place := _here.place
	if place.kind != PlaceData.Kind.BARROW or BarrowLog.open_door(place):
		place_entered.emit(place)


## Entrando in un tumulo (main, prima della schermata di caricamento): via i segnalini, la camera scende fin dentro la porta e si fa buio.
## Nelle terre non serve: ci si arriva a piedi, dalla nebbia.
func step_in(place: PlaceData) -> void:
	if place.kind != PlaceData.Kind.BARROW:
		return
	$UI.hide()
	var dark := ColorRect.new()
	dark.color = Color(Color.BLACK, 0.0)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	var over := CanvasLayer.new()
	over.add_child(dark)
	add_child(over)
	create_tween().tween_property(dark, ^"color", Color.BLACK, DIVE * 0.2).set_delay(DIVE * 0.8)
	await _camera.dive(_here.position + _here.door, DIVE)


## Un tumulo mai aperto di cui si hanno tutti i sigilli.
func _can_open_first(place: PlaceData) -> bool:
	return place.kind == PlaceData.Kind.BARROW and Progress.is_open(place) and not Progress.firsts.has("open:" + place.id) and BarrowCard.ready_to_open(place)


## Le terre che la caduta di un re ha aperto e il tumulo di cui si sono trovati i sigilli: la prima volta la camera ci va sopra,
## l'anello si accende e un avviso lo dice.
func _show_new_lands() -> void:
	var fresh: Array[WorldPlace] = []
	for p: WorldPlace in $Places.get_children():
		if (p.place.kings_needed > 0 and Progress.is_open(p.place) and not Progress.firsts.has("shown:" + p.place.id)) \
				or (_can_open_first(p.place) and not Progress.firsts.has("ready:" + p.place.id)):
			fresh.append(p)
	for p in fresh:
		await get_tree().create_timer(0.9).timeout
		if not is_inside_tree() or _traveling or %Modal.visible or _selected:
			return
		var ready_now := _can_open_first(p.place)
		Progress.first("shown:" + p.place.id)
		if ready_now:
			Progress.first("ready:" + p.place.id)
		_camera.focus = p.position
		_ring.position = _ground(p.position) + Vector3(0, 0.08, 0)
		var glow := _ring.material_override as StandardMaterial3D
		glow.albedo_color = p.place.color()
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring.show()
		_diorama.lift_mist(p)
		(_badges[p] as PlaceBadge).light_up()
		_tell(p.place, "Hai i sigilli: la porta si apre" if ready_now else "La strada è aperta")
		var tween := create_tween()
		tween.tween_property(_ring, ^"scale", Vector3.ONE, 1.1).from(Vector3(3.4, 1.0, 3.4)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(glow, ^"albedo_color:a", 1.0, 0.9).from(0.0)
		tween.tween_property(glow, ^"albedo_color:a", 0.0, 0.7)
		await tween.finished
		if _selected:
			return
		glow.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_ring.hide()


## I presagi caduti da quando si è guardata la mappa l'ultima volta: il segnalino si gonfia e un avviso lo dice.
func _show_omens() -> void:
	for p: WorldPlace in $Places.get_children():
		if Seasons.omens.tell(p.place):
			(_badges[p] as PlaceBadge).light_up()
			_tell(p.place, Seasons.omens.at(p.place).title)
			await get_tree().create_timer(LAND_SECONDS + 0.6).timeout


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


## Una riga sotto il titolo: qui l'HUD è spento e i suoi avvisi non si vedono. Nel Diario ci va come gli altri.
func _tell(place: PlaceData, text: String) -> void:
	MessageLog.add(PlaceBadge.ICONS[place.kind], place.title, text)
	var line := Label.new()
	line.theme_type_variation = &"PlaqueLabel"
	line.text = "%s · %s" % [place.title, text]
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_color_override(&"font_color", PlaceBadge.ICE)
	$UI/Root.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	line.position.y = $UI/Root/Title.position.y + $UI/Root/Title.size.y + 8.0
	line.modulate.a = 0.0
	var tween := line.create_tween()
	tween.tween_property(line, ^"modulate:a", 1.0, 0.3)
	tween.tween_interval(LAND_SECONDS)
	tween.tween_property(line, ^"modulate:a", 0.0, 0.3)
	tween.tween_callback(line.queue_free)


## Zona scelta ma non ancora partiti: anello che pulsa, camera sopra, scheda con «Viaggia».
func _select(place: WorldPlace) -> void:
	_selected = place
	var data := place.place
	_ring.position = _ground(place.position) + Vector3(0, 0.08, 0)
	(_ring.material_override as StandardMaterial3D).albedo_color = data.color()
	_ring.show()
	_refresh_badges()
	if _ring_tween:
		_ring_tween.kill()
	_ring.scale = Vector3.ONE
	_ring_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_ring_tween.tween_property(_ring, "scale", Vector3(1.08, 1, 1.08), 0.7)
	_ring_tween.tween_property(_ring, "scale", Vector3.ONE, 0.7)
	_camera.focus = place.position
	%SelName.text = data.title
	%SelName.add_theme_color_override(&"font_color", data.color())
	var open := Progress.is_open(data)
	var info := BarrowCard.state(data) if data.kind == PlaceData.Kind.BARROW else data.summary()
	if open and SealBearer.expected(data):
		info += " · qualcuno porta un sigillo"
	%SelInfo.text = "%s · ~%d s" % [info, roundi(_duration(_route_curve(_here, place)))] if open else Progress.why_closed(data)
	if open and data.kind == PlaceData.Kind.BARROW:
		for line in SealBearer.needs(data):
			%SelInfo.text += "\n" + line.replace(": ", ":\n")
	if not open and data.kind == PlaceData.Kind.BARROW and data.kings_needed == Progress.KINGS.size() - 1:
		%SelInfo.text = "Nessun segno sulla porta. Nessuno, qui attorno, ne parla."
	_show_resources(%SelResources, data, 40)
	%SelResources.visible = open or data.kind != PlaceData.Kind.BARROW   # un tumulo chiuso non dice cosa tiene
	%SelNotches.visible = Notches.shown(data)
	_show_notches(%SelNotches, data, 30)
	_show_ravens(%SelRavens, data)
	_show_omen(%SelRavens, data)
	%SelPower.visible = open and data.power > 0
	%SelPower.text = "Forza consigliata %d · la tua %d" % [data.power, power]
	%SelPower.add_theme_color_override(&"font_color", PlaceData.power_color(power, data.power))
	%TravelButton.disabled = not open
	%TravelButton.text = "Viaggia" if open else "Chiuso" if data.is_open() else "In arrivo"
	%Selection.show()


func _deselect() -> void:
	_selected = null
	_ring.hide()
	if _ring_tween:
		_ring_tween.kill()
	%Selection.hide()
	if _badges:
		_refresh_badges()


## Indietro del telefono (main): chiude la modale, poi toglie la selezione, poi è come «Torna», se c'è ancora. In viaggio niente.
func go_back() -> void:
	if %Modal.visible:
		%Modal.hide()
	elif _selected:
		_deselect()
	elif %Back.visible:
		back_requested.emit()


func _on_travel_pressed() -> void:
	if _selected and Progress.is_open(_selected.place) and not _traveling:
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
	var dash_mesh := _chevron_mesh()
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
	_token.position = _ground(curve.sample_baked(0.0))
	%TokenTime.show()
	%Token.show()
	_here = null   # in viaggio nessun luogo è «sei qui»
	_refresh_badges()
	_camera.follow = _token
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:   # t lineare nel tempo: il conto alla rovescia scende regolare
		var d := ease(t, -1.6) * length          # il segnalino parte e arriva piano
		_token.position = _ground(curve.sample_baked(d))
		for dash in dashes:
			dash.visible = dash.get_meta(&"at") <= d
		%TokenTime.text = "0:%02d" % ceili(duration * (1.0 - t))
	, 0.0, 1.0, duration)
	tween.tween_callback(_arrive.bind(to))


## La strada da un luogo all'altro sui sentieri dipinti: si dividono dall'accampamento in poi, quindi ce n'è una sola.
func _route_curve(from: WorldPlace, to: WorldPlace) -> Curve3D:
	var back := _legs(from)
	var out := _legs(to)
	while back and out and back[-1] == out[-1]:   # il tratto in comune non si percorre
		back.pop_back()
		out.pop_back()
	out.reverse()
	var points := PackedVector3Array()
	var legs := back + out
	for i in legs.size():
		var trail: Dictionary = TRAILS.data[legs[i]]
		var line := PackedVector3Array()
		for k in range(0, trail.points.size(), 2):
			line.append(Vector3(trail.points[k], 0, trail.points[k + 1]))
		if i < back.size():
			line.reverse()
		points.append_array(line)
		if i < legs.size() - 1:
			var stop: String = trail.from if i < back.size() else legs[i]
			for p: WorldPlace in $Places.get_children():
				if p.place.id == stop:
					points.append(p.position + IN_FRONT)
	var curve := Curve3D.new()
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -along, along)
	return curve


## I tratti che portano da un luogo all'accampamento, dal più vicino al luogo.
func _legs(place: WorldPlace) -> Array[String]:
	var out: Array[String] = []
	var id := String(place.place.id)
	while TRAILS.data.has(id):
		out.append(id)
		id = TRAILS.data[id].from
	return out


func _duration(curve: Curve3D) -> float:
	return clampf(curve.get_baked_length() * SECONDS_PER_METER, 3.0, 8.0) * (0.5 if Saga.feats.golden(&"feat_places") else 1.0)


func _arrive(to: WorldPlace) -> void:
	_here = to
	_traveling = false
	_camera.follow = null
	%TokenTime.hide()
	%Token.hide()
	_refresh_badges()
	%Back.visible = to.place == _origin and _can_go_back()
	_open_modal()   # arrivati, la modale con «Entra» si apre da sola (richiesta dell'utente del 2026-12-18)


func _open_modal() -> void:
	var place := _here.place
	%ModalTitle.text = place.title
	%Difficulty.text = place.summary()
	%Difficulty.add_theme_color_override(&"font_color", place.color())
	%Description.text = place.description
	%Preview.texture = place.preview
	%Preview.visible = place.preview != null
	%BarrowCard.show_place(place, %Enter)
	if place.kind == PlaceData.Kind.BARROW:
		%Difficulty.text = "%s · Forza consigliata %d · la tua %d" % [place.summary(), place.power, power]
		%Difficulty.add_theme_color_override(&"font_color", PlaceData.power_color(power, place.power))
	%Notches.visible = Notches.shown(place)
	%NotchTitle.text = "%s %d/%d" % [Notches.RANKS[Saga.notches.rank(place)], Saga.notches.count(place), Saga.notches.all().size()]
	_show_notches(%NotchGrid, place, 48)
	_show_resources(%Resources, place, 56)
	%Chests.visible = not place.chests.is_empty()
	var names := place.chests.map(func(item: ItemData) -> String: return item.display_name)
	%Chests.text = "Il re può lasciare: " + " o ".join(names) if place.kind == PlaceData.Kind.BARROW else "Nei bauli: " + ", ".join(names).to_lower()
	_show_ravens(%Ravens, place)
	_show_omen(%Ravens, place)
	_show_oaths(%Ravens, place)
	%Modal.show()


## Le icone di cosa si trova nel luogo (di un tumulo anche il bottino del re), con un anello azzurro su quelle che mancano a ciò
## che si è segnato. Nella modale (le icone grandi) c'è anche il nome. Tenendone premuta una si legge a cosa serve e da chi si prende.
func _show_resources(row: Container, place: PlaceData, side: int) -> void:
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	for item: ItemData in place.resources + place.king_loot:
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.custom_minimum_size = Vector2(side, side)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.set_meta(&"item", item)
		_read_on_hold(icon, ItemSlot.sheet().show_for.bind(item, icon))
		if item in _wanted:
			icon.add_child(_wanted_ring())
		if side < 56:
			row.add_child(icon)
			continue
		var box := VBoxContainer.new()
		box.custom_minimum_size.x = 104.0   # in colonna, quattro per riga
		box.add_child(icon)
		var label := Label.new()
		label.theme_type_variation = &"DimLabel"
		label.text = item.display_name
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
		row.add_child(box)


## La scheda di sempre (Zaino, Crafting), finché il dito è giù.
func _read_on_hold(icon: Control, read: Callable) -> void:
	icon.gui_input.connect(func(event: InputEvent) -> void:
		var touch := event as InputEventMouseButton
		if touch and touch.button_index == MOUSE_BUTTON_LEFT:
			if touch.pressed:
				read.call()
			else:
				ItemSlot.sheet().hide())


## Le tacche di una terra: tonde, accese quelle fatte. Tenendone premuta una si legge cos'è e come si prende.
func _show_notches(row: Container, place: PlaceData, side: int) -> void:
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	for notch in Saga.notches.all() if Notches.has_notches(place) else ([] as Array[NotchData]):
		var done := Saga.notches.has(place, notch.id)
		var mark := Panel.new()
		mark.custom_minimum_size = Vector2(side, side)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(PlaceBadge.BRONZE, 0.3) if done else Color(0, 0, 0, 0.25)
		style.set_border_width_all(2)
		style.border_color = PlaceBadge.BRONZE if done else Color(1, 1, 1, 0.14)
		style.set_corner_radius_all(side)
		mark.add_theme_stylebox_override(&"panel", style)
		var icon := TextureRect.new()
		icon.texture = notch.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = PlaceBadge.CREAM if done else Color(1, 1, 1, 0.34)
		icon.position = Vector2.ONE * side * 0.2
		icon.size = Vector2.ONE * side * 0.6
		mark.add_child(icon)
		row.add_child(mark)
		_read_on_hold(mark, func() -> void:
			ItemSlot.sheet().show_text(Saga.notches.title(place, notch), "Tacca fatta" if done else "Tacca da fare", Saga.notches.text(place, notch), mark))


## Il presagio che c'è adesso su quella terra.
func _show_omen(box: Container, place: PlaceData) -> void:
	var omen: OmenData = Seasons.omens.at(place)
	if omen:
		_add_line(box, omen.icon, "%s: %s" % [omen.title, omen.text], &"NameLabel")


## Le richieste dei corvi che si fanno nel luogo, una riga l'una.
func _show_ravens(box: Container, place: PlaceData) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.hide()
	for request: ObjectiveData in _asked.get(place.id, []):
		_add_line(box, Ravens.ICON, request.title + (" %d/%d" % [Saga.ravens.count(request), request.quantity] if request.quantity > 1 else ""), &"AccentLabel")


func _add_line(box: Container, texture: Texture2D, text: String, variation: StringName) -> void:
	var row := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = variation
	label.add_theme_font_size_override(&"font_size", 19)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	box.add_child(row)
	box.show()


## Cosa si è giurato di fare là, e quanti giuramenti insieme ci si sono già mantenuti.
func _show_oaths(box: Container, place: PlaceData) -> void:
	var oaths: Oaths = Hearth.oaths
	if oaths.sworn.is_empty() or not Oaths.holds_in(place):
		return
	var had := int(oaths.best.get(place.id, 0))
	_add_line(box, Oaths.ICON, "Hai giurato: %s · Fama +%d%%%s" % [oaths.names(), roundi(Oaths.worth(oaths.sworn) * 100.0),
			"" if had == 0 else " · il tuo massimo qui: %d" % had], &"NameLabel")


func _wanted_ring() -> Panel:
	var ring := Panel.new()
	ring.name = "Wanted"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(PlaceBadge.ICE, 0.12)
	style.set_border_width_all(2)
	style.border_color = PlaceBadge.ICE
	style.set_corner_radius_all(8)
	style.set_expand_margin_all(3)
	ring.add_theme_stylebox_override(&"panel", style)
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.show_behind_parent = true
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ring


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
	mat.no_depth_test = true   # non sparisce dietro colline, boschi e nebbia
	mat.render_priority = SIGNS
	_ring = MeshInstance3D.new()
	_ring.mesh = mesh
	_ring.material_override = mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.hide()
	add_child(_ring)


## Freccia del sentiero: una «V» piatta che punta avanti (-Z), chiara e senza luce, come un segno dipinto.
func _chevron_mesh() -> ArrayMesh:
	var outline := PackedVector2Array([Vector2(0, -0.54), Vector2(0.62, 0.08), Vector2(0.62, 0.38), Vector2(0, -0.24),
			Vector2(-0.62, 0.38), Vector2(-0.62, 0.08)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in Geometry2D.triangulate_polygon(outline):
		st.add_vertex(Vector3(outline[i].x, 0, outline[i].y))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ROUTE_COLOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.render_priority = SIGNS
	var mesh_out := st.commit()
	mesh_out.surface_set_material(0, mat)
	return mesh_out


func _process(_delta: float) -> void:
	%Token.position = _camera.unproject_position(_token.global_position)
	var taken: Array[Rect2] = [$UI/Root/Title.get_global_rect()]
	if %Back.visible:
		taken.append(%Back.get_global_rect())
	for p: WorldPlace in _badges:
		var at := p.global_position + Vector3(0, p.label_height, 0)
		var badge: PlaceBadge = _badges[p]
		if _camera.is_position_behind(at):
			badge.hide()
		else:
			badge.place_at(_camera.unproject_position(at), taken)


## Un segnalino per luogo, sotto tutto il resto della UI della mappa.
func _make_badges() -> void:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%Token.get_parent().add_child(layer)
	%Token.get_parent().move_child(layer, 0)   # dietro titolo, «Torna», scheda e modale
	var places: Array[PlaceData] = []
	places.assign($Places.get_children().map(func(p: WorldPlace) -> PlaceData: return p.place))
	_wanted = Saga.pin_wanted(places)
	var marked := Saga.places_to_mark(places)
	_asked = Saga.ravens.by_place(places)
	for p: WorldPlace in $Places.get_children():
		var badge := PlaceBadge.new(p.place)
		layer.add_child(badge)
		_badges[p] = badge
		if p.place in marked:
			badge.mark_wanted()
		if _asked.has(p.place.id):
			badge.mark_ravens(_asked[p.place.id].size())
	_diorama.send_crows($Places.get_children().filter(func(p: WorldPlace) -> bool: return _asked.has(p.place.id)))
	_refresh_badges()


func _refresh_badges() -> void:
	for p: WorldPlace in _badges:
		_badges[p].set_state(p == _here, p == _selected)


const PASTEL := preload("res://game/world/world_map/pastel_sway.gdshader")
const PASTEL_CUTOUT := preload("res://game/world/world_map/pastel_sway_cutout.gdshader")
const SWAY_CUTOUT := preload("res://game/world/ambience/wind_sway_cutout.gdshader")
const CLIFF := preload("res://game/world/cliffs/cliff.gdshader")
const PASTEL_ROCK := preload("res://game/world/world_map/pastel_rock.gdshader")
const KING_MOUND := preload("res://game/world/world_map/king_mound.gdshader")
const CLOUDS := preload("res://assets/environment/air/air_fog_bank_v01.png")   ## le ombre di nuvole del plastico passano anche sui modellini
var _pastel_cache := {}   ## materiale del modello → versione pastello (una per materiale: le draw call non salgono)


## Un modellino con la resa del plastico (pastel.gdshaderinc) al posto dei suoi materiali, e addosso la neve che c'è oggi in quel
## luogo: stesso vento per legno e stoffe (parametri copiati), pietre ferme. Solo sul plastico: i modelli nel gioco non cambiano.
func _pastelize(root: Node, snow: float) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.material_override or not mi.mesh:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m:
				mi.set_surface_override_material(i, _pastel_of(m))
				mi.set_instance_shader_parameter(&"snow_here", snow)


func _pastel_of(m: Material) -> Material:
	if _pastel_cache.has(m):
		return _pastel_cache[m]
	var out := m
	if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.contains("/world_map/king_"):   # i tumuli dei re nascono già per il plastico
		if (m as ShaderMaterial).shader == KING_MOUND:
			m.set_shader_parameter(&"origin", global_position)
			m.set_shader_parameter(&"winter", float(Seasons.is_winter()))
	elif m is ShaderMaterial:
		var p := ShaderMaterial.new()
		match (m as ShaderMaterial).shader:
			SWAY_CUTOUT: p.shader = PASTEL_CUTOUT
			CLIFF: p.shader = PASTEL_ROCK
			_: p.shader = PASTEL
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
			p.set_shader_parameter(u.name, m.get_shader_parameter(u.name))
		p.set_shader_parameter(&"albedo", Color.WHITE)   # le tinte delle piante sono per la luce del gioco, il plastico ha la sua resa
		out = p
	elif m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture:
		var p := ShaderMaterial.new()
		p.shader = PASTEL
		p.set_shader_parameter(&"albedo_tex", m.albedo_texture)
		p.set_shader_parameter(&"albedo", m.albedo_color)
		p.set_shader_parameter(&"roughness_value", m.roughness)
		p.set_shader_parameter(&"bend", 0.0)
		out = p
	if out != m:
		(out as ShaderMaterial).set_shader_parameter(&"smoke", CLOUDS)
	_pastel_cache[m] = out
	return out
