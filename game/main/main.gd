extends Node3D
## Scena di avvio: tiene il personaggio, la camera e l'interfaccia, e carica la mappa in cui si trova (docs/world.md).
## Entrando nella nebbia ai bordi si apre la mappa del mondo: la mappa lasciata resta in memoria, ferma e nascosta (il
## plastico ha luce e cielo suoi), finché con «Torna» ci si rientra o con «Entra» si va altrove.
## Al riavvio si riparte da dove si giocava (`player.place` del salvataggio, docs/world.md → «Ripresa»): nella base dalla
## posizione salvata; chi ha chiuso in una zona riparte sulla mappa del mondo, fermo su quella zona con «Entra» già aperto
## (la zona non si salva: dietro c'è caricata nuova, «Entra» la rifà da capo).

@export var start_place: PlaceData = preload("res://data/places/place_base.tres")
@export var world_map_scene: PackedScene = preload("res://game/world/world_map/world_map.tscn")
@export var respawn_delay := 2.5       ## secondi dalla morte alla rinascita (il tempo dell'animazione di morte)
## Zaino di una partita nuova: vuoto, si parte a mani nude (docs/progression.md → «I primi dieci minuti»). Il corredo per
## provare armi e attrezzi sta nel menu cheat (F1).
@export var starter_items: Dictionary[ItemData, int] = {}

const RESPAWN_HEALTH := 1.0             ## quota di vita con cui si rinasce: intera, che da sola non torna
const RESPAWN_SHIELD := 3.0             ## secondi senza danni dopo la schermata della morte
const HEARTH_STEP := 1.8                ## metri dal focolare

var map: GameMap
var place: PlaceData
var _world_map: WorldMap
var _stay := 0.0                       ## secondi giocati in questa visita alla zona
var _day_counted := false              ## la giornata di questa visita è già passata («Torna» non la conta due volte)

@onready var _player: CharacterBody3D = $Player


