extends SceneTree
## Prova headless del primo mostro (docs/gameplay.md → «Primo mostro: lupo e pressione»): morso, protezione dei
## vestiti, uccisione con la spada, cadavere-contenitore e pannello Bottino, salvataggio e rilettura, zaino pieno, carne, rigenerazione,
## morte del PG, clip per stato. Salvataggio in un file temporaneo (user://test_wolf/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_wolf.gd
## Esce con 0 se tutto passa (riga finale `WOLF ok`), 1 altrimenti.

const SAVE := "user://test_wolf/character.json"
const HIDE: ItemData = preload("res://data/items/resources/res_hide_wolf.tres")
const MEAT: ItemData = preload("res://data/items/resources/res_meat_wolf.tres")
const BONE: ItemData = preload("res://data/items/resources/res_bone_base.tres")
const ROPE: ItemData = preload("res://data/items/resources/res_rope_base.tres")
const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")
const SWORD: ItemData = preload("res://data/items/weapons/weapon_sword_steel.tres")

## Niente nomi di classe del gioco (Enemy, GameMap…): con --script si compilano prima degli autoload (SaveGame).
const DEAD := 4      ## Enemy.State
const CHASE := 1
const RETURN := 3
const IDLE := 0
const ATTACK := 2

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
	var map: Node = _main.map
	map.get_node("FirstWolves").bring_back()   # partita nuova: arrivano solo alla prima arma
	var wolf: Node3D = map.get_node("Enemies/Wolf1")
	var key := "%.2f,%.2f" % [wolf.global_position.x, wolf.global_position.z]
	var health: Node = _player.health
	# Pelle al 40% (EnemyData.chance_drops): qui sempre, per provare il Bottino con la pelle
	wolf.data.chance_drops.erase(HIDE)
	wolf.data.drops[HIDE] = 1

	# Clip in loop
	var anim: AnimationPlayer = wolf._anim
	_check(anim.get_animation(wolf.clip_idle).loop_mode == Animation.LOOP_LINEAR
			and anim.get_animation(wolf.clip_run).loop_mode == Animation.LOOP_LINEAR, "clip ferma e corsa in loop")
	_check(anim.current_animation in [String(wolf.clip_idle), String(wolf.clip_idle_call)], "da fermo (o ulula): %s" % anim.current_animation)

	# Suoni e particelle che il lupo mette nel genitore (AudioStreamPlayer3D usa e getta, ciuffo di pelo)
	var heard: Array = []
	wolf.get_parent().child_entered_tree.connect(func(n: Node) -> void:
		if n is AudioStreamPlayer3D: heard.append(n.stream)
		elif n.scene_file_path.ends_with("hit_fx_fur.tscn"): heard.append("fur"))

	# 1. Un lupo a 8 m si avvicina e morde: da nudo, il danno intero (qui senza il balzo: è al punto 1b)
	wolf._moves._moves = wolf.data.moves.filter(func(m: Resource) -> bool: return m.id == &"bite")
	_place(wolf.global_position + Vector3(8.0, 0.0, 0.0))
	# Manichino accanto al PG, dal lato del lupo: il morso non deve toccarlo
	var dummy: Node3D = load("res://game/world/dummy/training_dummy.tscn").instantiate()
	wolf.get_parent().add_child(dummy)
	dummy.global_position = _player.global_position + Vector3(-0.7, 0.0, 0.2)
	var bites: Array[float] = []
	health.damaged.connect(func(amount: float, _from: Vector3) -> void: bites.append(amount))
	var ran := false
	var steps := 0                          # passi: ogni play() del player dei passi crea una riproduzione nuova
	var step_id := 0
	for i in 360:
		await physics_frame
		ran = ran or anim.current_animation == wolf.clip_run
		var playback: AudioStreamPlayback = wolf._steps.get_stream_playback() if wolf._steps.playing else null
		if playback and playback.get_instance_id() != step_id:
			steps += 1
			step_id = playback.get_instance_id()
		if not bites.is_empty():
			break
	_check(ran, "inseguendo corre (clip %s)" % wolf.clip_run)
	_check(steps >= 3, "inseguendo si sentono i passi (%d)" % steps)
	_check(bites.size() == 1 and is_equal_approx(bites[0], wolf.data.attack.damage), "morso da nudo = %.0f (%s)" % [wolf.data.attack.damage, bites])
	var dummy_health: Node = dummy.get_node("Health")
	var to_dummy := _flat(dummy.global_position - wolf.global_position)
	var attack: Resource = wolf.data.attack
	_check(to_dummy.length() < attack.reach and _flat(wolf.global_basis.z).angle_to(to_dummy) < deg_to_rad(attack.arc_deg) * 0.5,
			"manichino nel ventaglio del morso (%.2f m)" % to_dummy.length())
	_check(dummy_health.health == dummy_health.max_health, "il morso non tocca il manichino (vita %.0f)" % dummy_health.health)
	dummy.queue_free()
	_check(anim.current_animation == &"enemy/attack", "mordendo: %s" % anim.current_animation)
	_check(wolf.global_position.distance_to(wolf.home) > 4.0, "si è avvicinato")
	var d: Resource = wolf.data
	_check(d.alert_sound in heard and d.attack_sound in heard and d.bite_hit_sound in heard,
			"suoni: ringhio all'avvistamento, morso, carne sul PG")

	# 1b. Il balzo da media distanza: chi resta lo prende, chi si toglie di lato no
	var leap: Resource = wolf.data.moves.filter(func(m: Resource) -> bool: return m.id == &"leap")[0]
	var spots: Array[Vector3] = [wolf.global_position, _player.global_position]   # qui attorno non c'è niente da raccogliere: ci si torna
	for way: Array in [[3.8, false], [3.8, true], [2.6, true]]:
		var aside: bool = way[1]
		wolf._moves._moves = wolf.data.moves.filter(func(m: Resource) -> bool: return m == leap)
		health.reset()
		wolf.hold(0.2)
		await _frames(20)
		bites.clear()
		_place(wolf.global_position + _flat(_player.global_position - wolf.global_position).normalized() * way[0])
		wolf._cooldown = 0.0
		wolf._moves._ready_at.clear()
		for i in 300:
			await physics_frame
			if wolf.state == ATTACK:
				break
		var from: Vector3 = wolf.global_position
		_check(wolf.state == ATTACK and wolf.move_now() == leap, "da %.1f m spicca il balzo" % way[0])
		await _frames(30)
		if aside:
			_place(_player.global_position + _flat(_player.global_position - from).normalized().cross(Vector3.UP) * 1.4)
		var past := []                      # mentre lo supera di slancio il PG aspetta: un colpo partito adesso andrebbe a vuoto
		for i in 75:
			await physics_frame
			if wolf._moves._dash_left > 0.6 and wolf._moves._dash.dot(_flat(wolf.global_position - _player.global_position)) > 0.0:
				past.append(wolf.runs_past(_player.global_position))
		if way[0] < 3.0:
			_check(past.size() > 3 and past.all(func(seen: bool) -> bool: return seen), "mentre lo supera il colpo del PG non parte (%d fotogrammi)" % past.size())
			_check(not wolf.runs_past(_player.global_position), "appena è fermo sì")
		_check(bites.size() == (0 if aside else 1) and (aside or is_equal_approx(bites[0], leap.damage)), "%s (%s)" % ["di lato lo si evita" if aside else "chi resta lo prende: %.0f" % leap.damage, bites])
		_check(_flat(wolf.global_position - from).length() > (3.5 if aside else 1.0), "e fa %.1f m" % _flat(wolf.global_position - from).length())
		await _frames(100)
	wolf._moves._moves = wolf.data.moves
	wolf.global_position = spots[0]
	_place(spots[1])
	await _frames(3)

	# 2. Morso con l'outfit base (10,2): tolto col corpo v09 (i capi vecchi stanno nella storia di git). Da rimettere
	#    col primo outfit rifatto (era: indossa i capi dello zaino, poi un morso = 10,2).

	# 3. Pochi colpi di spada lo uccidono: il cadavere resta, con pelle e carne
	health.reset()
	_player.hold_item(SWORD)
	heard.clear()
	wolf._voice.cut()                      # se sta ringhiando per un altro balzo il guaito tacerebbe
	var blows := ceili(wolf.data.max_health / SWORD.attack.damage)
	for i in blows:
		var to: Vector3 = wolf.global_position - _player.global_position
		_player.global_position = wolf.global_position - _flat(to).normalized() * 1.2
		Melee.hit(_player, _flat(to), SWORD.attack)
	_check(not wolf.health.is_alive() and wolf.state == DEAD, "%d colpi di spada uccidono il lupo" % blows)
	_check(wolf.data.hit_sound in heard and wolf.data.death_sound in heard and heard.count("fur") == blows,
			"colpito: guaito, poi la morte, e un ciuffo di pelo a colpo (%s)" % [heard])
	await _frames(2)
	_check(_player.enemy_target == null, "il cadavere non resta agganciato")
	await _frames(90)
	_place(wolf.global_position + _flat(_player.global_position - wolf.global_position).normalized() * 1.2)   # cadendo scivola un po'
	await _frames(3)
	_check(is_instance_valid(wolf) and wolf.is_in_group(&"containers"), "il cadavere resta ed è un contenitore")
	_check(anim.current_animation == wolf.clip_dead or anim.assigned_animation == wolf.clip_dead, "clip di morte")
	var loot: Node = wolf.get_node("Loot")
	_check(loot.inventory.has_item(HIDE) and loot.inventory.has_item(MEAT), "dentro pelle e carne")
	_check(loot.inventory.get_item_count(BONE) == 1 and loot.inventory.get_item_count(ROPE) <= 1, "e 1 osso, fune 0 o 1")
	_check(_player.container == loot, "il PG vede il contenitore a portata")
	var ring: Node3D = _player._loot_ring
	_check(ring.visible and _flat(ring.global_position - wolf.global_position).length() < 0.01, "anello del bottino sotto il cadavere")

	# 3b. Un sasso più vicino del cadavere vince; toccando il cadavere sullo schermo vince lui
	var stone: Node3D = load("res://game/world/pickup/pickup_stone.tscn").instantiate()
	wolf.get_parent().add_child(stone)
	stone.global_position = _player.global_position + _flat(wolf.global_position - _player.global_position).normalized() * -0.6
	await _frames(3)
	_check(_player.target == stone and _player.container == null, "il sasso vicino vince sul cadavere")
	var camera := root.get_viewport().get_camera_3d()
	_main.get_node("Hud")._pick_target(camera.unproject_position(wolf.global_position + Vector3.UP * 0.2))
	await _frames(2)
	_check(_player.target == null and _player.container == loot, "toccato il cadavere: il pulsante apre lui")

	# 4. Pulsante contestuale: il PG si china e si apre il Bottino; tocco sulla pelle = nello zaino, il cadavere resta
	var panel: Control = _main.get_node("Hud/Root/LootPanel")
	_player.gather()
	for i in 120:
		await process_frame
		if panel.visible:
			break
	_check(panel.visible and panel.get_node("%LootTitle").text == "Lupo", "Bottino aperto chinandosi (%s)" % panel.get_node("%LootTitle").text)
	stone.queue_free()
	var index: int = loot.inventory.slots.find_custom(func(s): return s.item == HIDE)
	_check(panel._slots[index].item == HIDE, "il pannello mostra la pelle")
	_check(panel._slots[index]._get_drag_data(Vector2.ZERO) == index and panel._can_drop_on_bag(Vector2.ZERO, index), "la pelle si trascina sullo Zaino")
	panel._tap(index)
	_check(loot.inventory.has_item(HIDE), "un tocco solo non la prende")
	panel._tap(index)
	_check(_player.inventory.has_item(HIDE) and not loot.inventory.has_item(HIDE) and not wolf.gone, "presa la pelle, cadavere ancora lì")
	_check(panel._slots[index].item == null and panel._bag.any(func(b): return b.item == HIDE), "pannello aggiornato: pelle nello zaino")
	var start: Vector3 = _player.global_position
	_player.global_position = start + _flat(_player.global_position - wolf.global_position).normalized() * 3.0
	await _frames(3)
	_check(not panel.visible, "allontanandosi il Bottino si chiude")
	_player.global_position = start

	# 5. Salvato e riletto: il cadavere senza la pelle (carne, 1 osso, a volte la fune)
	save_game.save()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var state = saved.get("world", {}).get("base", {}).get("enemies", {}).get(key)
	var kept: Array = state.loot.filter(func(e): return e != null).map(func(e): return str(e[0])) if state is Dictionary else []
	kept.erase(ROPE.resource_path)   # fune al 20% (EnemyData.chance_drops)
	_check(kept == [MEAT.resource_path, BONE.resource_path], "salvato: cadavere con carne e osso (%s)" % [state])
	await _restart()
	map = _main.map
	wolf = map.get_node_or_null("Enemies/Wolf1")
	_check(wolf != null and wolf.state == DEAD, "riletto: il lupo è un cadavere")
	loot = wolf.get_node_or_null("Loot")
	_check(loot != null and loot.inventory.has_item(MEAT) and loot.inventory.get_item_count(BONE) == 1 and not loot.inventory.has_item(HIDE),
			"riletto: carne e 1 osso, senza pelle")
	_check(_player.inventory.has_item(HIDE), "riletto: la pelle è nello zaino")

	# 6. Zaino pieno: quello che non ci sta resta nel cadavere
	_player.inventory.add_item(STONE, 100000)
	loot.take_all(_player)
	_check(loot.inventory.has_item(MEAT) and not wolf.gone, "zaino pieno: la carne resta nel cadavere")
	_player.inventory.remove_item(STONE, 200)

	# 7. «Prendi tutto» dal pannello: si chiude, il cadavere sparisce e il salvataggio ha "gone"
	panel = _main.get_node("Hud/Root/LootPanel")
	_main.get_node("Hud")._open_loot(loot)
	_check(panel.visible and not panel.get_node("%TakeAll").disabled, "Bottino riaperto, Prendi tutto acceso")
	var bag: Control = _main.get_node("Hud/Root/InventoryPanel")
	await _tab()
	_check(not panel.visible and not bag.visible, "Tab mentre si rovista: chiude, lo Zaino non si apre")
	await _tab()
	_check(bag.visible, "Tab senza Bottino: apre lo Zaino")
	await _tab()
	_check(not bag.visible, "e lo richiude")
	_main.get_node("Hud")._open_loot(loot)
	panel._take_all()
	_check(not panel.visible, "svuotato: il Bottino si chiude")
	_check(wolf.gone and _player.inventory.has_item(MEAT), "presa la carne: il cadavere sparisce")
	await _frames(2)
	_check(not _player._loot_ring.visible, "cadavere vuoto: l'anello sparisce")
	await _frames(120)
	_check(not is_instance_valid(wolf), "cadavere tolto dalla scena")
	save_game.save()
	saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(saved.world.base.enemies.get(key) == "gone", "salvato: gone")

	# 8. La carne cura poco (a vita piena non si mangia)
	health = _player.health
	health.reset()
	_player.use_item(MEAT)
	_check(_player.inventory.has_item(MEAT), "a vita piena la carne resta")
	health.health = 50.0
	_player.use_item(MEAT)
	await _frames(45 + ceili(MEAT.heal_time * 60.0))   # il gesto di mangiare, poi la vita torna man mano
	_check(is_equal_approx(health.health, 50.0 + MEAT.heal) and not _player.inventory.has_item(MEAT), "la carne cura %d (%.1f)" % [MEAT.heal, health.health])

	# 9. La vita non torna da sola, nemmeno stando fermi
	health.health = 50.0
	await _frames(600)
	_check(is_equal_approx(health.health, 50.0), "in 10 s la vita non risale da sola (%.1f)" % health.health)

	# 10. Ritorno: oltre il suo territorio torna al punto camminando, con la vita piena
	var wolf2: Node3D = map.get_node("Enemies/Wolf2")
	_place(wolf2.global_position + Vector3(0.0, 0.0, 6.0))
	for i in 180:
		await physics_frame
		if wolf2.state == CHASE:
			break
	wolf2.health.damage(30.0)
	var home2: Vector3 = wolf2.home
	wolf2.home += Vector3(0.0, 0.0, -40.0)   # ora è oltre leash_range dal suo punto
	await _frames(30)
	_check(wolf2.state == RETURN and wolf2._anim.current_animation == wolf2.clip_walk, "torna camminando (%s)" % wolf2._anim.current_animation)
	wolf2.health.damage(5.0)
	await _frames(2)
	_check(wolf2.state == RETURN, "colpito col PG fuori dal territorio: continua a tornare")
	# Il PG rientra nel territorio vicino al lupo che torna: lo riattacca
	wolf2.home = wolf2.global_position + Vector3(0.0, 0.0, -10.0)
	await _frames(5)
	_check(wolf2.state == CHASE or wolf2.state == ATTACK, "PG di nuovo nel territorio: riattacca (stato %d)" % wolf2.state)
	wolf2.home = home2 + Vector3(0.0, 0.0, -40.0)
	await _frames(30)
	_check(wolf2.state == RETURN, "di nuovo fuori: torna")
	_place(wolf2.global_position + Vector3(-30.0, 0.0, 0.0))   # lontano ma dentro la mappa: nella nebbia si parte e la mappa si ferma
	wolf2.home = wolf2.global_position + Vector3(0.0, 0.0, -2.0)
	for i in 300:
		await physics_frame
		if wolf2.state == IDLE:
			break
	_check(wolf2.state == IDLE and is_equal_approx(wolf2.health.health, wolf2.health.max_health), "a casa: fermo e vita piena")

	# 11. Morte del PG: zaino vuoto, vestiti restano, si rinasce accanto al focolare
	var worn: int = _player.equipment.worn.size()
	panel = _main.get_node("Hud/Root/LootPanel")
	_main.get_node("Hud")._toggle(panel, true)
	_player.health.damage(1000.0)
	await _frames(5)
	_check(not panel.visible, "da morto il Bottino si chiude")
	_check(_player.inventory.slots.all(func(s): return s.is_empty()), "morto: zaino vuoto")
	await _frames(180)
	var spawn: Vector3 = get_first_node_in_group(&"hearth").global_position
	_check(_player.health.is_alive() and not _player.dead, "rinato con la vita piena")
	_check(_flat(_player.global_position - spawn).length() < 3.5, "rinato davanti al focolare (%.1f m)" % _flat(_player.global_position - spawn).length())
	_check(_player.equipment.worn.size() == worn and _player.held == SWORD, "vestiti e spada restano")

	print("WOLF ok" if _fails == 0 else "WOLF %d errori" % _fails)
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


func _restart() -> void:
	_main.queue_free()
	await process_frame
	await _start()


func _place(at: Vector3) -> void:
	var height: float = _main.map.terrain.data.get_height(at)
	_player.global_position = Vector3(at.x, height + 0.1, at.z)
	_player.velocity = Vector3.ZERO


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _tab() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.physical_keycode = KEY_TAB
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
