extends SceneTree
## Prova headless di chi prende i colpi (docs/combat.md → «Chi prende il colpo»): ogni nemico ha il suo effetto di colpo o è
## un'eccezione voluta; colpito si piega via da chi l'ha colpito e torna dritto in 0,3 s, anche in pendenza; un re non oltre
## 2°; un attacco già partito arriva lo stesso; finito il lampo il materiale sopra non c'è più; al massimo quattro effetti
## vivi (preparati sotto il caricamento); lo scudo alzato suona sempre lui; la voce segue `voice_pitch`; il fermo immagine più corto non tronca il più lungo.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_hits.gd
## Esce con 0 se tutto passa (riga finale `HITS ok`), 1 altrimenti.

const SAVE := "user://test_hits/character.json"
const FOLDER := "res://game/world/enemies/"
const PLAIN: Array[String] = ["king_hunter", "king_smith"]   ## senza effetto, di proposito
const BACK_BY := 18                    ## passi (0,3 s) entro cui è di nuovo dritto
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
const ATTACK := 2                      ## Enemy.State
const DEAD := 4

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _enemies: Node3D
var _spot: Vector3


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
	_enemies = _main.map.get_node("Enemies")
	_main.map.get_node("FirstWolves").bring_back()
	_spot = _enemies.get_node("Wolf1").global_position
	for wolf in _enemies.get_children():
		wolf.free()
	Engine.max_fps = 0
	_player.health.max_health = 1.0e6
	_player.health.reset()

	await _check_every_enemy()
	await _check_slope()
	await _check_attack_lands()
	await _check_shield()
	await _check_crowd()
	await _check_kill()
	await _check_hitstop()

	print("HITS ok" if _fails == 0 else "HITS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Ogni scena di nemico: effetto o eccezione, contraccolpo nei limiti del grado, lampo che si toglie, voce all'altezza giusta.
func _check_every_enemy() -> void:
	var limits: Array[float] = [12.0, 6.0, 4.0, 2.0]
	for file in ResourceLoader.list_directory(FOLDER):
		if not file.ends_with(".tscn"):
			continue
		var enemy: Node3D = load(FOLDER + file).instantiate()
		if not enemy.has_method(&"wake"):
			enemy.free()                       # effetti e pezzi, non nemici
			continue
		var id := file.get_basename()
		_check((enemy.hit_fx == null) == (id in PLAIN), "%s: effetto di colpo %s" % [id, enemy.hit_fx.resource_path.get_file() if enemy.hit_fx else "nessuno"])
		_put(enemy, _spot)
		await _frames(3)
		var from := enemy.global_position + Vector3(3.0, 0.0, 0.0)
		for turns: String in ["_next", "_choir"]:   # le voci di quelli prima farebbero tacere questo
			load(FOLDER + "enemy_voice.gd").get(turns).clear()
		enemy.health.damage(1.0, from)
		_check(enemy._model.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.material_overlay == enemy._overlay)
				and is_equal_approx(enemy._overlay.get_shader_parameter(&"strength"), enemy.flash_strength), "%s: lampo acceso" % id)
		if enemy.health.damage_reduction == 0.0:   # con lo scudo alzato suona lo scudo (_check_shield)
			_check(_pitches(enemy.data.hit_sound).has(snappedf(enemy.data.voice_pitch, 0.001)), "%s: lamento a %.2f" % [id, enemy.data.voice_pitch])
		var most := 0.0
		var toward := 0.0
		for i in BACK_BY:
			await physics_frame
			var angle := rad_to_deg(enemy._recoil.get_angle())
			if angle > most:
				most = angle
				toward = (enemy.global_basis * (enemy._recoil * Vector3.UP)).x
		var limit: float = limits[enemy.data.rank]
		_check(most > limit * 0.6 and most <= limit + 0.1 and toward < 0.0, "%s: si piega di %.1f° (massimo %.0f) via da chi colpisce" % [id, most, limit])
		_check(is_zero_approx(enemy._recoil.get_angle()) and _angle(enemy._model.basis, Basis(enemy._tilt) * enemy._rest_basis) < 0.1, "%s: di nuovo dritto" % id)
		_check(enemy._model.find_children("*", "MeshInstance3D", true, false).all(func(m: MeshInstance3D) -> bool: return m.material_overlay == null), "%s: lampo tolto" % id)
		_clear()
		await _frames(1)


