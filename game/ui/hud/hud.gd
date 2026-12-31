extends CanvasLayer
## HUD di gioco (bozza "Esplorazione" kit D del canvas UI, docs/ui.md): vita in alto a sinistra, joystick dinamico sulla fascia sinistra,
## Attacco, Raccogli, Zaino, Crafting e 5 slot rapidi in basso a destra, Impostazioni e Costruisci in alto a destra. Si aggiorna coi segnali del giocatore, mai a ogni frame.
## I 5 slot rapidi stanno in quick_slots.gd: armi, cibo e cure; pressione lunga = si sceglie cosa ci sta.
## Pulsante contestuale (Gather): compare vicino a un nodo risorsa se l'attrezzo giusto è nello zaino, ne mostra l'icona;
## vicino a un contenitore (cadavere) mostra la mano;
## tenuto premuto ripete i colpi.
## Attacco e Raccogli tenuti premuti fanno colpi di fila senza pause.
## Zaino, Crafting, Impostazioni, Costruzione e Bottino (docs/ui.md) non sono mai aperti insieme: aprirne uno chiude gli altri.
## Un pannello nuovo (ScreenPanel) è un figlio di Root nel gruppo `screen_panel`: qui non si aggiunge niente, si apre con
## `open_panel(&"Nome")`. Un pezzo nuovo dell'HUD di gioco è un figlio di Root/Play (sparisce in costruzione) con `bind(player)`.
## Il Bottino si apre quando il PG si china su un contenitore (Player.container_opened).
## In costruzione spariscono joystick, Attacco, slot rapidi e pulsanti, il PG sta fermo e i tasti di gioco non contano.
## Tastiera: I/Tab zaino, C crafting, K eroe, J saga, B costruzione, Esc impostazioni (o chiude il pannello aperto), Spazio attacco, E raccogli (tenuti premuti: colpi di fila), 1–5 slot rapidi, 0 mani vuote.
## Solo nelle build di debug: pulsante Cheat in alto e F1 (game/ui/cheat/).
## Minimappa in alto a destra (game/ui/minimap/), Impostazioni alla sua sinistra, Costruisci sotto.

const HAND_ICON := preload("res://assets/ui/icons/ui_take.tres")  ## raccolta a mano (rami, sassi)
const LOCK_ICON := preload("res://assets/ui/icons/ui_lock.tres")  ## contenitore di cui non si ha la chiave
const BLUR_SIZE := Vector2i(200, 90)       ## il mondo sfocato dietro i pannelli: piccolo, tanto è sfocato
const READY_PAUSE := 10000                ## ms: una stazione che finisce di nuovo entro questi non dà un altro avviso
const PANEL_KEYS := {KEY_K: &"HeroPanel", KEY_J: &"SagaPanel"}   ## M (Magazzino, solo da casa) la tiene storehouse_button.gd

var _player: Node
const WEAR_DIRS := ["res://data/items/wear/", "res://data/items/bags/"]
var _warmed := false   ## warm_up già fatto in questa sessione
var _worn_told := {}   ## oggetti per cui l'avviso «Quasi rotto» è già uscito
var _ready_told := {}  ## stazione → quando (ms) si è detto che ha finito
var _can_build := false   ## questa mappa ha il recinto: altrove il pulsante Costruisci non c'è
var _frozen: TextureRect   ## il mondo sfocato sotto i pannelli a tutto schermo (_update_freeze)
var _blur: SubViewport     ## dove si sfoca, una volta a ogni apertura…
var _photo: Texture2DRD    ## …la copia dell'ultimo fotogramma (_snapshot)
var _covered := false      ## c'è un pannello a tutto schermo, Cheat compreso

