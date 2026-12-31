extends SceneTree
## Prova headless del Signore dell'inverno (assets/creatures/lord/), messo nella base al posto dei lupi: i tre
## aspetti dallo stesso modello, le clip condivise sullo scheletro umanoide, fa la guardia fermo, ti viene incontro a
## passo pesante più piano del PG, alza i pugni e li cala (il danno arriva al `windup`), il colpo si schiva togliendosi,
## si abbatte a colpi di spada, cadavere col bottino. Danno, vita e bottino si leggono da enemy_lord.tres.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_lord.gd
## Esce con 0 se tutto passa (riga finale `LORD ok`), 1 altrimenti.

const SAVE := "user://test_lord/character.json"
const LORD := "res://game/world/enemies/lord.tscn"
const LOOKS := ["res://game/world/enemies/lord_snow.tscn", "res://game/world/enemies/lord_wind.tscn"]
const SWORD: ItemData = preload("res://data/items/weapons/weapon_sword_steel.tres")
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
const IDLE := 0      ## Enemy.State
const CHASE := 1
const ATTACK := 2
const DEAD := 4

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
	var inward := Vector3(-home.x, 0.0, -home.z).normalized()   # verso il centro della base: oltre il bordo si apre la mappa
	var away: Vector3 = home + inward * 20.0
	away.y = _player.global_position.y
	_player.global_position = away

	# 1. Tre aspetti: stesso modello e stessi dati, materiale diverso; al vento niente cristalli
	var skins := {}
	for path: String in [LORD] + LOOKS:
		var look: Node3D = load(path).instantiate()
		enemies.add_child(look)
		var bones := "Model/Armature/GeneralSkeleton/"
		var skin: BaseMaterial3D = look.get_node(bones + "Body").get_active_material(0)
		skins[skin.albedo_texture.resource_path] = look.get_node(bones + "Ice").visible
		_check(skin.emission_enabled and skin.emission_texture != null and look.data.id == &"enemy_lord"
				and look._anim.has_animation(look.clip_idle), "%s: occhi accesi, stessi dati, clip" % path.get_file())
		look.free()
	_check(skins.size() == 3 and skins.values().count(false) == 1, "tre colori diversi, i cristalli mancano a uno solo (%s)" % [skins.values()])

	# 2. Clip condivise sul suo scheletro
	var lord: Node3D = load(LORD).instantiate()
	enemies.add_child(lord)
	lord.global_position = home
	lord.home = home
	await _frames(2)
	var anim: AnimationPlayer = lord._anim
	_check([&"idle", &"walk", &"run", &"death", &"enemy/attack"].all(anim.has_animation), "clip: ferma, passo, corsa, morte, colpo")
	_check(anim.get_animation(&"enemy/attack").length < lord.data.attack_interval, "il colpo finisce prima del successivo")
	var skeleton: Skeleton3D = lord.get_node("Model/Armature/GeneralSkeleton")
	_check(skeleton.get_bone_global_pose(skeleton.find_bone(&"Head")).origin.y > 2.1, "alto: testa a %.2f m" % skeleton.get_bone_global_pose(skeleton.find_bone(&"Head")).origin.y)

	# 3. Fa la guardia: fermo al suo posto finché non ti avvicini
	var states := {}
	for i in 60 * 3:
		await physics_frame
		_player.global_position = away
		states[lord.state] = true
	_check(states.keys() == [IDLE] and _flat(lord.global_position - home).length() < 0.05, "fermo a fare la guardia (%s)" % [states.keys()])

	# 4. Ti viene incontro più piano del PG e colpisce: 34 all'istante giusto, con le mani in alto prima
	var health: Node = _player.health
	var hits: Array[float] = []
	health.damaged.connect(func(amount: float, _from: Vector3) -> void: hits.append(amount))
	_place(lord.global_position + inward * 9.0)
	var top := 0.0
	var walked := false
	var began := -1
	var due := 0.0                          # quanto ci mette stavolta: ogni tanto resta coi pugni in alto di più
	var waited := 0
	var highest := 0.0
	for i in 900:
		await physics_frame
		top = maxf(top, _flat(lord.velocity).length())
		walked = walked or anim.current_animation == lord.clip_run
		if began < 0 and lord.state == ATTACK:
			began = i
			due = lord._moves.lead
		if began >= 0:
			highest = maxf(highest, skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand")).origin.y)
		if not hits.is_empty():
			waited = i - began
			break
	_check(walked and top <= lord.data.speed + 0.05 and top < _player.speed, "ti viene incontro a %.2f m/s (PG %.1f)" % [top, _player.speed])
	_check(hits.size() == 1 and is_equal_approx(hits[0], lord.data.attack.damage), "colpo da %.0f (%s)" % [lord.data.attack.damage, hits])
	_check(absf(waited / 60.0 - due) < 0.06 and due >= lord.data.windup and waited >= 42, "colpisce %.2f s dopo l'inizio (%.2f)" % [waited / 60.0, due])
	_check(highest > 2.6, "prima alza i pugni sopra la testa (%.2f m)" % highest)

	# 5. Mentre alza i pugni ci si toglie: il colpo va a vuoto
	health.reset()
	await _attack_starts(lord)
	hits.clear()
	await _frames(40)
	_place(lord.global_position + inward * 5.0)
	await _frames(60)
	_check(hits.is_empty(), "togliendosi mentre alza i pugni il colpo va a vuoto (%s)" % [hits])

	# 6. La spada lo uccide coi colpi giusti: cadavere col bottino dei dati
	var killed: Array = []
	GameEvents.enemy_killed.connect(func(data: Resource, _who: Node) -> void: killed.append([data.id, data.rank]))
	health.reset()
	_player.hold_item(SWORD)
	var swings := 0
	while lord.health.is_alive() and swings < 60:
		var to: Vector3 = lord.global_position - _player.global_position
		_player.global_position = lord.global_position - _flat(to).normalized() * 1.4
		Melee.hit(_player, _flat(to), SWORD.attack)
		swings += 1
	var needed := ceili(lord.data.max_health / SWORD.attack.damage)
	_check(swings == needed and lord.state == DEAD, "%d colpi di spada lo uccidono (%d)" % [needed, swings])
	_check(killed == [[&"enemy_lord", 3]], "annunciato chi è morto, col suo rango (%s)" % [killed])
	await _frames(150)
	_check(anim.assigned_animation == lord.clip_dead, "clip di morte (%s)" % anim.assigned_animation)
	_check(skeleton.get_bone_global_pose(skeleton.find_bone(&"Head")).origin.y < 0.6, "a terra")
	var bag: Node = lord.get_node("Loot").inventory
	var short: Array = lord.data.drops.keys().filter(func(item: ItemData) -> bool: return bag.get_item_count(item) < lord.data.drops[item])
	_check(lord.is_in_group(&"containers") and not lord.data.drops.is_empty() and short.is_empty(),
			"cadavere col bottino: %s" % [lord.data.drops.keys().map(func(item: ItemData) -> String: return "%s %d" % [item.display_name, bag.get_item_count(item)])])

	# La mappa se ne va a metà scontro (il PG è morto mentre lui colpiva): la barra grande non resta appesa a casa
	await create_timer(1.6).timeout
	var bar: Control = _main.get_node("Hud").find_child("BossBar", true, false)
	_check(not bar.visible, "caduto lui, la barra grande se ne va")
	var other: Node3D = load(LORD).instantiate()
	enemies.add_child(other)
	other.global_position = _player.global_position + Vector3(6.0, 0.0, 0.0)
	other.hunt()
	await _frames(2)
	_check(bar.visible, "un altro comincia: c'è la sua")
	enemies.remove_child(other)
	other.free()
	await create_timer(1.6).timeout
	_check(not bar.visible, "tolto dalla scena a metà scontro: sparisce anche lei")

	print("LORD ok" if _fails == 0 else "LORD %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Aspetta l'inizio del prossimo attacco, col PG che resta a portata.
func _attack_starts(enemy: Node3D) -> void:
	_place(enemy.global_position + _flat(_player.global_position - enemy.global_position).normalized() * 1.8)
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