func _ready() -> void:
	# Salvataggio dei progressi (SaveGame); `-- --new-game` lo ignora e lo sovrascrive.
	var data := {} if OS.get_cmdline_user_args().has("--new-game") else SaveGame.load_data()
	if data.is_empty():
		for item in starter_items:
			_player.inventory.add_item(item, starter_items[item])
	else:
		SaveGame.apply(_player, data)
	_player.stats.add_source(&"progress", Progress.stat)
	Progress.changed.connect(_player.stats.refresh)
	Progress.level_up.connect(func(_level: int) -> void: _player.update_max_health(true))
	SaveGame.apply_health(_player, data)   # dopo livello e rune: solo ora la vita massima è quella vera
	Seasons.changed.connect(func() -> void:   # «Torna» dalla mappa del mondo non ricarica la mappa: neve e cielo cambiano qui
		Seasons.show_snow(Seasons.snow_at(place))
		if map and map.terrain:
			map.get_node(^"Ambience").set_atmosphere(Seasons.atmosphere_at(place)))
	$Hud.bind(_player)
	_load_place(_saved_place(data))
	var pos: Array = data.get("player", {}).get("pos", [])
	if pos.size() == 2 and maxf(absf(pos[0]), absf(pos[1])) < map.get_node("MapEdge").fog_start:   # fuori: salvataggio
		var p := Vector3(pos[0], 0.0, pos[1])                                                      # di una base più grande
		var height := Ground.height(map.terrain.data, p)
		if is_finite(height):   # fuori dal terreno (NaN): resta al punto di partenza
			_player.global_position = Vector3(p.x, height + 0.1, p.z)
	SaveGame.track(_player)
	_player.health.died.connect(_on_player_died)
	$Camera.snap()
	if data.is_empty():
		SaveGame.save()   # primo avvio o partita nuova: il file c'è subito
	await $LoadingScreen.cover(map, _player)
	if not map.persistent:
		_show_world_map(true)
	else:
		GameEvents.place_entered.emit(place)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back.call_deferred()   # a notifica finita: chiudere la mappa del mondo sposta dei nodi
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT when OS.has_feature("mobile"):
			_set_away(true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN when OS.has_feature("mobile"):
			_set_away(false)


## Telefono: una chiamata, un'altra app, la tendina delle notifiche. Il gioco sta fermo e zitto finché non si torna (a salvare
## pensa SaveGame); col PC no, si guarda il gioco mentre si lavora nell'editor.
func _set_away(on: bool) -> void:
	get_tree().paused = on
	Settings.set_silent(on)
	if on:
		_player.halt()   # il dito non è più sullo schermo: il rilascio non arriva


## Indietro del telefono (da solo non chiude mai il gioco: `quit_on_go_back` è spento nel progetto): chiude la finestra più in
## alto; se non ce n'è, durante il gioco apre le Impostazioni. Le viste a tutto schermo che non sono pannelli dell'HUD (porta ad
## anelli, scelta fra i piani) stanno nel gruppo `overlay` e rispondono loro.
func _go_back() -> void:
	if $LoadingScreen.visible:
		return
	var overlay := get_tree().get_first_node_in_group(&"overlay")
	if _world_map:
		_world_map.go_back()
	elif overlay:
		overlay.call(&"go_back")
	elif not $Hud.close_top_panel():
		$Hud.open_panel(&"SettingsPanel")


func _process(delta: float) -> void:
	if map and not _world_map and not _player.dead:
		_stay += delta


## La giornata passa uscendo da una zona dopo Seasons.MIN_STAY secondi, o morendoci: una volta sola a visita
## (docs/progression.md → «Il giro»).
func _end_day(died: bool) -> void:
	if place.difficulty == PlaceData.Difficulty.NONE or _day_counted or (not died and _stay < Seasons.MIN_STAY):
		return
	_day_counted = true
	Seasons.pass_day()


## Mappa del salvataggio: solo PlaceData sotto res://data/places/ con una mappa da caricare, altrimenti la base.
func _saved_place(data: Dictionary) -> PlaceData:
	var p := str(data.get("player", {}).get("place", "")).simplify_path()
	var saved := load(p) as PlaceData if p.begins_with("res://data/places/") and ResourceLoader.exists(p) else null
	return saved if saved and Progress.is_open(saved) else start_place


## Debug (menu cheat «Torna alla base»): da qualunque mappa, anche dalla mappa del mondo, al punto di partenza della base.
func go_home() -> void:
	if _world_map:
		_close_world_map()
		_set_playing(true)
	if place != start_place:
		_player.target = null
		_player.target_changed.emit(null)
		_player.set_enemy_target(null)
		SaveGame.remember()
		$World.remove_child(map)
		map.queue_free()
		_load_place(start_place)
		GameEvents.place_entered.emit(place)
		$LoadingScreen.cover(map, _player)
	else:
		map.enter(_player)
	$Camera.snap()
	SaveGame.save_soon()


## Debug: H = colpo da 20 al PG (nulla lo colpisce ancora), per provare vita e protezione dei vestiti.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key and key.pressed and not key.echo and key.keycode == KEY_H:
		var health: Health = _player.health
		var before := health.health
		health.damage(20.0, _player.global_position)
		print("Colpo da 20: danno %.1f (difesa %.0f, riduzione %.0f%%), vita %.1f / %.0f" % [before - health.health,
				health.defense, health.damage_reduction * 100.0, health.health, health.max_health])


## Morte del PG: lo zaino resta in un sacco dov'è caduto (DeathSacks, salvato subito: chiudere il gioco non cambia niente), vestiti
## e arma in mano restano addosso; dopo l'animazione lo schermo si fa scuro, sotto si carica la base e si rinasce accanto al
## focolare con RESPAWN_HEALTH della vita. Finché la schermata è aperta il PG non si tocca.
func _on_player_died() -> void:
	GameEvents.player_died.emit(place)
	var lost: Array = DeathSacks.drop(_player, place)
	SaveGame.save()
	await get_tree().create_timer(respawn_delay).timeout
	if _world_map:   # aperta prima della morte (tasto H): la base si caricherebbe sotto il plastico
		_close_world_map()
		_set_playing(true)
	_end_day(true)
	_show_death(place, lost)
	await get_tree().process_frame   # prima si vede lo schermo scuro, poi si carica
	if place != start_place:
		_player.target = null
		_player.target_changed.emit(null)
		_player.set_enemy_target(null)
		SaveGame.remember()
		$World.remove_child(map)
		map.queue_free()
		_load_place(start_place)
	else:
		map.enter(_player)
	_stand_by_hearth()
	_player.health.reset()
	_player.health.health *= RESPAWN_HEALTH
	_player.health.health_changed.emit(_player.health.health, _player.health.max_health)
	$Camera.snap()
	GameEvents.player_respawned.emit()
	SaveGame.save_soon()


## Schermata della morte: chiusa (pulsante, Esc o indietro) si riprende a giocare, con uno scudo breve.
func _show_death(fell: PlaceData, lost: Array) -> void:
	var panel: ScreenPanel = $Hud.open_panel(&"DeathPanel")
	panel.tell(fell, lost, _player.power())
	_player.frozen = true
	_player.shield(INF)
	panel.hidden.connect(func() -> void:
		_player.frozen = false
		_player.shield(RESPAWN_SHIELD), CONNECT_ONE_SHOT)


## Si rinasce davanti al focolare (gruppo `hearth`, un nodo della base); finché non c'è, alla partenza.
func _stand_by_hearth() -> void:
	for fire: Node3D in get_tree().get_nodes_in_group(&"hearth"):
		if map.is_ancestor_of(fire):
			var away: Vector3 = _player.global_position - fire.global_position
			away.y = 0.0
			var p := fire.global_position + (away.normalized() if away.length() > 0.1 else Vector3.BACK) * HEARTH_STEP
			_player.global_position = Vector3(p.x, Ground.height(map.terrain.data, p) + 0.1, p.z)
			_player.visual.rotation.y = atan2(away.x, away.z)   # guarda il fuoco
			return


func _load_place(where: PlaceData) -> void:
	place = where
	_stay = 0.0
	_day_counted = false
	map = where.map_scene.instantiate()
	ZoneRules.prepare(map, where)   # stagione, visite, saga: prima che la zona si disponga a caso
	$World.add_child(map)
	SnowSkin.apply(map)
	map.lay_snow()
	Seasons.show_snow(Seasons.snow_at(where))
	if map.terrain:   # all'aperto; resta quella finché non si carica un'altra mappa
		map.get_node(^"Ambience").set_atmosphere(Seasons.atmosphere_at(where))
	map.enter(_player)
	DeathSacks.place(map, where, (map as Barrow).rooms[0].to_global(Vector3(0.0, 0.0, -2.0)) if map is Barrow else Vector3.INF)   # tumulo: in fondo alla scala
	if not map.persistent:   # zone: 5 s senza danni appena entrati (lo scudo parte quando il PG si muove, dopo il caricamento)
		_player.shield()
	map.exit_reached.connect(_on_exit_reached)
	$Hud.show_map(map)
	SaveGame.save_position = map.persistent   # posizione salvata solo nella base
	SaveGame.place = where.resource_path


## Nella nebbia: la segnalazione arriva da un'area di fisica, il cambio si fa dopo.
func _on_exit_reached() -> void:
	var raid := map.get_node_or_null(^"Raid")
	if not _world_map and (not raid or raid.lets_leave()):   # nel mezzo di un assalto prima si chiede
		_open_world_map.call_deferred()


func _open_world_map() -> void:
	var p := _player.global_position
	# Rientrando nella fisica (Torna, Entra) l'area d'uscita può segnalare il PG anche se ormai è dentro: conta dov'è.
	# Un tumulo non ha nebbia ai bordi: se dice che si esce, si esce. Morto non esce: sta per rinascere nella base.
	var edge := map.get_node_or_null(^"MapEdge")
	if _world_map or _player.dead or (edge and maxf(absf(p.x), absf(p.z)) < edge.exit_at - 2.0):
		return
	# Fermo al bordo ma a metà di un gesto (un cadavere da aprire, un colpo) o con un pannello davanti non sta uscendo: il
	# bordo lo richiama ogni mezzo secondo finché resta lì.
	if edge and (not _player.is_free() or get_viewport().disable_3d):
		return
	_show_world_map(false)


## `resumed`: al riavvio dopo una chiusura in zona, con la modale del luogo già aperta.
func _show_world_map(resumed: bool) -> void:
	$Hud.close_panels()   # un pannello aperto terrebbe spento il 3D anche sul plastico
	_set_playing(false)
	_end_day(false)   # prima del plastico, che mostra la stagione nuova
	SaveGame.save_position = false
	SaveGame.save_soon()
	_world_map = world_map_scene.instantiate()
	_world_map.current = place
	_world_map.power = _player.power()
	_world_map.resumed = resumed
	_world_map.back_requested.connect(_on_world_map_back)
	_world_map.place_entered.connect(_on_place_entered)
	$World.add_child(_world_map)


## «Torna»: di nuovo nella mappa lasciata, un passo dentro dal bordo.
func _on_world_map_back() -> void:
	_close_world_map()
	map.enter_from_edge(_player)   # prima di riaccendere: dove era uscito l'area d'uscita scatterebbe di nuovo
	if not map.persistent:
		_player.shield()
	_set_playing(true)


## «Entra»: la mappa lasciata si toglie (lo stato della base resta in SaveGame) e si carica quella scelta.
func _on_place_entered(where: PlaceData) -> void:
	_close_world_map()
	_player.target = null
	_player.target_changed.emit(null)
	_player.set_enemy_target(null)
	SaveGame.remember()
	$World.remove_child(map)
	map.queue_free()
	_load_place(where)
	_set_playing(true)
	$Camera.snap()
	GameEvents.place_entered.emit(where)
	$LoadingScreen.cover(map, _player)
	SaveGame.save_soon()


func _close_world_map() -> void:
	var music: MusicPlayer = _world_map.get_node("Music")
	music.reparent(self)  # sfuma mentre il plastico sparisce
	music.fade_away()
	_world_map.queue_free()
	_world_map = null
	SaveGame.save_position = map.persistent


## Fuori dal gioco (mappa del mondo): mappa, PG e HUD fermi e nascosti (il PG esce anche dalla fisica).
func _set_playing(on: bool) -> void:
	var mode := PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	if not on:
		_player.halt()   # col pulsante ancora premuto o a metà schivata, «Torna» lo rimetterebbe subito fuori
	for node: Node in [map, _player, $Hud]:
		node.process_mode = mode
	# I suoni d'ambiente della mappa lasciata continuano sulla mappa del mondo (gli uccelli suonano attorno alla
	# camera attiva, cioè quella del plastico); la sua musica sfuma e si ferma lì dov'è, il plastico ha la sua.
	for audio: StringName in [&"Music", &"AmbientSound"]:
		var node := map.get_node_or_null(NodePath(audio))
		if node:
			node.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_ALWAYS
			if node is MusicPlayer:
				node.set_silenced(not on)
	_player.visible = on
	$Hud.visible = on
	for child in map.get_children():
		if child is Node3D:
			child.visible = on   # anche Ambience: il plastico ha luce e cielo suoi
	if on:
		$Camera.make_current()