@onready var _attack: Button = %Attack
@onready var _gather: Button = %Gather
@onready var _inventory: Control = %InventoryPanel
@onready var _crafting: Control = %CraftingPanel
@onready var _settings: Control = %SettingsPanel
@onready var _build: Control = %BuildPanel
@onready var _cheat: Control = %CheatPanel
@onready var _loot: Control = %LootPanel
@onready var _station: Control = %StationPanel
## Pannelli che coprono lo schermo (il mondo 3D sotto si ferma) e tutti i pannelli, uno solo aperto alla volta.
@onready var _screens: Array[Control] = _with_new_panels([_inventory, _crafting, _settings, _loot, _station])
@onready var _panels: Array[Control] = _screens + ([_build, _cheat] as Array[Control])
## Finestre dentro un pannello: conferma di distruzione, elenco delle ricette.
@onready var _dialogs: Array[Control] = [_inventory.get_node(^"%DestroyDialog"), _loot.get_node(^"%DestroyDialog"), _station.get_node(^"%RecipeList"), %QuickSlots.picker, %HeroPanel.get_node(^"%AskForget"), _cheat.get_node(^"%Ask"), $Root/AskLeaveFire]
@onready var _quick: Array[ItemSlot] = %QuickSlots.slots
## Comandi e indicatori, tutto quello che nella scena viene prima dei pannelli: con un pannello a tutto schermo non si disegna.
@onready var _under: Array = [$Joystick] + $Root.get_children().slice(0, _inventory.get_index())


