class_name CryptEntrance
extends StaticBody3D
## La porta di una cripta (docs/dungeon.md → «Gli ingressi»): una scala che scende in una trincea scavata davvero nel terreno, e in fondo un
## buio da cui sale un chiarore freddo. Qui c'è quello che è uguale per tutte; ogni terra ha la sua forma, in una scena che eredita da
## questa (game/world/crypt/entrances/). Ce la mette CryptLog, fra i luoghi unici della terra: sempre con la bocca verso la camera e sui
## metri interi, perché la scala combaci coi vertici del terreno (ZoneProps._settle_site).
## Si scende camminando, dal pulsante o arrivando alla porta: la terra si ferma com'è e la cripta si apre lontano, dentro la stessa mappa;
## risalendo si esce dalla stessa porta, e fuori non è cambiato niente.

const CRYPT := "res://game/world/crypt/crypt.tscn"
const FAR := Vector3(0.0, 0.0, 400.0)  ## dove si costruisce
const FADE := 0.4
const NOTICED := 9.0                   ## metri a cui ci si accorge della scala, e i fuochi prendono
const SHIELD := 3.0                    ## secondi senza danni dopo essere scesi o risaliti
const ICON := preload("res://assets/ui/icons/ui_stairs.tres")
## La terra sotto la scala, metro per metro verso nord, nelle tre colonne di vertici in mezzo (PIT in tools/blender/barrow_kit/mouths.py).
const PIT := {1: -0.9, 0: -1.35, -1: -1.65, -2: -2.3}
const FLAT := Vector2(4.0, 8.0)        ## metri dall'imbocco: fin dove il suolo è in piano, e dove torna quello di prima
const REACH := 9
const DOOR := Vector2(-0.45, -2.2)     ## z fra cui chi ha sceso la scala da sé è arrivato alla porta
const TOP := Vector3(0.0, 0.0, 1.9)    ## in cima alla scala
const FOOT := Vector3(0.0, -1.0, -0.8) ## davanti alla porta, in fondo
const INSIDE := Vector3(0.0, -1.0, -1.6)
const PACE := 1.9                      ## m/s di chi scende e risale
const COLD := Color(0.2, 0.55, 1.0)    ## il fuoco dei morti (docs/world.md → «Il fuoco»)
const CATCH := 1.6                     ## secondi perché prenda quando ci si avvicina, o muoia
const LIGHT := 0.9
## I gruppi che qualcuno scorre mentre si gioca, o di cui prende il primo: chi dorme non ci sta. Prima, sotto, si passavano ancora in
## rassegna i nemici e i segnalini di sopra, e il cielo era quello della terra: addosso al PG continuava a nevicare.
const CROWDS: Array[StringName] = [Targeting.GROUP, Targeting.STRANGERS, &"enemies", LootContainer.GROUP, MapMarker.GROUP, BitingCold.FIRES,
		&"ambience", AmbiencePlayer.GROUP]

@export var hill := Vector4(4.2, 2.0, 4.0, -2.9)       ## il rialzo dietro la porta: metri di lato, altezza, metri in fondo, z del centro (GROUNDS)
@export_range(0, 4) var hill_ground := 0               ## texture del suolo sul rialzo (0 erba, 2 sottobosco, 3 ghiaia, 4 roccia)
@export_range(0, 4) var path_ground := 1               ## …e di quello calpestato davanti (1 terra)
@export var path_tint := Color.WHITE

var crypt: Crypt                       ## null finché non si scende la prima volta; poi dorme e aspetta

var _land: GameMap
var _props: ZoneProps
var _below := Node.new()               ## sotto la mappa ma fuori dai suoi Node3D: mostrarla o nasconderla non tocca la cripta
var _slept: Array[Array] = []          ## quello che si è fermato della terra: nodo, process_mode, visibile
var _away: Array = []                  ## (nodo, gruppo) della terra tolti dal gioco mentre si è sotto
var _crypt_away: Array = []            ## …e della cripta mentre si è sopra
var _dark := ColorRect.new()
var _moving := false
var _near := false                     ## il PG se n'è accorto: i fuochi ardono
var _fires := BarrowAir.new()          ## fuochi, scintille e il fiato freddo della porta, in una draw call
var _levels: Array[Vector2] = []       ## di ognuno: numero, e forza quando arde
var _light := OmniLight3D.new()
var _mats: Array[ShaderMaterial] = []
var _burning := 0.0
var _ground := Color.WHITE             ## la tinta del terreno qui attorno: la terra e le zolle del modello la prendono, e non si vede dove finiscono

@onready var _use: Interactable = $Way/Loot
@onready var _step: Marker3D = $Doorstep


