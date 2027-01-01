extends SceneTree
## Prova headless dei tipi di armatura (docs/balance.md → «Armature per tipo»): soglie a 3 e 5 capi anche di gradi diversi,
## Muro di ferro (para, scopre chi ha colpito, torna dopo 12 s, niente trappole né re scoperti), Passo di lupo, Vede prima (il tempo
## rallenta quando si accende il lampo, poi torna com'era), petto nudo.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_armor_kinds.gd
## Deve dare `ARMOR KINDS ok`.

const SAVE := "user://test_armor_kinds/character.json"
const SLOTS := ["helmet", "coat", "bracers", "trousers", "boots"]
const DAMAGE := 4                      ## StatModifier.Stat.WEAPON_DAMAGE
const LIFE := 2
const SPEED := 5
const HASTE := 11

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:   # senza il file si ripartirebbe da una copia
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	_steps()
	await _wall()
	await _wolf()
	await _seer()
	_bare()
	print("ARMOR KINDS ok" if _fails == 0 else "ARMOR KINDS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Tre capi danno il numero, due no; contano gradi diversi; 3+2 dà solo il numero dei tre.
func _steps() -> void:
	_wear(["raven", "jarl"])
	var give: Callable = _player.armor.give
	_check(give.call(LIFE) == 0.0, "due capi: niente")
	_wear(["raven", "jarl", "bulwark", "wolf", "hunter"])
	_check(give.call(LIFE) == 15.0 and give.call(DAMAGE) == 0.0, "tre da guerriero di tre gradi e due da cacciatore: +15 vita e basta")
	_wear(["studded", "wolf", "hunter", "jarl", "jarl"])
	_check(give.call(LIFE) == 0.0 and is_equal_approx(give.call(DAMAGE), 0.05), "tre da cacciatore: +5% di danno")
	_wear(["seer", "stag", "cinder", "hunter", "hunter"])
	_check(is_equal_approx(give.call(HASTE), 0.1) and give.call(DAMAGE) == 0.0, "tre da veggente: urli e mosse tornano il 10% prima")
	_wear(["raven", "jarl", "wolf", "hunter"])
	_check(give.call(LIFE) == 0.0 and give.call(DAMAGE) == 0.0, "due e due: niente")
	var before: float = _player.health.max_health
	_all("jarl")
	_check(is_equal_approx(_player.health.max_health, before + 15.0), "la vita massima sale di 15")
	_check(is_equal_approx(_player.stats.value(SPEED), -0.06), "il guerriero va il 6% più piano")


func _wall() -> void:
	_player.stats.clear_buffs()
	_wear(["jarl", "jarl", "jarl", "jarl", "wolf"])
	var foe := await _foe("draugr")
	var whole := _hurt(100.0, foe)
	_wear(["jarl", "jarl", "jarl", "jarl", "jarl"])
	var plain := _hurt(100.0, null)
	_check(plain > 20.0 and whole > 20.0, "quattro capi, o una trappola: il colpo passa (%.0f, %.0f)" % [whole, plain])
	_strikes(foe)
	var parried := _hurt(100.0, foe)
	_check(is_equal_approx(parried, plain * 0.5), "cinque: parato, ne passa metà (%.1f di %.1f)" % [parried, plain])
	_check(foe._open_left > 0.9, "chi l'ha dato resta scoperto (%.1f s)" % foe._open_left)
	_check(is_equal_approx(_hurt(100.0, foe), plain), "il colpo dopo passa")
	await _frames(11 * 60)
	_check(is_equal_approx(_hurt(100.0, foe), plain), "dopo 11 secondi ancora no")
	await _frames(90)
	_check(is_equal_approx(_hurt(100.0, foe), plain * 0.5), "dopo 12 è tornato")
	foe.queue_free()
	_player.stats.clear_buffs()
	var king := await _foe("king_hunter")
	_strikes(king)
	_check(is_equal_approx(_hurt(100.0, king), plain * 0.5) and king._open_left <= 0.0, "un re: parato, ma non resta scoperto")
	king.queue_free()
	_player.stats.clear_buffs()
	await _frames(3)


func _wolf() -> void:
	for full: bool in [false, true]:
		_wear(["wolf", "wolf", "wolf", "wolf", "wolf" if full else "jarl"])
		_player.health.reset()
		for i in 240:
			if _player.dodge_left() <= 0.0 and _player.is_free():
				break
			await physics_frame
		var speed: float = _player.stats.value(SPEED)
		_player.dodge()
		await _frames(3)
		_check(_player.dodge_left() > 0.5, "schivata a vuoto: si aspetta")
		_player.health.damage(50.0, _player.global_position + Vector3.RIGHT)
		var gain: float = _player.stats.value(SPEED) - speed
		if full:
			_check(_player.dodge_left() <= 0.0 and is_equal_approx(gain, 0.2), "cinque capi, colpo schivato: subito pronta e +20%% di passo (%.2f)" % gain)
		else:
			_check(_player.dodge_left() > 0.0 and is_zero_approx(gain), "quattro capi: niente")
		await _frames(200)
		_check(is_equal_approx(_player.stats.value(SPEED), speed), "dopo 3 secondi il passo è quello di prima")


## Un draugr che morde: col completo il tempo rallenta quando si accende il lampo, una volta ogni 12 secondi; con quattro capi no.
func _seer() -> void:
	for full: bool in [false, true]:
		_wear(["seer", "seer", "seer", "seer", "seer" if full else "jarl"])
		_player.health.reset()
		var foe := await _foe("draugr")
		_strikes(foe)
		var slowed := -1.0             # secondi che mancavano al colpo quando ha rallentato
		var slow_frames := 0
		for i in 150:
			foe._moves._time += Engine.time_scale / 60.0      # sta fermo (_foe): il suo colpo lo porta avanti la prova
			if Engine.time_scale < 1.0 and _player.stats.has_buff(&"seer_sight"):
				slowed = foe.blow_left() if slowed < 0.0 else slowed
				slow_frames += 1
			await process_frame
		if full:
			_check(slowed > 0.4 and slowed <= 0.6 and slow_frames > 20, "cinque capi: vede il colpo %.2f s prima, il tempo rallenta per %d fotogrammi" % [slowed, slow_frames])
			_check(Engine.time_scale == 1.0 and _player.stats.has_buff(&"seer_sight"), "poi il tempo torna com'era, e l'abilità deve tornare")
			_strikes(foe)
			var again := false
			for i in 90:
				foe._moves._time += 1.0 / 60.0
				again = again or Engine.time_scale < 0.5
				await process_frame
			_check(not again, "il colpo dopo, entro 12 secondi: niente")
		else:
			_check(slowed < 0.0, "quattro capi: niente")
		foe.queue_free()
		_player.stats.clear_buffs()
		await _frames(3)


func _bare() -> void:
	_all("jarl")
	_player.armor.off = true
	_check(_player.armor.give(LIFE) == 0.0 and not _player.armor.can_parry(), "petto nudo: niente bonus di tipo")
	_player.armor.off = false


func _all(outfit: String) -> void:
	_wear([outfit, outfit, outfit, outfit, outfit])


## Un capo per slot, nell'ordine di SLOTS; quelli che mancano restano vuoti.
func _wear(outfits: Array) -> void:
	for i in SLOTS.size():
		var item: Resource = load("res://data/items/wear/wear_%s_%s.tres" % [SLOTS[i], outfits[i]]) if i < outfits.size() else null
		_player._set_wear([0, 1, 2, 3, 4][i], item)


## Quanto toglie un colpo a vita piena, dato da `by` (null = una trappola). Senza usura: i capi restano interi.
func _hurt(amount: float, by: Node3D) -> float:
	_player.health.reset()
	for slot in _player.equipment.wear:
		_player.equipment.wear[slot] = 0.0
	var before: float = _player.health.health
	_player.health.damage(amount, _player.global_position + Vector3.RIGHT, by)
	return before - _player.health.health


## Comincia la sua prima mossa: il colpo sta per arrivare.
func _strikes(foe: Node3D) -> void:
	foe._player = _player
	foe._strikes_player()
	foe.state = foe.State.ATTACK
	foe._moves.start(foe.data.moves[0])
	foe._moves.tick(0.0)


## Un nemico vero accanto al PG, che non fa niente da solo.
func _foe(kind: String) -> Node3D:
	var foe: Node3D = load("res://game/world/enemies/%s.tscn" % kind).instantiate()
	_main.map.add_child(foe)
	foe.global_position = _player.global_position + Vector3(0.0, 0.0, -1.2)
	foe.set_physics_process(false)
	await _frames(2)
	return foe


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["ok  " if ok else "NO  ", what])
	if not ok:
		_fails += 1
