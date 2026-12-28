extends SceneTree
## Prova headless dei gesti di re, capi e bestie che hanno più di una mossa (docs/dungeon.md → «I gesti dei re», docs/combat.md → «I
## colpi dei nemici»): ogni mossa ha il suo gesto, arriva all'impatto nell'istante del colpo e poi si torna fermi; le braci partono
## dalla mano, chi carica frena o si schianta, passata la soglia di vita s'infuria una volta sola e poi si batte ancora.
##   timeout 170 godot --headless --path . --fixed-fps 60 --script tools/godot/test_king_moves.gd [-- king_smith,bear]
## Riga finale `KING MOVES ok`.

const FOLDER := "res://game/world/enemies/%s.tscn"
const ALL: Array[String] = ["king_hunter", "king_smith", "king_frost", "king_nameless", "raider_chief", "guard_chief", "draugr_axe", "bear", "raider",
	"undead_guard"]
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
const CHASE := 1                       ## Enemy.State
const ATTACK := 2
const CHARGE := 5                      ## EnemyMoveData.Shape
const LEAP := 5                        ## EnemyMoveData.Blow
const SHOUT := 7
const LATE := 0.05                     ## secondi della clip fra il colpo e il suo impatto: tre passi di fisica

var _bad := 0
var _player: CharacterBody3D
var _enemies: Node
var _ember: Script


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	seed(5)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_king_moves/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_player = current_scene.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_enemies = current_scene.map.get_node("Enemies")
	for enemy in _enemies.get_children():
		enemy.free()
	_player.shield(INF)
	_ember = load("res://game/world/enemies/thrown_ember.gd")
	var names := ALL.duplicate()
	for arg in OS.get_cmdline_user_args():
		names = Array(arg.split(","))
	for id: String in names:
		await _one(id)
	print("KING MOVES ok" if _bad == 0 else "KING MOVES NO: %d" % _bad)
	quit(1 if _bad else 0)


func _spawn(id: String) -> Node3D:
	var foe: Node3D = load(FOLDER % id).instantiate()
	_enemies.add_child(foe)
	foe.global_position = _player.global_position + Vector3(0.0, 0.0, -4.0)
	foe.home = foe.global_position
	await _frames(3)
	foe.wake(true)
	return foe


func _one(id: String) -> void:
	var foe := await _spawn(id)
	var still: Array = [foe.clip_idle, foe.clip_walk, foe.clip_run, foe.clip_dead]
	for move in foe.data.moves:
		move.then_chance = 0.0             # una alla volta
		var ways: Array = foe._gestures[move]
		var own := ways.all(func(way: Array) -> bool: return foe._anim.has_animation(way[0]) and not way[0] in still)
		var told := own and ways.all(func(way: Array) -> bool:
			return absf(foe._anim.get_animation(way[0]).get_meta(&"impact", way[1]) - way[1]) < 0.001 and _cues_on(foe, way[0]))
		if told:
			await _does(foe, id, move)
		else:
			_check(false, "%s, %s: gesto suo %s, impatto e segni al loro posto %s" % [id, move.id, own, told])
	if foe.fury:
		await _rages(foe, id)
	foe.free()
	_sweep(null)


## I segni nella clip cadono dentro il gesto, su ossa che quel corpo ha.
func _cues_on(foe: Node3D, clip: StringName) -> bool:
	var animation: Animation = foe._anim.get_animation(clip)
	return animation.get_meta(&"cues", []).all(func(one: Array) -> bool:
		return one[0] >= 0.0 and one[0] <= animation.length and foe._bones().find_bone(one[2]) >= 0)


