extends Control
## Menu cheat, solo nelle build di debug (docs/ui.md → "Menu cheat"): F1 o il pulsante in alto dell'HUD.
## Serve per provare senza restare senza risorse, visto che la base non si rigenera (docs/gameplay.md).
## Schede: Oggetti (ogni ItemData di res://data/items/ con +1, +10, pila piena), Progressi (corredo di prova, Fama, re,
## sigilli, focolare), Mappa (+50 risorse, lupo vicino, il branco adesso, un presagio, una tacca, rigenera le risorse e i lupi della mappa, azzera le costruzioni, nuova partita, teletrasporto), Grafica (atmosfera e neve da provare, un interruttore per effetto, non salvati, e i
## tempi in diretta: docs/optimization.md → «Qualità grafica»). Costruito da codice: è uno strumento, non fa parte del
## design dell'interfaccia di gioco (canvas UI).

const ITEMS_DIR := "res://data/items/"
const RESOURCES_DIR := "res://data/items/resources/"
const ATMOSPHERES := [["overcast", "Coperto"], ["sunset", "Tramonto"], ["night", "Notte"], ["rain", "Pioggia"], ["storm", "Temporale"], ["snowfall", "Nevicata"], ["blizzard", "Bufera"]]
const WOLF_SCENE := preload("res://game/world/enemies/wolf.tscn")
## «Corredo di prova»: attrezzi e armi per provare senza rifare la partita da capo.
const KIT: Dictionary[ItemData, int] = {
	preload("res://data/items/tools/tool_pickaxe_iron.tres"): 1,
	preload("res://data/items/tools/tool_axe_iron.tres"): 1,
	preload("res://data/items/weapons/weapon_spear_base.tres"): 1,
	preload("res://data/items/weapons/weapon_sword_steel.tres"): 1,
	preload("res://data/items/weapons/weapon_seax_iron.tres"): 1,
	preload("res://data/items/weapons/weapon_sword_raven.tres"): 1,
	preload("res://data/items/weapons/weapon_axe_war.tres"): 1,
	preload("res://data/items/weapons/weapon_hammer_smith.tres"): 1,
	preload("res://data/items/weapons/weapon_bow_base.tres"): 1,
	preload("res://data/items/weapons/weapon_bow_horn.tres"): 1,
	preload("res://data/items/weapons/weapon_bow_raven.tres"): 1,
	preload("res://data/items/weapons/weapon_staff_base.tres"): 1,
	preload("res://data/items/weapons/weapon_staff_seer.tres"): 1,
	preload("res://data/items/weapons/weapon_staff_stag.tres"): 1,
	preload("res://data/items/weapons/weapon_staff_cinder.tres"): 1,
	preload("res://data/items/resources/res_wood_base.tres"): 20,
	preload("res://data/items/resources/res_stone_base.tres"): 20,
}

var _player: Node
var _times: Label

## Effetti spegnibili dalla scheda Grafica: chiave di Ambience.debug_off.
const GRAPHICS_TOGGLES := [
	["shadows", "Ombre del sole"], ["clouds", "Ombre di nuvole"], ["tonemap", "Resa colore (spenta = lineare)"],
	["adjust", "Regolazioni colore"], ["fog", "Nebbia"],
]


func bind(player: Node) -> void:
	_player = player


func _ready() -> void:
	if not OS.is_debug_build():
		return
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"GlassPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]:
		panel.set_offset(side, 60)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		panel.set_offset(side, -60)
	add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override(&"separation", 12)
	panel.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	var title := Label.new()
	title.text = "Cheat (debug)"
	title.theme_type_variation = &"PlaqueLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("Chiudi [F1]", hide))

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(tabs)
	tabs.add_child(_items_tab())
	tabs.add_child(_progress_tab())
	tabs.add_child(_map_tab())
	tabs.add_child(_graphics_tab())


func _process(_delta: float) -> void:
	if _times and _times.is_visible_in_tree() and Engine.get_process_frames() % 30 == 0:
		_times.text = "Fotogramma %.1f ms (%d FPS) · GPU %.1f ms · risoluzione 3D %d%%" % [
			1000.0 / maxf(Engine.get_frames_per_second(), 1.0), Engine.get_frames_per_second(),
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
			roundi(get_tree().root.scaling_3d_scale * 100.0)]


func _graphics_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Grafica"
	box.add_theme_constant_override(&"separation", 8)
	_times = Label.new()
	box.add_child(_times)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var note := Label.new()
	note.text = "Accesi = come la qualità scelta. Spegnere vale fino all'uscita, non si salva."
	box.add_child(note)
	var skies := HFlowContainer.new()
	box.add_child(skies)
	for sky: Array in ATMOSPHERES:   # sfuma in 4 s, come faranno il ciclo del giorno e il tempo
		skies.add_child(_button(sky[1], func() -> void:
			get_tree().get_first_node_in_group(&"ambience").set_atmosphere(load("res://data/world/light/%s.tres" % sky[0]), 4.0)))
	for snow: Array in [[0.0, "Senza neve"], [0.35, "Poca neve"], [0.7, "Tanta neve"]]:
		skies.add_child(_button(snow[1], Seasons.show_snow.bind(snow[0])))
	for t: Array in GRAPHICS_TOGGLES:
		var check := CheckBox.new()
		check.text = t[1]
		check.button_pressed = true
		check.focus_mode = Control.FOCUS_NONE
		check.custom_minimum_size.y = 48
		check.toggled.connect(_set_effect.bind(t[0]))
		box.add_child(check)
	return box


func _set_effect(on: bool, key: String) -> void:
	var ambience := get_tree().get_first_node_in_group(&"ambience")
	ambience.debug_off[key] = not on
	ambience.apply(ambience.preset)


