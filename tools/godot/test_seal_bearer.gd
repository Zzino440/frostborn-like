extends SceneTree
## Prova headless del portasigillo (docs/progression.md → «Le terre»): alla prima uscita in un anello non c'è, dalla seconda
## ce n'è uno solo, forte, lontano dall'arrivo, con una o due guardie e il suo segno sulla minimappa, senza un nemico in più;
## abbattuto dà il sigillo del suo anello, una volta, con l'avviso che dice quanti ne mancano.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_seal_bearer.gd
## Esce con 0 se tutto passa (riga finale `SEAL BEARER ok`), 1 altrimenti.

const SAVE := "user://test_seal_bearer/character.json"
const OUTINGS := 3                     ## uscite dopo la prima
const MOST := 16                       ## nemici al massimo in una zona
const FAR := 28.0
const SEAL_ICON := "map_icon_seal"
## Niente nomi di classe del gioco (Enemy…): con --script si compilano prima degli autoload (SaveGame).
const ELITE := 1                       ## EnemyData.Rank

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _notices: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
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
	Engine.max_fps = 0
	var progress: Node = root.get_node("Progress")
	load("res://game/systems/events/game_events.gd").notice.connect(
			func(_icon: Texture2D, title: String, text: String) -> void: _notices.append([title, text]))
	var forest: Resource = load("res://data/places/place_pine_forest.tres")
	var stones: Resource = load("res://data/places/place_stone_field.tres")

	# 1. Ogni sostituto ha la sua scena, forte davvero
	var bearer_script: GDScript = load("res://game/world/enemies/seal_bearer.gd")
	for common: String in bearer_script.STRONG:
		var strong: Resource = load("res://data/enemies/enemy_%s.tres" % bearer_script.STRONG[common])
		_check(strong.rank == ELITE and ResourceLoader.exists(bearer_script.SCENE % bearer_script.STRONG[common]),
				"al posto di %s: %s, forte" % [common, strong.display_name])

	# 2. Prima uscita: niente sigillo
	await _enter(forest)
	_check(_bearers().is_empty(), "alla prima uscita nessuno porta il sigillo")
	_check(progress.seals_of(1) == 0, "e non se ne hanno")

	# 3. Dalla seconda: uno solo, dove e con chi deve stare
	var kinds := {}
	for n in OUTINGS:
		var where: Resource = stones if n % 2 == 0 else forest
		await _enter(where)
		var enemies: Array = _main.map.get_node("Props/Enemies").get_children().filter(func(e: Node) -> bool: return e.has_method(&"wake"))
		var found := _bearers()
		var strong := enemies.filter(func(e: Node) -> bool: return e.data.rank == ELITE)
		_check(found.size() == 1 and strong.size() == 1 and enemies.size() <= MOST,
				"%s, uscita %d: un solo portasigillo su %d nemici" % [where.title, n + 2, enemies.size()])
		if found.is_empty():
			continue
		var elite: Node3D = found[0].get_parent()
		kinds[elite.data.id] = true
		var spawn: Vector3 = _main.map.get_node("SpawnPoint").global_position
		var away := _flat(elite.global_position - spawn)
		_check(away >= FAR and elite.get_node("MapMarker").icon.resource_path.contains(SEAL_ICON), "%s a %.0f m dall'arrivo, col suo segno" % [elite.data.display_name, away])
		var guards := enemies.filter(func(e: Node3D) -> bool: return e != elite and _flat(e.home - elite.global_position) <= 6.0)
		_check(guards.size() >= 1 and guards.all(func(g: Node3D) -> bool: return _flat(g.home - spawn) > 18.0), "con %d guardie vicino" % guards.size())
		_check(enemies.all(func(e: Node3D) -> bool: return e.home != Vector3.ZERO and is_finite(e.home.x)), "tutti al loro posto")

		# 4. Abbattuto: il sigillo, l'avviso, il teschio sulla minimappa
		_notices.clear()
		elite.health.damage(1.0e6, _player.global_position)
		await _frames(3)
		_check(progress.seals_of(1) == n + 1, "abbattuto: %d sigilli" % progress.seals_of(1))
		var told := _notices.filter(func(one: Array) -> bool: return one[1].contains("Tumulo del Cacciatore"))
		_check(told.size() == 1 and told[0][0].contains(str(n + 1)), "avviso «%s · %s»" % (told[0] if told else ["-", "-"]))
		_check(elite.get_node("MapMarker").icon.resource_path.contains("corpse"), "sulla minimappa resta il teschio")
		await _frames(100)
		_check(_bearers().is_empty(), "il chiarore si spegne")
	_check(progress.seals_of(2) == 0 and progress.seals_of(3) == 0, "solo il sigillo del suo anello")
	_check([forest, stones].all(func(land: Resource) -> bool: return progress.firsts.has("seal:" + land.id)) and progress.firsts.keys().filter(func(key: String) -> bool:
		return key.begins_with("seal:")).size() == 2, "e si ricorda da quali terre vengono")
	_check(kinds.size() >= 1, "chi l'ha portato: %s" % ", ".join(kinds.keys()))

	# 5. Resta nel salvataggio
	save_game.save()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(str(saved).contains("ring:1"), "la prima uscita nell'anello resta nel salvataggio")

	print("SEAL BEARER ok" if _fails == 0 else "SEAL BEARER %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Entra in una zona dal plastico, come il giocatore.
func _enter(where: Resource) -> void:
	_main._show_world_map(false)
	await _frames(3)
	_main._on_place_entered(where)
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(20)
	_player.health.invulnerable = true


func _bearers() -> Array:
	return root.find_children("SealBearer", "MeshInstance3D", true, false)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