## Gli fa fare solo quella mossa, ogni suo gesto, col PG alla distanza giusta: a che punto è la clip quando il colpo arriva?
func _does(foe: Node3D, id: String, move: Resource) -> void:
	var moves = foe._moves
	var ways: Array = foe._gestures[move]
	var one_clip: bool = move.one_gesture or move.at_player   # i colpi di fila stanno tutti nello stesso gesto
	var landed := 0
	var off := 0.0
	var embers := 0
	var ends := &""
	for round in ways.size():
		_ready_for(foe, move)
		foe._turns[move] = round
		moves.start(move)
		foe.state = ATTACK
		var due: Array = []                # colpi annunciati, in ordine
		var here := 0                      # …e quanti ne sono arrivati
		for i in 60 * 9:
			var at: float = foe._anim.current_animation_position
			await physics_frame
			for strike in moves._strikes:
				if not strike in due:
					due.append(strike)
			while here < due.size() and not due[here] in moves._strikes:
				var way: Array = ways[(round + (0 if one_clip else here)) % ways.size()]
				var impact: float = way[1] - (way[2] if move.shape == CHARGE and move.blow == LEAP else 0.0)
				if here == 0 or move.blow != SHOUT:   # un urlo è uno solo: i fulmini dopo cadono da sé
					off = maxf(off, absf(at - impact - (here * move.every if one_clip else 0.0)))
				here += 1
			embers = maxi(embers, _enemies.get_children().filter(func(n: Node) -> bool: return n.get_script() == _ember).size())
			if String(foe._anim.current_animation).begins_with("dash/") and foe._anim.current_animation != foe.clip_dash:
				ends = foe._anim.current_animation
			if moves.current != move:
				break
		landed += here
		foe._cooldown = 10.0
		await _frames(110)
	var rests: bool = foe._anim.current_animation in [foe.clip_idle, foe.clip_walk, foe.clip_run]
	var ok := landed > 0 and off <= LATE and rests
	var extra := ""
	if move.thrown:
		ok = ok and embers > 0
		extra = ", %d braci in volo" % embers
	if move.shape == CHARGE and foe.get(&"dashes"):
		ok = ok and ends != &""
		extra = ", finisce con %s" % ends
	_check(ok, "%s, %s: %d colpi in %d gesti, il più fuori tempo di %.3f s, poi %s%s" % [id, move.id, landed, ways.size(), off, foe._anim.current_animation, extra])
	_sweep(foe)


func _ready_for(foe: Node3D, move: Resource) -> void:
	foe._moves.cancel()
	foe._moves.phase = move.phase
	foe._held = 0.0
	foe._cooldown = 10.0
	foe.state = CHASE
	foe.health.reset()
	_put(foe, clampf((move.distance.x + move.distance.y) * 0.5, move.distance.x + 0.2, 5.5) if move.shape == CHARGE else clampf(move.distance.y - 0.4, move.distance.x + 0.1, 3.5))


## Sotto la soglia a metà di una mossa: finisce quella, poi s'infuria una volta sola, e dopo attacca ancora.
func _rages(foe: Node3D, id: String) -> void:
	var moves = foe._moves
	_ready_for(foe, foe.data.moves[0])
	moves.reset()
	foe._cooldown = 0.0
	while not moves.current:
		await physics_frame
	var first: Resource = moves.current
	foe.health.damage(foe.health.max_health * (1.0 - foe.data.phases[0]) + 5.0, _player.global_position, _player)
	var during: bool = foe._anim.current_animation != &"moves/fury"
	while moves.current == first:
		await physics_frame
	await _frames(3)
	var angry: bool = foe._anim.current_animation == &"moves/fury" and foe._held > 0.5 and moves.current == null
	var long: float = foe._held
	var again := false
	for i in 60 * 5:
		await physics_frame
		if moves.current:
			again = true
			break
	_check(during and angry and again and not foe._fury_due and moves.phase == 2, "%s: finisce la mossa, s'infuria %.1f s e riattacca" % [id, long])


func _put(foe: Node3D, far: float) -> void:
	foe.global_position = foe.home
	foe.rotation.y = 0.0
	_player.global_position = foe.global_position + Vector3(0.0, 0.0, far)
	_player.velocity = Vector3.ZERO


## Via tutto quello che ha lasciato in giro, compagni chiamati compresi.
func _sweep(foe: Node3D) -> void:
	for n in _enemies.get_children():
		if n != foe:
			n.queue_free()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