func _ready() -> void:
	_props = get_parent().get_parent() as ZoneProps
	_land = _props.get_parent() as GameMap
	_below.name = "Below"
	_land.add_child.call_deferred(_below)
	var layer := CanvasLayer.new()
	layer.layer = 89                       # sotto la schermata di caricamento
	_below.add_child(layer)
	_dark.color = Color.BLACK
	_dark.modulate.a = 0.0
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_dark)
	_use.used.connect(go_down)
	_harden()
	_lay_fires()


# --- il posto nella terra ----------------------------------------------------------------------------------------------------------

## Il rialzo dietro la porta, in metri sopra il piano (la stessa formula di Mouth.hill in tools/blender/barrow_kit/mouths.py).
func mound(x: float, z: float) -> float:
	return hill.y * (1.0 - smoothstep(0.2, 1.0, Vector2(x / hill.x, (z - hill.w) / hill.z).length()))


## Spiana davanti, alza il rialzo e scava la scala, prima che ci cresca e ci si appoggi qualcosa (ZoneProps). Ritorna la quota della soglia.
func shape_ground(data: Terrain3DData, at: Vector3) -> float:
	var level := 0.0
	_ground = Color.BLACK
	for x in range(-2, 3):
		for z in range(1, 5):
			level += data.get_height(at + Vector3(x, 0.0, z)) / 20.0
			_ground += data.get_color(at + Vector3(x * 2, 0.0, z * 2 - 5)) / 20.0
	for x in range(-REACH, REACH + 1):
		for z in range(-REACH, REACH + 1):
			var p := at + Vector3(x, 0.0, z)
			var natural := data.get_height(p)
			if not is_finite(natural):
				continue
			var k := 1.0 - smoothstep(FLAT.x, FLAT.y, Vector2(x, z - 1.0).length())
			data.set_height(p, level + PIT[z] if absi(x) <= 1 and PIT.has(z) else lerpf(natural, level, k) + mound(x, z))
			_tread(data, p, x, z)
	return level


## Il suolo del rialzo, e quello calpestato attorno all'imbocco e verso chi arriva, coi bordi mossi; sotto la scala è buio. Il manto del
## modello cambia suolo negli stessi punti: la formula è anche in `trodden` (tools/blender/barrow_kit/mouths.py).
func _tread(data: Terrain3DData, p: Vector3, x: int, z: int) -> void:
	var stir := 0.35 * sin(x * 2.7 + z * 1.3) + 0.25 * sin(z * 3.1 - x * 0.8)
	var way := (1.0 - smoothstep(0.9, 2.1, absf(x - 0.5 * sin(z * 0.8 - 1.6)) + stir)) * (1.0 - smoothstep(4.0, 8.0, z + stir)) * float(z > 0)
	var rim := 1.0 - smoothstep(1.4, 2.8, Vector2(x, maxf(absf(z - 0.8) - 1.2, 0.0)).length() + stir)
	var trod := maxf(way, rim)
	var high := smoothstep(0.02, 0.25, mound(x, z) / maxf(hill.y, 0.01) + stir * 0.1)
	if trod > high:
		_paint(data, p, path_ground, trod)
	elif high > 0.0:
		_paint(data, p, hill_ground, high)
	var c := data.get_color(p)
	var shade := 0.35 if absi(x) <= 1 and PIT.has(z) else 1.0 - 0.18 * trod
	data.set_color(p, Color(c.r * lerpf(1.0, path_tint.r, trod) * shade, c.g * lerpf(1.0, path_tint.g, trod) * shade, c.b * lerpf(1.0, path_tint.b, trod) * shade, c.a))


## `id` sopra quello che si vede adesso: un vertice tiene due texture, quella di sotto diventa la più forte delle due che c'erano.
static func _paint(data: Terrain3DData, p: Vector3, id: int, k: float) -> void:
	data.set_control_base_id(p, data.get_control_overlay_id(p) if data.get_control_blend(p) > 0.5 else data.get_control_base_id(p))
	data.set_control_overlay_id(p, id)
	data.set_control_blend(p, k)


func _exit_tree() -> void:
	if crypt == null and not _below.is_inside_tree():
		_below.queue_free()


## Passandoci vicino ci si accorge della scala, e i fuochi prendono: da qui la mappa del mondo ne sa qualcosa. Chi scende la scala da sé
## entra arrivando alla porta.
func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null or _moving:
		return
	var at := to_local(player.global_position)
	if not _near and at.length_squared() < NOTICED * NOTICED:
		_near = true
		_burn(1.0)
		if _props.place:
			CryptLog.find(_props.place)
		GameEvents.notice.emit(ICON, "Una cripta", "Una scala scende sotto le pietre")
	if absf(at.x) < 1.0 and at.z < DOOR.x and at.z > DOOR.y and at.y < -0.5 and player.is_free():
		go_down(player)


