extends SceneTree
## Prova headless dell'orso (assets/creatures/bear/), messo nella base al posto dei lupi: clip, vaga, ti vede e ti
## corre dietro più svelto del PG, si alza e cala le zampe (il danno arriva al `windup`), la zampata si schiva
## togliendosi, si abbatte a colpi di spada, cadavere col bottino. Danno, vita e bottino si leggono da enemy_bear.tres.
## Carica e schianto, coi loro avvisi, sono in test_moves.gd.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_bear.gd
## Esce con 0 se tutto passa (riga finale `BEAR ok`), 1 altrimenti.

const SAVE := "user://test_bear/character.json"
const BEAR := "res://game/world/enemies/bear.tscn"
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
	var enemies: Node3D = _main.map.get_node("Enemies")
	_main.map.get_node("FirstWolves").bring_back()   # partita nuova: arrivano solo alla prima arma
	var home: Vector3 = enemies.get_node("Wolf1").global_position
	for wolf in enemies.get_children():
		wolf.free()
	var bear: Node3D = load(BEAR).instantiate()
	bear.wander_pause = Vector2(0.5, 1.0)
	enemies.add_child(bear)
	bear._moves._moves = bear.data.moves.filter(func(m: Resource) -> bool: return m.id == &"swipe")   # qui solo la zampata; carica e schianto stanno in test_moves.gd
	bear.global_position = home
	bear.home = home
	var inward := Vector3(-home.x, 0.0, -home.z).normalized()   # verso il centro della base: oltre il bordo si apre la mappa
	var away: Vector3 = home + inward * (bear.data.detect_range + 7.0)
	away.y = _player.global_position.y
	_player.global_position = away
	await _frames(2)

	# 1. Clip del modello e attacco cotto
	var anim: AnimationPlayer = bear._anim
	_check([bear.clip_idle, bear.clip_run, bear.clip_walk, bear.clip_dead, &"enemy/attack"].all(anim.has_animation), "clip: ferma, corsa, passo, morte, zampata")
	_check(anim.get_animation(bear.clip_run).loop_mode == Animation.LOOP_LINEAR, "galoppo in loop")
	_check(anim.get_animation(&"enemy/attack").length < bear.data.attack_interval, "la zampata finisce prima della successiva")

	# 2. Da solo vaga piano e resta vicino
	var states := {}
	var farthest := 0.0
	for i in 60 * 8:
		await physics_frame
		_player.global_position = away
		states[bear.state] = true
		farthest = maxf(farthest, _flat(bear.global_position - home).length())
	_check(states.has(WANDER) and not states.has(CHASE), "vaga e non ti vede (%s)" % [states.keys()])
	_check(farthest <= bear.wander_radius + 1.0, "resta vicino al suo punto (%.1f m)" % farthest)

	# 3. Ti vede, ti corre dietro più svelto del PG, si alza e cala: il danno all'istante giusto
	var health: Node = _player.health
	var hits: Array[float] = []
	health.damaged.connect(func(amount: float, _from: Vector3) -> void: hits.append(amount))
	_place(bear.global_position + inward * 8.0)
	var top := 0.0
	var ran := false
	var began := -1
	var due := 0.0                          # quanto ci mette stavolta: ogni tanto resta alzato di più
	var waited := 0
	for i in 600:
		await physics_frame
		top = maxf(top, _flat(bear.velocity).length())
		ran = ran or anim.current_animation == bear.clip_run
		if began < 0 and bear.state == ATTACK:
			began = i
			due = bear._moves.lead
		if not hits.is_empty():
			waited = i - began
			break
	_check(ran and top > _player.speed and top <= bear.data.speed + 0.05, "ti corre dietro a %.2f m/s (PG %.1f)" % [top, _player.speed])
	_check(hits.size() == 1 and is_equal_approx(hits[0], bear.data.attack.damage), "zampata da %.0f (%s)" % [bear.data.attack.damage, hits])
	_check(absf(waited / 60.0 - due) < 0.06 and due >= bear.data.windup and waited >= 42, "colpisce %.2f s dopo l'inizio (%.2f)" % [waited / 60.0, due])
	_check(anim.current_animation == &"enemy/attack", "con la clip cotta (%s)" % anim.current_animation)

	# 4. Mentre si alza ci si toglie: la zampata va a vuoto
	health.reset()
	await _attack_starts(bear)
	hits.clear()                            # quelli presi aspettando: può metterne due in fila
	await _frames(20)
	_place(bear.global_position + inward * 4.5)
	await _frames(60)
	_check(hits.is_empty(), "togliendosi mentre si alza la zampata va a vuoto (%s)" % [hits])

	# 5. La spada lo uccide coi colpi giusti: cadavere col bottino dei dati
	var killed: Array = []
	GameEvents.enemy_killed.connect(func(data: Resource, _who: Node) -> void: killed.append(data.id))
	health.reset()
	_player.hold_item(SWORD)
	var swings := 0
	while bear.health.is_alive() and swings < 40:
		var to: Vector3 = bear.global_position - _player.global_position
		_player.global_position = bear.global_position - _flat(to).normalized() * 1.4
		Melee.hit(_player, _flat(to), SWORD.attack)
		swings += 1
	var needed := ceili(bear.data.max_health / SWORD.attack.damage)
	_check(swings == needed and bear.state == DEAD, "%d colpi di spada lo uccidono (%d)" % [needed, swings])
	_check(killed == [&"enemy_bear"], "annunciato chi è morto (%s)" % [killed])
	await _frames(150)
	_check(anim.assigned_animation == bear.clip_dead, "clip di morte (%s)" % anim.assigned_animation)
	var bag: Node = bear.get_node("Loot").inventory
	var short: Array = bear.data.drops.keys().filter(func(item: ItemData) -> bool: return bag.get_item_count(item) < bear.data.drops[item])
	_check(bear.is_in_group(&"containers") and not bear.data.drops.is_empty() and short.is_empty(),
			"cadavere col bottino: %s" % [bear.data.drops.keys().map(func(item: ItemData) -> String: return "%s %d" % [item.display_name, bag.get_item_count(item)])])

	print("BEAR ok" if _fails == 0 else "BEAR %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Aspetta l'inizio del prossimo attacco, col PG che resta a portata.
func _attack_starts(enemy: Node3D) -> void:
	_place(enemy.global_position + _flat(_player.global_position - enemy.global_position).normalized() * 1.7)
	for i in 400:
		await physics_frame
		if enemy.state == ATTACK and enemy._anim.current_animation == &"enemy/attack" and enemy._anim.current_animation_position < 0.1:
			return
	_check(false, "un altro attacco")


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")   # come il gioco: la schermata di caricamento cerca current_scene
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:   # schermata di caricamento: PG fuori dalla fisica
		await process_frame
	await _frames(10)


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
