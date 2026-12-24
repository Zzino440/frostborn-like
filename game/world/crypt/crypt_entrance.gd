class_name CryptEntrance
extends StaticBody3D
## La scala che scende in una cripta (docs/dungeon.md → «Cripte»): un tumulo basso con la porta aperta fra due pietre dritte. Ce la mette
## CryptLog, fra i luoghi unici della terra. Si scende con un buio breve: la terra si ferma com'è e la cripta si apre lontano, dentro la
## stessa mappa; risalendo si è di nuovo qui davanti, e fuori non è cambiato niente.

const CRYPT := "res://game/world/crypt/crypt.tscn"
const FAR := Vector3(0.0, 0.0, 400.0)  ## dove si costruisce
const FADE := 0.4
const NOTICED := 9.0                   ## metri a cui ci si accorge della scala
const SHIELD := 3.0                    ## secondi senza danni dopo essere scesi o risaliti
const ICON := preload("res://assets/third_party/game_icons/stairs_goal.svg")

var crypt: Crypt                       ## null finché non si scende la prima volta; poi dorme e aspetta

var _land: GameMap
var _props: ZoneProps
var _below := Node.new()               ## sotto la mappa ma fuori dai suoi Node3D: mostrarla o nasconderla non tocca la cripta
var _slept: Array[Array] = []          ## quello che si è fermato della terra: nodo, process_mode, visibile
var _dark := ColorRect.new()
var _moving := false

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


func _exit_tree() -> void:
	if crypt == null and not _below.is_inside_tree():
		_below.queue_free()


## Passandoci vicino ci si accorge della scala: da qui la mappa del mondo ne sa qualcosa.
func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player and player.global_position.distance_squared_to(global_position) < NOTICED * NOTICED:
		set_physics_process(false)
		if _props.place:
			CryptLog.find(_props.place)
		GameEvents.notice.emit(ICON, "Una cripta", "Una scala scende sotto le pietre")


func go_down(player: Node3D) -> void:
	if _moving:
		return
	await _cover(player)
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
	crypt.reopen()
	_arrive(player, crypt)
	if screen:
		await screen.cover(crypt, player)
	await _uncover(player)


func come_up() -> void:
	if _moving:
		return
	var player := crypt.visitor()
	await _cover(player)
	crypt.wear_dark(false)
	crypt.remove_from_group(&"game_map")
	crypt.hide()
	crypt.process_mode = Node.PROCESS_MODE_DISABLED
	_wake_up()
	if _props.place:
		Seasons.show_snow(Seasons.snow_at(_props.place))
	_arrive(player, _land)
	var out := _step.global_position
	var height := Ground.height(_land.terrain.data, out)
	player.global_position = Vector3(out.x, (height if is_finite(height) else out.y) + 0.1, out.z)
	player.visual.global_rotation.y = global_rotation.y + PI      # dà le spalle alla porta
	_snap_camera()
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
	_land.remove_from_group(&"game_map")   # avvisi a terra, nemici e anelli chiedono la mappa a questo gruppo


func _wake_up() -> void:
	for entry in _slept:
		if is_instance_valid(entry[0]):
			entry[0].process_mode = entry[1]
			if entry[0] is Node3D:
				entry[0].visible = entry[2]
	_slept.clear()
	for node in _land.get_children():
		if node is MusicPlayer:
			node.set_silenced(false)
	_land.add_to_group(&"game_map")


# --- il buio ---------------------------------------------------------------------------------------------------------------------

func _cover(player: Node3D) -> void:
	_moving = true
	player.frozen = true
	player.shield(INF)
	await _fade(1.0)


func _uncover(player: Node3D) -> void:
	for i in 4:                            # la minimappa riprende la terra dall'alto in due fotogrammi: sotto il buio
		await get_tree().process_frame
	player.frozen = false
	player.shield(SHIELD)
	_moving = false
	await _fade(0.0)


## Il tween è dell'albero e non di questo nodo, che mentre si è sotto sta fermo con la terra.
func _fade(to: float) -> void:
	var tween := get_tree().create_tween()
	tween.tween_property(_dark, ^"modulate:a", to, FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