## In pendenza il contraccolpo si somma all'inclinazione, non la sostituisce.
func _check_slope() -> void:
	var data: Object = _main.map.terrain.data
	var at := _spot
	var steep := 0.0
	for x in range(-24, 25, 2):
		for z in range(-24, 25, 2):
			var p := Vector3(x, 0.0, z)
			var slope := rad_to_deg(Vector3.UP.angle_to(load("res://game/world/terrain/ground.gd").normal(data, p, 1.4)))
			if is_finite(slope) and slope > steep:
				steep = slope
				at = p
	at.y = data.get_height(at)
	var wolf: Node3D = load(FOLDER + "wolf.tscn").instantiate()
	_put(wolf, at)
	wolf.truce = true
	await _frames(60)
	var before := rad_to_deg(wolf._tilt.get_angle())
	wolf.health.damage(1.0, wolf.global_position + wolf.global_basis.x * 2.0)
	await _frames(4)
	var lean := rad_to_deg(wolf._recoil.get_angle())
	var whole: Basis = Basis(wolf._recoil * wolf._tilt) * wolf._rest_basis
	_check(before > 2.0 and lean > 4.0 and _angle(wolf._model.basis, whole) < 0.1, "in pendenza (%.1f°): contraccolpo %.1f° sommato" % [before, lean])
	await _frames(BACK_BY)
	_check(is_zero_approx(wolf._recoil.get_angle()) and rad_to_deg(wolf._tilt.get_angle()) > 1.0, "in pendenza: torna sul terreno, non in piano")
	_clear()


## Lupo e draugr (attacco semplice), predone (mosse): il colpo è partito, il PG li colpisce, il colpo arriva lo stesso.
func _check_attack_lands() -> void:
	for id: String in ["wolf", "draugr", "raider"]:
		var enemy: Node3D = load(FOLDER + id + ".tscn").instantiate()
		_put(enemy, _spot)
		_place(_spot + Vector3(1.1, 0.0, 0.0))
		enemy.hunt()
		var waited := 0
		while enemy.state != ATTACK and waited < 300:
			await physics_frame
			waited += 1
		var before: float = _player.health.health
		enemy.health.damage(1.0, _player.global_position, _player)
		await _frames(2)
		var held: bool = enemy.state == ATTACK
		waited = 0
		while _player.health.health == before and waited < 90:
			await physics_frame
			waited += 1
		_check(held and _player.health.health < before, "%s: colpito a metà attacco, il suo colpo arriva dopo %.2f s" % [id, waited / 60.0])
		_clear()
		await _frames(2)
	_place(_spot + Vector3(12.0, 0.0, 0.0))


func _check_shield() -> void:
	var guard: Node3D = load(FOLDER + "undead_guard.tscn").instantiate()
	_put(guard, _spot)
	guard.truce = true
	_place(_spot + Vector3(5.0, 0.0, 0.0))
	guard.rotation.y = PI / 2.0                # verso il PG
	await _frames(3)
	_check(guard.health.damage_reduction > 0.0, "guardia: scudo alzato verso il PG")
	guard.health.damage(10.0, _player.global_position, _player)
	_check(not _pitches(guard.data.guard_sound).is_empty() and _pitches(guard.data.hit_sound).is_empty(), "guardia: suona lo scudo, non il lamento")
	_clear()
	await _frames(1)


