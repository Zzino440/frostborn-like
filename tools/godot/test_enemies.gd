extends SceneTree
## Prova headless dei nemici dei tre anelli e dei re (docs/gameplay.md → «Nemici: gradini»): ogni scena si carica con le
## sue clip e la sua sagoma, sente il PG, gli arriva addosso (l'arciere tira da lontano), lo colpisce, muore, si ferma e
## lascia il bottino del suo .tres.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_enemies.gd
## Esce con 0 se tutto passa (riga finale `ENEMIES ok`), 1 altrimenti.

const SAVE := "user://test_enemies/character.json"
const FOLDER := "res://game/world/enemies/"
const NAMES: Array[String] = ["wolf_alpha", "draugr_axe", "raider", "archer", "bear", "raider_chief", "wolf_black", "wolf_frost", "draugr_frost",
	"undead_guard", "undead_archer", "undead_raider", "guard_chief", "gatekeeper", "guardian_hunter", "guardian_smith",
	"guardian_frost", "guardian_nameless", "king_hunter", "king_smith", "king_frost", "king_nameless"]
const KINGS := 4                       ## gli ultimi della lista
const PATIENCE := 60 * 12              ## passi entro cui deve aver colpito
const SPEAR: ItemData = preload("res://data/items/weapons/weapon_spear_base.tres")
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
const DEAD := 4                        ## Enemy.State
const STEP := 8                        ## EnemyMoveData.Shape

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _taken := 0.0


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
	var spot: Vector3 = enemies.get_node("Wolf1").global_position
	for wolf in enemies.get_children():
		wolf.free()
	var health: Node = _player.health
	health.damaged.connect(func(amount: float, _from: Vector3) -> void: _taken += amount)
	_player.hold_item(SPEAR)
	Engine.max_fps = 0                         # di base il gioco sta a 30: la prova durerebbe il doppio
	var inward := Vector3(-spot.x, 0.0, -spot.z).normalized()
	var born: Array[float] = []                # quanto lontano da chi colpisce e dal PG nasce ogni schianto
	enemies.child_entered_tree.connect(func(n: Node) -> void:
		if "burst_fx" in n.scene_file_path:
			born.append(minf(n.global_position.distance_to(spot), n.global_position.distance_to(_player.global_position))))

	for one in NAMES:
		var enemy: Node3D = load(FOLDER + one + ".tscn").instantiate()
		enemies.add_child(enemy)
		enemy.global_position = spot
		enemy.home = spot
		var anim: AnimationPlayer = enemy._anim
		var clips: Array = [enemy.clip_idle, enemy.clip_run, enemy.clip_walk, enemy.clip_dead]
		var data: Resource = enemy.data
		for move in data.moves:
			for way: Array in enemy._gestures[move]:
				if move.shape != STEP or way[0]:      # lo scarto di chi ha il corpo suo: la clip la sceglie lui, da che parte va
					clips.append(way[0])
		var missing := clips.filter(func(clip: StringName) -> bool: return not anim.has_animation(clip))
		_check(missing.is_empty() and data.id == StringName("enemy_" + one) and not data.moves.is_empty(),
				"%s: dati suoi, %d mosse, clip tutte presenti %s" % [one, data.moves.size(), missing])
		_check(data.hit_sound != null and data.death_sound != null and enemy.has_node("MapMarker"), "%s: voce e minimappa" % one)
		if one == "king_nameless":
			_check(enemy._model.weapon == SPEAR, "il Senza Nome ha in mano l'arma del PG (%s)" % enemy._model.weapon.id)

		health.max_health = 100000.0           # a ogni nemico: uccidendoli si sale di livello e la vita torna quella vera
		health.reset()
		_taken = 0.0
		var away := spot + inward * (7.0 if data.keep.y > 0.0 else 5.0)
		_place(away)
		var frames := 0
		var used := {}
		while _taken == 0.0 and frames < PATIENCE:
			await physics_frame
			_player.velocity = Vector3.ZERO
			frames += 1
			if enemy._moves.current:
				used[enemy._moves.current.id] = true
		_check(_taken > 0.0, "%s: colpisce dopo %.1f s (%d danni, %s)" % [one, frames / 60.0, _taken, ", ".join(used.keys())])
		if _taken == 0.0:
			print("      stato %d a %.1f m dal PG, %.1f m da casa" % [enemy.state, enemy.to_prey().length(), enemy.global_position.distance_to(spot)])
		_check(is_finite(enemy.global_position.y) and absf(enemy.global_position.y - _ground(enemy.global_position)) < 0.4, "%s: a terra" % one)

		enemy.health.damage(1.0e6, _player.global_position)
		await _frames(2)
		var loot: Node = enemy.get_node_or_null("Loot")
		var all := loot != null
		if loot:
			for item in data.drops:
				all = all and loot.inventory.get_item_count(item) >= data.drops[item]
		_check(enemy.state == DEAD and all and enemy.is_in_group(&"containers"), "%s: muore e lascia %s" % [one, ", ".join(data.drops.keys().map(func(i: ItemData) -> String: return "%d %s" % [data.drops[i], i.display_name]))])
		for n in enemies.get_children():
			if n != enemy and n.has_method(&"wake"):
				n.free()                        # i compagni chiamati
		_taken = 0.0
		if data.death_move:
			await _frames(int((data.death_move.warning + 0.2) * 60.0))
			_check(_taken > 0.0, "%s: scoppia dove cade (%d danni a chi resta)" % [one, _taken])
		else:
			await _frames(40)
			_check(_taken == 0.0, "%s: da morto non colpisce più" % one)
		for n in enemies.get_children():
			n.free()                            # anche gli avvisi e i suoni
		await _frames(1)
	_check(not born.is_empty() and born.max() < 6.0, "schianti: %d, tutti dove arriva il colpo (il più lontano a %.1f m)" % [born.size(), born.max()])
	_check(NAMES.slice(-KINGS).all(func(n: String) -> bool: return load("res://data/enemies/enemy_%s.tres" % n).rank == 3), "i quattro re hanno il loro grado")

	print("ENEMIES ok" if _fails == 0 else "ENEMIES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)


func _ground(at: Vector3) -> float:
	return _main.map.terrain.data.get_height(at)


func _place(at: Vector3) -> void:
	at.y = _ground(at) + 0.05
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