# --- i fuochi dei morti ------------------------------------------------------------------------------------------------------------

## Quello che del modello ferma chi cammina, oltre alla scala: i nodi vuoti `Solid…`, con la misura nella scala (raggio e altezza).
func _harden() -> void:
	for spot: Node3D in find_children("Solid*", "Node3D", true, false):
		var hit := CollisionShape3D.new()
		hit.shape = CylinderShape3D.new()
		hit.shape.radius = spot.scale.x
		hit.shape.height = spot.scale.y
		hit.position = to_local(spot.global_position)
		add_child(hit)


## Uno per ogni nodo vuoto `Fire…` del modello, e l'aria fredda che esce strisciando dalla porta.
func _lay_fires() -> void:
	_fires.material_override = Fire.open_air()
	_fires.margin = 4.0
	add_child(_fires)
	for i in 4:
		_levels.append(Vector2(_fires.put(BarrowAir.Kind.PUFF, Vector3(0.35 * sin(i * 2.4), -0.75, -0.9 + 0.3 * i), Vector2.ONE * 1.5,
				Color(0.42, 0.56, 0.7, 0.3), 0.0, 1.1, i / 4.0), 0.3))
	for spot: Node3D in find_children("Fire*", "Node3D", true, false):
		var at := to_local(spot.global_position)
		var big: float = spot.scale.x
		_levels.append(Vector2(_fires.put(BarrowAir.Kind.FLAME, at, Vector2(0.3, 0.7) * big, COLD, 0.0, 0.55), 1.0))
		for n in 2:
			_levels.append(Vector2(_fires.put(BarrowAir.Kind.EMBER, at + Vector3.UP * 0.2, Vector2.ONE * 0.05, COLD, 0.0, 0.12), 1.4))
	_light.light_color = Color(0.42, 0.7, 1.0)
	_light.omni_range = 4.5
	_light.position = Vector3(0.0, 0.35, -0.2)
	add_child(_light)
	for piece: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var own := piece.get_active_material(0) as ShaderMaterial
		if own and own.shader.resource_path.ends_with("crypt_mouth.gdshader"):
			var c := (_ground * _props.ground_tint).clamp().srgb_to_linear()
			own.set_shader_parameter(&"ground_color", Vector3(c.r, c.g, c.b))
			own.set_shader_parameter(&"ground_level", global_position.y)
			_mats.append(own)
	_show_burning(0.0)


func _burn(to: float) -> void:
	if CryptLog.seen == CryptLog.Seen.CLEARED:       # chi stava sotto riposa: resta appena un filo di chiarore
		to *= 0.12
	create_tween().tween_method(_show_burning, _burning, to, CATCH).set_trans(Tween.TRANS_SINE)


func _show_burning(level: float) -> void:
	_burning = level
	for item in _levels:
		_fires.set_level(int(item.x), item.y * level if level > 0.2 else 0.0)
	_light.visible = level > 0.01
	_light.light_energy = LIGHT * level
	for mat in _mats:
		mat.set_shader_parameter(&"awake", level)


# --- giù e su ------------------------------------------------------------------------------------------------------------------------

func go_down(player: Node3D) -> void:
	if _moving:
		return
	await _walk_in(player)
	var screen := LoadingScreen.of(self) if crypt == null else null   # la prima volta va costruita
	if screen:
		await screen.raise()
	_put_to_sleep()
	Seasons.show_snow(0.0)
	if crypt == null:
		crypt = (load(CRYPT) as PackedScene).instantiate()
		crypt.land = _props.place
		crypt.might = _props.enemy_might
		crypt.position = FAR
		_below.add_child(crypt)
		crypt.exit_reached.connect(come_up)
	else:
		crypt.process_mode = Node.PROCESS_MODE_INHERIT
		crypt.show()
		crypt.add_to_group(&"game_map")
		BarrowRoom.bring_back(_crypt_away)
	_arrive(player, crypt)
	if screen:
		await screen.cover(crypt, player)
	crypt.walk_in()
	await _uncover(player)


func come_up() -> void:
	if _moving:
		return
	var player := crypt.visitor()
	_hold(player)
	_dark.color = _daylight()              # verso la luce, non nel buio
	crypt.walk_out()
	await _fade(1.0)
	crypt.wear_dark(false)
	crypt.remove_from_group(&"game_map")
	crypt.hide()
	crypt.process_mode = Node.PROCESS_MODE_DISABLED
	_crypt_away = _clear_out(crypt)
	_wake_up()
	if _props.place:
		Seasons.show_snow(Seasons.snow_at(_props.place))
	_arrive(player, _land)
	player.global_position = to_global(FOOT) + Vector3.UP * 0.1
	player.visual.global_rotation.y = global_rotation.y + PI      # dà le spalle alla porta
	_snap_camera()
	if CryptLog.seen == CryptLog.Seen.CLEARED:
		_burn(1.0)
	player.lead(_step.global_position, PACE, 3.0)
	await _uncover(player)