func _check_crowd() -> void:
	for i in 6:
		var draugr: Node3D = load(FOLDER + "draugr.tscn").instantiate()
		_put(draugr, _spot + Vector3(i - 3.0, 0.0, 0.0) * 1.2)
		draugr.health.damage(1.0, _spot + Vector3.BACK * 3.0)
	var live := _enemies.get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"enemy_hit_fx") and not n.is_queued_for_deletion())
	_check(live.size() == 4, "sei colpiti insieme: %d effetti vivi" % live.size())
	_clear()
	await _frames(1)


## Comune abbattuto dal PG: attimo fermo e polvere a terra. Da altro: solo la polvere.
func _check_kill() -> void:
	for mine in [true, false]:
		var draugr: Node3D = load(FOLDER + "draugr.tscn").instantiate()
		_put(draugr, _spot)
		await _frames(2)
		draugr.health.damage(1.0e6, _spot + Vector3.RIGHT, _player if mine else null)
		_check(draugr.state == DEAD and (Engine.time_scale < 1.0) == mine, "ucciso dal PG %s: fermo immagine %s" % [mine, Engine.time_scale < 1.0])
		await create_timer(0.1, true, false, true).timeout
		_check(is_equal_approx(Engine.time_scale, 1.0), "tempo di nuovo normale")
		var still := Flurry.dice.state     # ogni sbuffo di polvere o neve tira i suoi numeri a caso da qui
		await _frames(34)
		_check(Flurry.dice.state != still, "polvere quando tocca terra")
		_clear()
		await _frames(1)


## Il nemico forte abbattuto con l'arma: il fermo dell'arma arriva subito dopo e non deve troncare il rallentatore.
func _check_hitstop() -> void:
	var melee: GDScript = load("res://game/systems/combat/melee.gd")
	melee.hitstop(self, 0.28, 0.22)
	melee.hitstop(self, 0.05)
	_check(is_equal_approx(Engine.time_scale, 0.22), "il fermo più corto non cambia il rallentatore in corso")
	await create_timer(0.12, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, 0.22), "dopo 0,12 s il rallentatore dura ancora")
	await create_timer(0.25, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, 1.0), "poi il tempo torna normale")
	melee.hitstop(self, 0.05)
	_check(Engine.time_scale < 0.1, "e un fermo nuovo riparte")
	await create_timer(0.1, true, false, true).timeout


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	var warmed := {}
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		for n in _main.map.find_children("*", "", true, false):
			var script := n.get_script() as Script
			if script and script.get_global_name() != &"":
				warmed[script.get_global_name()] = true
			elif script and "HitFx" in n.name:
				warmed[n.name] = true
		await process_frame
	for what: StringName in [&"Telegraph", &"SweepRing", &"DamageNumber", &"HitFxFur"]:
		_check(warmed.has(what), "sotto il caricamento si prepara %s" % what)
	await _frames(10)
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")) and _player.health.health == _player.health.max_health
			and _main.map.find_children("*", "Telegraph", true, false).is_empty() and _main.map.find_children("*", "SweepRing", true, false).is_empty(),
			"finito il caricamento non ne resta niente")


func _put(enemy: Node3D, at: Vector3) -> void:
	_enemies.add_child(enemy)
	enemy.global_position = at
	enemy.home = at


func _place(at: Vector3) -> void:
	at.y = _main.map.terrain.data.get_height(at) + 0.05
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _clear() -> void:
	for n in _enemies.get_children():
		n.free()


## Altezza dei suoni che stanno suonando con quello stream.
func _pitches(stream: AudioStream) -> Array:
	return _enemies.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D and n.stream == stream) \
			.map(func(n: AudioStreamPlayer3D) -> float: return snappedf(n.pitch_scale, 0.001))


func _angle(a: Basis, b: Basis) -> float:
	return rad_to_deg(a.get_rotation_quaternion().angle_to(b.get_rotation_quaternion()))


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