func _items_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Oggetti"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 8)
	scroll.add_child(grid)
	for item in _items(ITEMS_DIR):
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.custom_minimum_size = Vector2(48, 48)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		grid.add_child(icon)
		var name_label := Label.new()
		name_label.text = item.display_name
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_label)
		for q: Array in [["+1", 1], ["+10", 10], ["Pila", item.max_stack]]:
			var b := _button(q[0], _give.bind(item, q[1]))
			b.custom_minimum_size.x = 80   # il pulsante del tema ha gli angoli tagliati: stretto si schiaccia
			grid.add_child(b)
	return scroll


func _progress_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Progressi"
	box.add_theme_constant_override(&"separation", 12)
	box.add_child(_button("Corredo di prova: attrezzi di ferro, lancia, spada, ascia da guerra", func() -> void:
		for item in KIT:
			_give(item, KIT[item])))
	box.add_child(_button("+1 livello", func() -> void: Progress.add(Progress.cost() - Progress.fame)))
	box.add_child(_button("+5 livelli", func() -> void:
		for i in 5:
			Progress.add(Progress.cost() - Progress.fame)))
	box.add_child(_button("+1 sigillo da ogni terra (due per tumulo)", func() -> void:
		for land in Catalog.places():
			if land.difficulty != PlaceData.Difficulty.NONE and land.kind != PlaceData.Kind.BARROW:
				Progress.add_seal(land.difficulty, land.id)))
	box.add_child(_button("Abbatti il prossimo re (apre le terre dopo)", func() -> void:
		for king: StringName in Progress.KINGS:
			if not Progress.has_beaten(king):
				Progress.beat_king(king)
				break))
	box.add_child(_button("Focolare su di un gradino (gratis)", Hearth.raise))
	return box


func _map_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Mappa"
	box.add_theme_constant_override(&"separation", 12)
	box.add_child(_button("+50 di ogni risorsa (legno, pietra, minerali)", func() -> void:
		for item in _items(RESOURCES_DIR):
			_give(item, 50)))
	box.add_child(_button("Fai comparire un lupo vicino (non si salva)", func() -> void:
		var wolf: Node3D = WOLF_SCENE.instantiate()
		_map().add_child(wolf)   # fuori da Enemies: non entra nel salvataggio
		var ahead: Vector3 = -_player.visual.global_basis.z
		wolf.global_position = _player.global_position + ahead * 8.0
		wolf.look_at(_player.global_position, Vector3.UP, true)   # il lupo guarda +Z
		hide()))
	for foe: bool in [false, true]:
		box.add_child(_button("Un viandante vicino a te, %s" % ("ostile" if foe else "in pace"), func() -> void:
			var props := _map().get_node_or_null(^"Props") as ZoneProps
			if props and props.place:
				Seasons.wanderers.add(props, props.place, foe, _player.global_position - _player.visual.global_basis.z * 9.0)
				hide()))
	box.add_child(_button("Il branco ti fiuta adesso (e arriva fra 20 secondi)", func() -> void:
		var hunt := _map().get_node_or_null(^"Hunt") as Hunt
		if hunt:
			hunt.hurry(20.0)
			hide()))
	box.add_child(_button("Fai cadere un presagio diverso su ogni terra aperta", func() -> void:
		var omens := Seasons.omens.all().duplicate()
		omens.shuffle()
		for place in Catalog.places():
			for omen: OmenData in omens:
				if Notches.has_notches(place) and Progress.is_open(place) and Seasons.omens.can_fall(omen, place):
					Seasons.omens.fall(omen, place)
					omens.erase(omen)
					break))
	box.add_child(_button("+1 tacca in questa terra", Saga.notches.give))
	box.add_child(_button("Rigenera alberi, rocce, raccoglibili e lupi (le costruzioni restano)", func() -> void:
		_player.target = null
		_player.target_changed.emit(null)
		_map().reset_resources()))
	box.add_child(_button("Azzera le costruzioni (torna la casetta iniziale, senza rimborso)", func() -> void:
		var plot := _map().get_node_or_null("BasePlot") as BasePlot
		if plot:
			plot.reset_pieces()))
	var reset := _button("Nuova partita: cancella tutto e riparti da zero (due tocchi)", func() -> void: pass)
	reset.pressed.connect(func() -> void:
		if reset.text.begins_with("Sicuro"):
			SaveGame.new_game()
		else:
			reset.text = "Sicuro? Tocca ancora: zaino, base e mappe si azzerano (copia del file tenuta)")
	box.add_child(reset)
	var label := Label.new()
	label.text = "Teletrasporto (le altre mappe si aggiungono quando esistono)"
	box.add_child(label)
	box.add_child(_button("Torna alla base: punto di partenza (da qualunque mappa)", func() -> void:
		hide()
		get_tree().current_scene.go_home()))
	return box


func _give(item: ItemData, quantity: int) -> void:
	var left: int = _player.inventory.add_item(item, quantity)
	if left > 0:
		print("Cheat: zaino pieno, %d %s non aggiunti" % [left, item.display_name])


func _map() -> GameMap:
	return get_tree().get_first_node_in_group(&"game_map") as GameMap


func _button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 48
	b.pressed.connect(on_pressed)
	return b


## Tutti gli ItemData sotto `dir`, sottocartelle comprese. ResourceLoader.list_directory vede anche i file
## rimappati nell'export (sul telefono DirAccess darebbe i .remap).
static func _items(dir: String) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			out.append_array(_items(dir + entry))
		elif entry.ends_with(".tres"):
			var item := load(dir + entry) as ItemData
			if item:
				out.append(item)
	return out
