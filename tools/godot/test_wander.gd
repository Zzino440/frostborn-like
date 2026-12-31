extends SceneTree
## Prova headless del vagare a riposo dei nemici (Enemy, stato WANDER; docs/gameplay.md → «Secondo nemico: draugr»),
## fatta su un lupo della base con `wander_radius` acceso finché il draugr non ha il suo modello: cammina e si ferma
## restando vicino al suo punto, si accorge del PG anche vagando.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_wander.gd
## Esce con 0 se tutto passa (riga finale `WANDER ok`), 1 altrimenti.

const SAVE := "user://test_wander/character.json"
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
const IDLE := 0      ## Enemy.State
const CHASE := 1
const ATTACK := 2
const WANDER := 5
const RADIUS := 5.0

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	await _start()
	_main.map.get_node("FirstWolves").bring_back()   # partita nuova: arrivano solo alla prima arma
	var wolf: Node3D = _main.map.get_node("Enemies/Wolf1")
	wolf.wander_radius = RADIUS
	wolf.wander_pause = Vector2(0.5, 1.0)
	wolf._wander_in = 0.0
	var home: Vector3 = wolf.home
	# PG fuori dalla vista del lupo ma entro wake_range, verso il centro della base (oltre il bordo si apre la mappa del mondo)
	var inward := Vector3(-home.x, 0.0, -home.z).normalized()
	var away: Vector3 = home + inward * (wolf.data.detect_range + 6.0)
	away.y = _player.global_position.y
	_player.global_position = away

	var states := {}
	var farthest := 0.0
	for i in 60 * 20:
		await physics_frame
		_player.global_position = away
		states[wolf.state] = true
		farthest = maxf(farthest, Vector2(wolf.global_position.x - home.x, wolf.global_position.z - home.z).length())
	_check(states.has(WANDER) and states.has(IDLE), "vaga e si ferma (stati visti: %s)" % [states.keys()])
	_check(farthest > 0.5 and farthest <= RADIUS + 1.0, "resta vicino al suo punto (al massimo %.1f m, raggio %.0f)" % [farthest, RADIUS])
	_check(not states.has(CHASE), "non ti vede da lontano")

	# Vagando ti vede
	while wolf.state != WANDER:
		await physics_frame
	_check(wolf._anim.current_animation == wolf.clip_walk, "vagando cammina (%s)" % wolf._anim.current_animation)
	_player.global_position = wolf.global_position + Vector3(3.0, 0.0, 0.0)
	await _frames(5)
	_check(wolf.state in [CHASE, ATTACK], "vagando ti vede: insegue, o balza già da lì (stato %d)" % wolf.state)

	print("WANDER ok" if _fails == 0 else "WANDER %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")   # come il gioco: la schermata di caricamento cerca current_scene
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:   # schermata di caricamento: PG fuori dalla fisica
		await process_frame
	await _frames(10)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