func _ready() -> void:
	for panel in _panels:
		panel.hide()
	%Cheat.visible = OS.is_debug_build()
	%Cheat.pressed.connect(_toggle.bind(_cheat, true))
	_build.visibility_changed.connect(_on_build_toggled)
	$Joystick.process_mode = PROCESS_MODE_ALWAYS   # con l'HUD fermo deve sapere lo stesso che il dito si è alzato
	visibility_changed.connect(func() -> void: if not visible: release_controls())
	%Backpack.pressed.connect(_toggle.bind(_inventory, true))
	%Crafting.pressed.connect(_open_crafting)
	%Settings.pressed.connect(_toggle.bind(_settings, true))
	%Build.pressed.connect(_toggle.bind(_build, true))
	%Minimap.enlarged.connect(_on_map_enlarged)
	%Hero.pressed.connect(open_panel.bind(&"HeroPanel"))
	%Saga.pressed.connect(open_panel.bind(&"SagaPanel"))
	GameEvents.notice.connect(%ItemToasts.show_message)
	GameEvents.station_ready.connect(_on_station_ready)
	for panel: Control in _screens + ([_cheat] as Array[Control]):
		panel.visibility_changed.connect(_update_freeze, CONNECT_DEFERRED)
	_cheat.section_shown.connect(_update_freeze, CONNECT_DEFERRED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		release_controls()


## Lascia Attacco, Raccogli e l'urlo: a HUD fermo o nascosto (mappa del mondo, pausa) il dito che si alza non arriva più, e il
## PG continuerebbe a colpire da solo. Un pulsante nascosto non emette `button_up` e non sente nemmeno la pressione dopo;
## spegnerlo un attimo sì.
func release_controls() -> void:
	if not _player:
		return
	for button: Button in [_attack, _gather, %GaldrButtons.button]:
		button.disabled = true
		button.disabled = false
	_player.release_buttons()
	_player.galdr.let_go()
	_refresh()


func _with_new_panels(known: Array[Control]) -> Array[Control]:
	for child in $Root.get_children():
		if child.is_in_group(ScreenPanel.GROUP):
			known.append(child)
	return known


## Apre un pannello nuovo dal nome del suo nodo e lo restituisce, per dirgli cosa mostrare.
func open_panel(panel_name: StringName) -> Control:
	var panel: Control = $Root.get_node(NodePath(panel_name))
	_toggle(panel, true)
	return panel


## Chiude quello che è aperto; vero se c'era qualcosa.
func close_panels() -> bool:
	var open := _panels.any(func(p: Control) -> bool: return p.visible)
	for panel in _panels:
		panel.hide()
	return open


## Indietro del telefono (main) ed Esc: chiude solo la finestra più in alto, prima quella dentro un pannello e poi il pannello;
## vero se c'era qualcosa.
func close_top_panel() -> bool:
	for window: Control in _dialogs + _panels:
		if window.is_visible_in_tree():
			window.hide()
			return true
	return false


func bind(player: Node) -> void:
	_player = player
	for button: Button in [_attack, _gather]:
		button.set_meta(TapSounds.SILENT, true)   # comandi di gioco: niente suono del tocco (TapSounds)
	_attack.button_down.connect(func(): player.attacking = true)
	_attack.button_up.connect(func(): player.attacking = false)
	_gather.button_down.connect(func(): player.gathering = true)
	_gather.button_up.connect(func():
		player.gathering = false
		_refresh())   # tenuto premuto restava visibile anche senza bersaglio: ora si può nascondere
	player.target_changed.connect(_refresh.unbind(1))
	player.inventory.changed.connect(_refresh)
	player.held_changed.connect(_refresh.unbind(1))
	player.enemy_target_changed.connect(%TargetBar.show_target)
	for node in $Root.get_children() + $Root/Play.get_children():   # pannelli, minimappa e pezzi dell'HUD
		if node.has_method(&"bind"):
			node.bind(player)
	player.container_opened.connect(_open_loot)
	player.health.died.connect(close_panels)       # da morto lo zaino è già svuotato: niente prese nell'attesa
	player.wear_changed.connect(_on_wear_changed)
	player.item_broken.connect(func(item: ItemData): %ItemToasts.show_notice(item, "Rotto", item.display_name))
	_crafting.crafted.connect(func(item: ItemData, quantity: int): %ItemToasts.show_item(item, quantity, "Creato"))
	_crafting.count_on(%Crafting)
	_inventory.storehouse_asked.connect(open_panel.bind(&"StorehousePanel"))
	_inventory.place_asked.connect(_place)
	_crafting.place_asked.connect(_place)
	_build.craft_asked.connect(func() -> void:
		_open_crafting()
		_crafting.open_tab(RecipeData.Category.HOME))
	player.gathered.connect(%ItemToasts.collect)
	GameEvents.looted.connect(%ItemToasts.mark_found)
	GameEvents.produced.connect(%ItemToasts.mark_found)
	player.tool_too_weak.connect(func(tool: ItemData): %ItemToasts.show_notice(tool, "Troppo duro",
			"Serve un'accetta migliore" if tool.tool_family == ItemData.ToolFamily.AXE else "Serve un piccone migliore"))
	_refresh()


## Nuova mappa caricata (main): la minimappa rifà il fondo e rilegge la base.
func show_map(map: GameMap) -> void:
	%Minimap.show_map(map)
	%HuntClock.follow(map.get_node_or_null(^"Hunt"))
	var plot := get_tree().get_first_node_in_group(&"base_plot")
	_can_build = plot != null and map.is_ancestor_of(plot)
	%Build.visible = _can_build and not _build.visible
	if not map.persistent:
		%Homecoming.leave()


## La mappa grande copre i pulsanti lì attorno: finché è aperta si fanno da parte.
func _on_map_enlarged(on: bool) -> void:
	for button: Button in [%Settings, %Build, %Cheat]:
		button.modulate.a = 0.0 if on else 1.0
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().has_group(&"overlay"):       # porta ad anelli, scelta fra i piani: tocchi e tasti sono di quella vista
		return
	if _is_tap(event) and _player and not _build.visible:
		_pick_target(event.position)
		return
	var key := event as InputEventKey
	if not key or key.echo or not _player:
		return
	if _build.visible and key.keycode not in [KEY_B, KEY_ESCAPE, KEY_I, KEY_TAB, KEY_C]:
		return
	var covered := _screens.any(func(p: Control) -> bool: return p.visible)   # sotto un pannello i tasti di gioco non contano
	if key.keycode == KEY_E:
		_player.gathering = key.pressed and not covered
		if not key.pressed:
			_refresh()
		return
	if key.keycode == KEY_SPACE:
		_player.attacking = key.pressed and not covered
		return
	if not key.pressed:
		return
	if PANEL_KEYS.has(key.keycode):
		var panel: Control = $Root.get_node(NodePath(PANEL_KEYS[key.keycode]))
		_toggle(panel, not panel.visible)
		return
	if key.keycode == KEY_TAB and [_loot, _station, %GardenPanel].any(func(p: Control) -> bool: return p.visible):
		close_panels()   # mentre si rovista o si usa una stazione o l'orto Tab chiude, non passa allo Zaino (I sì)
		return
	match key.keycode:
		KEY_I, KEY_TAB:
			_toggle(_inventory, not _inventory.visible)
		KEY_C:
			if _crafting.visible:
				_toggle(_crafting, false)
			else:
				_open_crafting()
		KEY_B:
			if _can_build:
				_toggle(_build, not _build.visible)
		KEY_F1:
			if OS.is_debug_build():
				_toggle(_cheat, not _cheat.visible)
		KEY_ESCAPE:
			if not close_top_panel():
				_toggle(_settings, true)
		KEY_0:
			if not covered:
				_player.hold_item(null)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			if not covered:
				%QuickSlots.use(key.keycode - KEY_1)


## Tocco (qualunque dito, anche col joystick tenuto) o clic sinistro sul mondo: i pulsanti dell'HUD lo prendono prima.
## Il clic che Godot finge da un tocco (DEVICE_ID_EMULATION) si salta: il tocco è già arrivato.
func _is_tap(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
			and click.device != InputEvent.DEVICE_ID_EMULATION


## Tocco su un nemico = lo aggancia; su un cadavere = il pulsante contestuale apre quello. Tocco altrove: niente (se un pulsante lasciasse passare il tocco
## si perderebbe il bersaglio scelto); quello scelto si perde allontanandosi (Player.lose_range).
func _pick_target(screen_pos: Vector2) -> void:
	var health := Targeting.at_screen(get_viewport(), screen_pos)
	if health:
		var again: bool = health == _player.enemy_target and Targeting.is_stranger(health)   # un viandante si lascia toccandolo ancora
		_player.set_enemy_target(null if again else health, true)
		return
	var loot := Targeting.container_at_screen(get_viewport(), screen_pos)
	if loot:
		_player.choose_container(loot)


## I pannelli a tutto schermo: mentre uno è aperto il mondo 3D non si disegna e dietro resta la foto sfocata dell'ultimo
## fotogramma; la pagina Grafica del Cheat no, mostra e misura il mondo vivo. Sul telefono il 3D sotto il pannello costava ~5 ms per niente
## (docs/optimization.md → «Pannelli aperti»). Il gioco intanto continua.
func _update_freeze() -> void:
	if not is_inside_tree():   # segnale rimandato arrivato a scena chiusa («Torna al titolo»)
		return
	var open: bool = _screens.any(func(p: Control) -> bool: return p.visible) or (_cheat.visible and not _cheat.shows_world)
	var covered: bool = open or _cheat.visible
	var vp := get_viewport()
	if covered and not _covered:   # da un pannello all'altro la foto resta quella di prima: l'ultimo fotogramma ha già il pannello
		if not _frozen:
			_make_frozen()
		_snapshot(vp.get_texture())
	_covered = covered
	for piece in _under:
		piece.visibility_layer = 0 if covered else 1   # non si disegnano ma restano «visibili»: chi li guarda non cambia idea
	%ItemToasts.stand_aside(covered)
	$Root/Play/BuffStrip.process_mode = PROCESS_MODE_DISABLED if covered else PROCESS_MODE_INHERIT   # un effetto nuovo si presenta quando lo si vede
	if open == vp.disable_3d:
		return
	if _frozen:   # chiusura senza un'apertura prima (3D spento da altri, es. le prove): non c'è foto da nascondere
		_frozen.visible = open
	vp.disable_3d = open
	%Announcer.visible = not open   # un annuncio già fuori si leggerebbe sopra il pannello: aspetta e riprende da dov'era
	%Announcer.process_mode = PROCESS_MODE_DISABLED if open else PROCESS_MODE_INHERIT


## Il fondo dei pannelli: una texture di BLUR_SIZE pixel ingrandita a tutto schermo, dove l'ultimo fotogramma si sfoca una volta sola.
func _make_frozen() -> void:
	var sheet := ColorRect.new()
	sheet.size = BLUR_SIZE
	sheet.material = ShaderMaterial.new()
	sheet.material.shader = preload("res://game/ui/hud/frozen_world.gdshader")
	_blur = SubViewport.new()
	_blur.size = BLUR_SIZE
	_blur.disable_3d = true
	_blur.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_blur.add_child(sheet)
	add_child(_blur)
	_frozen = TextureRect.new()
	_frozen.texture = _blur.get_texture()
	_frozen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_frozen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frozen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frozen.stretch_mode = TextureRect.STRETCH_SCALE
	_frozen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frozen)
	move_child(_frozen, 0)


## Copia l'ultimo fotogramma in `_photo` restando nella GPU, e la fa sfocare. Con get_image() la GPU si fermava ad aspettare la CPU:
## sul telefono 36 ms di scatto a ogni apertura (docs/optimization.md → «Scatti»).
func _snapshot(src: Texture2D) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:   # headless (prove): niente GPU, niente foto
		return
	var src_rd := RenderingServer.texture_get_rd_texture(src.get_rid())
	var fmt := rd.texture_get_format(src_rd)
	var size := Vector2i(fmt.width, fmt.height)   # pixel veri: sul telefono non sono quelli di src.get_size()
	if not _photo or Vector2i(_photo.get_size()) != size:   # prima volta o finestra cambiata: texture nuova, la vecchia si libera dopo
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		var old := _photo
		_photo = Texture2DRD.new()
		_photo.texture_rd_rid = rd.texture_create(fmt, RDTextureView.new())
		_blur.get_child(0).material.set_shader_parameter(&"frame", _photo)
		if old:
			rd.free_rid(old.texture_rd_rid)
	rd.texture_copy(src_rd, _photo.texture_rd_rid, Vector3.ZERO, Vector3.ZERO, Vector3(size.x, size.y, 1), 0, 0, 0, 0)
	_blur.render_target_update_mode = SubViewport.UPDATE_ONCE


func _exit_tree() -> void:
	get_viewport().disable_3d = false   # si torna al titolo con le Impostazioni aperte: il 3D non resta spento
	if _photo:
		_blur.get_child(0).material.set_shader_parameter(&"frame", null)
		RenderingServer.get_rendering_device().free_rid(_photo.texture_rd_rid)
		_photo = null


## Una volta per sessione, sotto la prima schermata di caricamento: apre un attimo i pannelli a tutto schermo e prova
## addosso al PG e alla sua copia nello Zaino tutti i vestiti del gioco, così la GPU prepara lì la loro grafica e non
## al primo tocco. Sul telefono la prima apertura dello Zaino bloccava ~1 s e il primo capo indossato ~0,3 s
## (docs/optimization.md → «Scatti»).
func warm_up() -> void:
	if _warmed:
		return
	_warmed = true
	var wear: Array[ItemData] = []
	for dir: String in WEAR_DIRS:
		for file in ResourceLoader.list_directory(dir):
			var item := load(dir + file) as ItemData
			if item and item.can_wear():
				wear.append(item)
	for panel: Control in [_inventory, _crafting, _settings]:
		_toggle(panel, true)
		if panel == _inventory:
			await _inventory.warm_preview(wear)
		for i in 3:
			await get_tree().process_frame
	_toggle(_inventory, false)
	var worn := {}
	for item in wear:
		worn[item.slot] = _player.equipment.get_item(item.slot)
	await _player.model.warm_wear(wear, worn)


## Apre (o chiude) un pannello a schermo intero; aperto uno, l'altro si chiude.
func _toggle(panel: Control, open: bool) -> void:
	if open and panel == _build and Raid.running(get_tree()):   # i muri di un assalto non si toccano: si costruisce dopo
		GameEvents.notice.emit(Raid.ICON, "Costruzione", "Non adesso: prima il fuoco")
		return
	for other in _panels:
		if other != panel:
			other.hide()
	%QuickSlots.picker.hide()
	panel.visible = open
	if open and _player:   # un pulsante tenuto premuto sotto il pannello non si lascerebbe più
		_player.attacking = false
		_player.gathering = false
		_player.galdr.let_go()


## Il PG si è chinato sul contenitore: si apre il Bottino (o, per una stazione, il suo pannello)
## e il pulsante tenuto premuto non lo riapre di continuo.
func _open_loot(loot: LootContainer) -> void:
	_player.gathering = false
	if loot is Interactable:                      # pietra runica, focolare, porta: ci pensa lui
		loot.use(_player)
		return
	if loot.get_parent() is Garden:
		open_panel(&"GardenPanel").open(loot.get_parent())
		return
	if loot.get_parent() is Woodcutter:           # la catasta sta nella scheda di chi la fa
		if Homestead.has_woodcutter():
			open_panel(&"FolkPanel").tell(Folk.person(Homestead.WOODCUTTER))
		else:
			GameEvents.notice.emit(Hearth.icon_of(loot.get_parent().get_meta(&"piece")), "Non c'è ancora nessuno", "Qualcuno vedrà il fuoco e verrà.")
		return
	if loot.get_parent() is CraftingStation:
		_toggle(_station, true)
		_station.open(loot.get_parent())
		return
	var body := loot.get_parent()
	if body.has_method(&"show_time") and body.show_time() > 0.0:   # roba rara: prima la si vede aprirsi, il pannello fermerebbe il 3D
		body.open_lid(true)
		await get_tree().create_timer(body.show_time(), false).timeout
		if not is_instance_valid(loot) or not is_inside_tree():
			return
		if _player.dead or not _player.can_process() or _panels.any(func(p: Control) -> bool: return p.visible):   # intanto è successo altro
			body.open_lid(false)
			return
	_toggle(_loot, true)                          # prima: chiudere il pannello toglie il contenitore
	_loot.open(loot)


## Crafting (pulsante e tasto C).
func _open_crafting() -> void:
	_toggle(_crafting, true)


## «Posa» (Crafting, Zaino): la Costruzione con l'arredo già in mano.
func _place(item: ItemData) -> void:
	_toggle(_build, true)
	if _build.visible:
		_build.take(item)


## Costruzione aperta o chiusa: via i comandi di gioco, PG fermo.
func _on_build_toggled() -> void:
	var on := _build.visible
	for node: CanvasItem in [$Joystick, $Root/Shade, $Root/Vitals, %Backpack, %Build, %Crafting, %Settings, %Attack, %QuickSlots, %Minimap, $Root/Play]:
		node.visible = not on
	%Build.visible = not on and _can_build
	%Cheat.visible = not on and OS.is_debug_build()
	if _player:
		_player.frozen = on
		release_controls()


## Una stazione della base ha finito: un avviso solo, e se riprende e finisce di nuovo entro READY_PAUSE si aggiorna quello.
## Davanti al suo pannello niente: lì si vede già.
func _on_station_ready(station: CraftingStation, item: ItemData, quantity: int) -> void:
	if _station.visible and _station.station == station:
		return
	var now := Time.get_ticks_msec()
	var again: bool = now - _ready_told.get(station.station, -READY_PAUSE) < READY_PAUSE
	if not again:
		_ready_told[station.station] = now
	%ItemToasts.show_ready(station.title, item, quantity, not again)


## Attrezzo, arma o vestito consumati sotto la soglia: un avviso solo, quando la passa (Player.WEAR_WARNING, docs/balance.md).
## Un vestito non si rompe: arrivato a zero lo dice un'altra volta, da lì dà la metà.
func _on_wear_changed(item: ItemData, left: float) -> void:
	_refresh()
	if item.can_wear() and left <= 0.0:
		%ItemToasts.show_notice(item, "Da riparare", "%s: dà la metà finché non si ripara, %s" % [item.display_name, Mending.where()])
	elif left <= _player.WEAR_WARNING and not item.id in _worn_told:
		_worn_told[item.id] = true
		%ItemToasts.show_notice(item, "Sta cedendo" if item.can_wear() else "Quasi rotto", "%s: resta il %d%%" % [item.display_name, ceili(left * 100.0)])
	elif left > _player.WEAR_WARNING:
		_worn_told.erase(item.id)


## Quello che resta all'arma o all'attrezzo del pulsante, per il suo arco (WearArc); -1 = niente che si consumi.
func _wear_of(item: ItemData) -> float:
	return _player.condition_of(item) if item and item.wears_out() else -1.0


func _refresh() -> void:
	# Con un'arma in mano il pulsante mostra solo la sua icona, grande; senza arma è un cerchio vuoto.
	var armed: bool = _player.can_attack()
	_attack.disabled = not armed
	_attack.icon = _player.held.icon if armed else null
	$Root/Attack/Wear.show_left(_wear_of(_player.held if armed else null))
	var tool: ItemData = _player.tool_for(_player.target)
	var by_hand: bool = (_player.target != null and _player.target.tool == null) or _player.container != null
	# Tenuto premuto non si nasconde (sotto il dito il tocco si perderebbe): si nasconde quando si lascia.
	# Attrezzo troppo debole per il nodo: pulsante spento con la sua icona, il tocco dà l'avviso «Serve un … migliore».
	var weak: ItemData = _player.weak_tool_for(_player.target) if tool == null and not by_hand else null
	var shown := tool != null or by_hand or weak != null
	_gather.visible = (shown or (_gather.visible and _player.gathering)) and not _build.visible
	_gather.modulate.a = 0.45 if weak else 1.0
	$Root/Gather/Wear.show_left(_wear_of(tool))
	if shown:
		var item: ItemData = tool if tool else weak
		var use := _player.container as Interactable
		%GatherVerb.text = use.verb if use and by_hand else ""
		var hand: Texture2D = LOCK_ICON if _player.container and _player.container.locked else HAND_ICON
		_gather.icon = use.icon if use and use.icon and (_player.target == null or _player.target.tool == null) else hand if by_hand else (item.icon if item.icon else _player.target.tool.icon)   # oggetto senza icona ancora: quella della famiglia
	if not _gather.visible:
		_player.gathering = false  # il bersaglio è sparito sotto il dito: button_up potrebbe non arrivare
