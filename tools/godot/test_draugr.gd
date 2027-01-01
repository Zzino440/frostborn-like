extends SceneTree
## Prova headless del draugr (docs/gameplay.md → «Secondo nemico: draugr»), messo nella base al posto dei lupi: clip dei
## pacchetti su un modello senza clip, postura ingobbita, vaga, ti vede, insegue più piano del PG (si scappa), due pugni
## per attacco (il secondo solo se ti trova ancora), il tuffo da media distanza, i colpi di spada giusti, cadavere con le ossa.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_draugr.gd
## Esce con 0 se tutto passa (riga finale `DRAUGR ok`), 1 altrimenti.

const SAVE := "user://test_draugr/character.json"
const DRAUGR := "res://game/world/enemies/draugr.tscn"
const SCRAP: ItemData = preload("res://data/items/resources/res_scrap_iron_base.tres")
const BONE: ItemData = preload("res://data/items/resources/res_bone_base.tres")
const SWORD: ItemData = preload("res://data/items/weapons/weapon_sword_steel.tres")
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
const IDLE := 0      ## Enemy.State
const CHASE := 1
const ATTACK := 2
const DEAD := 4
const WANDER := 5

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
	_main.map.get_node("FirstWolves").bring_back()   # partita nuova: i lupi arrivano solo alla prima arma
	var enemies: Node3D = _main.map.get_node("Enemies")
	var at: Vector3 = enemies.get_node("Wolf1").global_position
	for wolf in enemies.get_children():
		wolf.free()
	var draugr: Node3D = load(DRAUGR).instantiate()
	draugr.wander_pause = Vector2(0.5, 1.0)
	enemies.add_child(draugr)
	draugr.global_position = at
	draugr.home = at
	var home := at
	var inward := Vector3(-home.x, 0.0, -home.z).normalized()   # verso il centro della base: oltre il bordo si apre la mappa
	var away: Vector3 = home + inward * (draugr.data.detect_range + 6.0)
	away.y = _player.global_position.y
	_player.global_position = away
	await _frames(2)

	# 1. Clip dei pacchetti e postura
	var anim: AnimationPlayer = draugr._anim
	_check(anim.has_animation(draugr.clip_idle) and anim.has_animation(draugr.clip_dead) and anim.has_animation(&"enemy/attack"),
			"clip dei pacchetti e pugni sul modello")
	_check(anim.get_animation(draugr.clip_walk).loop_mode == Animation.LOOP_LINEAR, "camminata in loop")
	var skeleton: Skeleton3D = draugr.get_node("Model/Armature/GeneralSkeleton")
	anim.play(draugr.clip_idle, 0.0)
	anim.seek(0.5, true)
	var ahead: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin - skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	_check(ahead.z > 0.25 and skeleton.find_children("*", "SkeletonModifier3D", false).is_empty(),
			"postura ingobbita già nella clip: la testa %.0f cm davanti al bacino" % (ahead.z * 100.0))

	var worn := {}                                    # ognuno col suo corredo, cucito sullo stesso scheletro
	for i in draugr.guises.size():
		var other: Node3D = load(DRAUGR).instantiate()
		enemies.add_child(other)
		var bones: Node = other.get_node("Model/Armature/GeneralSkeleton")
		var guise: MeshInstance3D = bones.get_node_or_null(^"Guise")
		worn[guise.mesh if guise else null] = guise == null or (guise.skin != null and guise.get_node(guise.skeleton) == bones)
		other.free()
	_check(worn.size() == draugr.guises.size() and worn.values().all(func(sewn: bool) -> bool: return sewn),
			"%d draugr di fila, tutti diversi" % worn.size())

	# 2. Da solo vaga piano e resta vicino
	var states := {}
	var farthest := 0.0
	var walked := false
	for i in 60 * 12:
		await physics_frame
		_player.global_position = away
		states[draugr.state] = true
		walked = walked or (draugr.state == WANDER and anim.current_animation == draugr.clip_walk)
		farthest = maxf(farthest, _flat(draugr.global_position - home).length())
	_check(states.has(WANDER) and states.has(IDLE) and not states.has(CHASE), "vaga e si ferma, non ti vede (%s)" % [states.keys()])
	_check(walked and farthest <= draugr.wander_radius + 1.0, "vagando cammina, al massimo a %.1f m" % farthest)

	# 3. Ti vede e insegue più piano del PG
	var health: Node = _player.health
	var hits: Array = []
	health.damaged.connect(func(amount: float, _from: Vector3) -> void: hits.append([amount, Time.get_ticks_msec()]))
	var frame := [0]
	health.damaged.connect(func(_a: float, _f: Vector3) -> void: frame.append(Engine.get_physics_frames()))
	_place(draugr.global_position + Vector3(7.0, 0.0, 0.0))
	_only(draugr, &"punches")
	var top := 0.0
	var ran := false
	for i in 600:
		await physics_frame
		top = maxf(top, Vector2(draugr.velocity.x, draugr.velocity.z).length())
		ran = ran or anim.current_animation == draugr.clip_run
		if hits.size() >= 2:
			break
	_check(ran, "inseguendo corre")
	_check(top <= draugr.data.speed + 0.05 and top < _player.speed, "più lento del PG (%.2f m/s, PG %.1f)" % [top, _player.speed])

	# 4. Un attacco = due pugni uguali, a 1 s l'uno dall'altro; se te ne vai dopo il primo, il secondo non lo tira a vuoto
	var blow: float = draugr.data.attack.damage
	var punches: Resource = draugr.data.moves[0]
	_check(hits.size() == 2 and hits.all(func(h): return is_equal_approx(h[0], blow)), "due pugni da %.0f (%s)" % [blow, hits])
	if frame.size() >= 3:
		var gap: float = (frame[2] - frame[1]) / 60.0
		_check(absf(gap - punches.every) < 0.1, "secondo pugno dopo %.2f s (%.2f)" % [gap, punches.every])
	_check(anim.current_animation == &"enemy/attack", "pugni con la clip cotta (%s)" % anim.current_animation)
	health.reset()
	for i in 300:                          # comincia un'altra serie
		await physics_frame
		if draugr.state == ATTACK and draugr._moves._time < 0.05:
			break
	hits.clear()
	for i in 300:
		await physics_frame
		if not hits.is_empty():
			break
	_place(draugr.global_position + _flat(_player.global_position - draugr.global_position).normalized() * 5.0)
	await _frames(60)
	_check(hits.size() == 1 and draugr.state == CHASE, "andandosene dopo il primo, lascia perdere il secondo e insegue (%d, stato %d)" % [hits.size(), draugr.state])

	# 4b. Il tuffo: chi resta lo prende, chi si toglie di lato no
	for aside: bool in [false, true]:
		_only(draugr, &"lunge")
		health.reset()
		draugr.global_position = home      # i tuffi lo portano lontano, e oltre il bordo si apre la mappa
		_place(home + inward * 3.4)
		draugr.hold(0.2)                   # al suo posto prima di fermarlo: un tuffo già cominciato puntava dov'erano un attimo fa
		await _frames(12)
		hits.clear()
		draugr._cooldown = 0.0
		draugr._moves._ready_at.clear()
		for i in 300:
			await physics_frame
			if draugr.state == ATTACK:
				break
		var from: Vector3 = draugr.global_position
		_check(draugr.state == ATTACK and draugr.move_now().id == &"lunge", "da 3,4 m si tuffa")
		await _frames(30)
		if aside:
			_place(_player.global_position + _flat(_player.global_position - from).normalized().cross(Vector3.UP) * 1.4)
		await _frames(75)
		var lunge: Resource = draugr.data.moves[1]
		_check(hits.size() == (0 if aside else 1) and (aside or is_equal_approx(hits[0][0], lunge.damage)), "%s (%s)" % ["di lato lo si evita" if aside else "chi resta lo prende: %.0f" % lunge.damage, hits])
		_check(_flat(draugr.global_position - from).length() > (3.0 if aside else 1.0), "e fa %.1f m di slancio" % _flat(draugr.global_position - from).length())
		await _frames(120)
	draugr._moves._moves = draugr.data.moves

	# 5. Si scappa: il PG corre via a piena velocità e la distanza cresce
	health.reset()
	draugr.global_position = home
	_place(home + inward * 1.8)
	var dir := inward
	var d0 := _flat(_player.global_position - draugr.global_position).length()
	for i in 60 * 4:
		await physics_frame
		_player.global_position += dir * _player.speed / 60.0
	var d1 := _flat(_player.global_position - draugr.global_position).length()
	_check(d1 > d0 + 1.5, "scappando la distanza cresce (%.1f → %.1f m)" % [d0, d1])

	# 6. I colpi di spada giusti lo uccidono: cadavere con un osso, a volte un rottame
	_player.hold_item(SWORD)
	var swings := 0
	while draugr.health.is_alive() and swings < 6:
		var to: Vector3 = draugr.global_position - _player.global_position
		_player.global_position = draugr.global_position - _flat(to).normalized() * 1.2
		Melee.hit(_player, _flat(to), SWORD.attack)
		swings += 1
	var needed := ceili(draugr.data.max_health / SWORD.attack.damage)
	_check(swings == needed and draugr.state == DEAD, "%d colpi di spada lo uccidono (%d)" % [needed, swings])
	await _frames(120)
	_check(anim.assigned_animation == draugr.clip_dead, "clip di morte (%s)" % anim.assigned_animation)
	var loot: Node = draugr.get_node("Loot")
	_check(draugr.is_in_group(&"containers") and loot.inventory.get_item_count(BONE) == 1
			and loot.inventory.get_item_count(SCRAP) <= 1, "cadavere con un osso e al massimo 1 rottame di ferro")

	print("DRAUGR ok" if _fails == 0 else "DRAUGR %d errori" % _fails)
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


## Solo questa mossa.
func _only(foe: Node3D, id: StringName) -> void:
	foe._moves._moves = foe.data.moves.filter(func(m: Resource) -> bool: return m.id == id)


func _place(at: Vector3) -> void:
	var height: float = _main.map.terrain.data.get_height(at)
	_player.global_position = Vector3(at.x, height + 0.1, at.z)
	_player.velocity = Vector3.ZERO


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