## Il PG passa di là: niente bersagli rimasti indietro, minimappa e camera subito al posto nuovo.
func _arrive(player: Node3D, map: GameMap) -> void:
	player.target = null
	player.target_changed.emit(null)
	player.set_enemy_target(null)
	if map == crypt:
		crypt.enter(player)
		crypt.wear_dark(true)
	var hud := get_tree().current_scene.get_node_or_null(^"Hud") if get_tree().current_scene else null
	if hud:
		hud.show_map(map)
	_snap_camera()


func _snap_camera() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method(&"snap"):
		camera.call(&"snap")


# --- la terra che si ferma ------------------------------------------------------------------------------------------------------

## Tutto quello che c'è nella terra resta esattamente com'è: fermo e nascosto, un nodo alla volta (così un sacco che cade qui sotto,
## figlio della terra anche lui, si vede e si muove).
func _put_to_sleep() -> void:
	_slept.clear()
	for node in _land.get_children():
		if node == _below:
			continue
		if node is MusicPlayer:
			node.set_silenced(true)
			continue
		_slept.append([node, node.process_mode, not node is Node3D or node.visible])
		node.process_mode = Node.PROCESS_MODE_DISABLED
		if node is Node3D:
			node.hide()
		for loose: Node3D in node.find_children("*", "Node3D", true, false):      # chi sta sotto un nodo semplice (il vento, le scie delle armi) non si nasconde con lui
			if loose.visible and not loose.get_parent() is Node3D:
				_slept.append([loose, loose.process_mode, true])
				loose.hide()
	_away = _clear_out(_land)
	_land.remove_from_group(&"game_map")   # avvisi a terra, nemici e anelli chiedono la mappa a questo gruppo


func _wake_up() -> void:
	for entry in _slept:
		if is_instance_valid(entry[0]):
			entry[0].process_mode = entry[1]
			if entry[0] is Node3D:
				entry[0].visible = entry[2]
	_slept.clear()
	BarrowRoom.bring_back(_away)
	for node in _land.get_children():
		if node is MusicPlayer:
			node.set_silenced(false)
	_land.add_to_group(&"game_map")


## Toglie dai gruppi del gioco quello che sta sotto `root`; la cripta e quello che ci sta attorno, sotto la terra, restano. Ritorna che cosa,
## per `BarrowRoom.bring_back`.
func _clear_out(root: Node) -> Array:
	var out := []
	for group in CROWDS:
		for node in get_tree().get_nodes_in_group(group):
			if root.is_ancestor_of(node) and (root == crypt or not _below.is_ancestor_of(node)):
				node.remove_from_group(group)
				out.append([node, group])
	return out


# --- il buio ---------------------------------------------------------------------------------------------------------------------

## Scende coi suoi piedi, e il buio si chiude mentre arriva alla porta.
func _walk_in(player: Node3D) -> void:
	_hold(player)
	_dark.color = Color.BLACK
	if to_local(player.global_position).z > TOP.z - 0.4:
		await player.lead(to_global(TOP), PACE * 1.2, 1.2)
	player.lead(to_global(INSIDE), PACE, 2.5)
	await get_tree().create_timer(0.6).timeout
	await _fade(1.0, 0.7)
	player.lead(player.global_position, 0.0, 0.0)


func _hold(player: Node3D) -> void:
	_moving = true
	player.frozen = true
	player.shield(INF)


## Il chiarore di fuori, a quest'ora e con questo tempo.
func _daylight() -> Color:
	var sky := _land.get_node_or_null(^"Ambience")
	return Color(0.74, 0.78, 0.82).lerp(Color(0.03, 0.045, 0.07), sky.dark if sky else 0.0)


## La luce torna mentre cammina ancora: i comandi tornano quando si ferma.
func _uncover(player: Node3D) -> void:
	for i in 4:                            # la minimappa riprende la terra dall'alto in due fotogrammi: sotto il buio
		await get_tree().process_frame
	_fade(0.0, 0.8)
	await player.led()
	player.frozen = false
	player.shield(SHIELD)
	_moving = false


## Il tween è dell'albero e non di questo nodo, che mentre si è sotto sta fermo con la terra.
func _fade(to: float, seconds := FADE) -> void:
	var tween := get_tree().create_tween()
	tween.tween_property(_dark, ^"modulate:a", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
