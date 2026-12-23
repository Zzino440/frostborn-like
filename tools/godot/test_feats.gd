extends SceneTree
## Prova headless delle imprese (docs/progression.md → «Imprese»): i gradini si prendono una volta sola, coi fatti che esistono
## dall'inizio della partita, danno la loro Fama e all'ultimo la runa o il trofeo; una partita di prima li riceve tutti insieme;
## schivate vere e armi contano; la linguetta li elenca dalla più vicina.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_feats.gd
## Deve dare `FEATS ok`.

const SAVE := "user://test_feats/character.json"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _saga: Node
var _progress: Node
var _feats: Node
var _events: GDScript
var _notices: Array[String] = []
var _titles: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:   # senza il file si ripartirebbe da una copia
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_saga = root.get_node("Saga")
	_progress = root.get_node("Progress")
	_feats = _saga.feats
	_events = load("res://game/systems/events/game_events.gd")
	root.size = Vector2i(1280, 720)        # senza finestra sarebbe 64×64
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	_events.notice.connect(func(_icon: Texture2D, title: String, text: String) -> void: _notices.append("%s|%s" % [title, text]))
	_events.announced.connect(func(title: String, text: String) -> void: _titles.append("%s|%s" % [title, text]))
	_data()
	await _ladder()
	await _prizes()
	await _new_facts()
	await _page()
	await _old_save()
	print("FEATS ok" if _fails == 0 else "FEATS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## I dati: tre gradini che crescono, testi, icone, e nomi di cose che esistono.
func _data() -> void:
	var all: Array = _feats.all()
	_check(all.size() >= 18, "%d imprese" % all.size())
	var ids := {}
	for feat in all:
		ids[feat.id] = true
		if feat.goals.size() != 3 or feat.goals[0] >= feat.goals[1] or feat.goals[1] >= feat.goals[2] or feat.title == "" or feat.text == "" or feat.icon == null or feat.event == &"":
			_check(false, "%s: dati a posto" % feat.id)
	_check(ids.size() == all.size(), "nessun id doppio")
	var dirs := {&"killed": "res://data/enemies/", &"gathered": "res://data/items/resources/", &"made": "res://data/items/consumables/"}
	for feat in all:
		for target in feat.targets:
			if dirs.has(feat.event):
				_check(ResourceLoader.exists("%s%s.tres" % [dirs[feat.event], target]), "%s: %s esiste" % [feat.title, target])
	var prized := all.filter(func(feat: Resource) -> bool: return feat.rune or feat.trophy != null)
	_check(prized.size() >= 4, "%d danno di più all'ultimo gradino" % prized.size())


## Dieci lupi: bronzo, una volta sola.
func _ladder() -> void:
	var wolves := _feat(&"feat_wolves")
	_progress._load({})
	_saga.tallies = {}
	_feats._load({})
	for i in 9:
		_saga.note(&"killed", &"enemy_wolf")
	await _frames(3)
	_check(_feats.count(wolves) == 9 and _feats.steps(wolves) == 0, "nove lupi: ancora niente")
	_saga.note(&"killed", &"enemy_wolf_alpha")
	_notices.clear()
	var before := _fame()
	await _frames(3)
	_check(_feats.steps(wolves) == 1 and _fame() - before == 60, "dieci, contando il capobranco: bronzo e 60 di Fama")
	_check(_notices.any(func(n: String) -> bool: return n.begins_with("Impresa di bronzo|Branco dopo branco")), "con un avviso piccolo (%s)" % [_notices])
	before = _fame()
	_saga.note(&"killed", &"enemy_wolf")
	await _frames(3)
	_check(_feats.steps(wolves) == 1 and _fame() == before, "l'undicesimo non dà altro")
	_saga.note(&"killed", &"enemy_wolf", 29)
	await _frames(3)
	_check(_feats.steps(wolves) == 2 and _fame() - before == 150, "quaranta: argento e 150 di Fama")
	_check(_saga.tally(&"feat", &"feat_wolves") == 2, "la saga conta i gradini")


## Oro: trofeo o runa.
func _prizes() -> void:
	var trophy: Resource = _feat(&"feat_wolves").trophy
	_player.inventory.clear()
	_titles.clear()
	_saga.note(&"killed", &"enemy_wolf", 80)
	await _frames(3)
	_check(_player.inventory.has_item(trophy), "centoventi lupi: oro, e il trofeo è nello zaino")
	_check(_titles.any(func(t: String) -> bool: return t.begins_with("Branco dopo branco, d'oro")), "annunciato in grande (%s)" % [_titles])
	var points: int = _progress.runes_earned()
	_saga.note(&"killed", &"enemy_draugr", 180)
	await _frames(3)
	_check(_feats.steps(_feat(&"feat_dead")) == 3 and _progress.won_runes == 1, "centottanta morti: tre gradini in un colpo e una runa in più")
	_check(_progress.runes_earned() >= points + 1, "che si può incidere")
	_saga.note(&"killed", &"enemy_draugr", 200)
	await _frames(3)
	_check(_progress.won_runes == 1, "una volta sola")


## Schivata vera e arma che abbatte.
func _new_facts() -> void:
	var before: int = _saga.tally(&"dodged")
	_player.health.reset()
	_player.shield(5.0)
	_player.health.damage(10.0, _player.global_position + Vector3.RIGHT)
	_check(_saga.tally(&"dodged") == before, "lo scudo d'ingresso non è una schivata")
	_player.shield(0.0)
	await _frames(80)
	_player.dodge()
	await _frames(3)
	_player.health.damage(10.0, _player.global_position + Vector3.RIGHT)
	_player.health.damage(10.0, _player.global_position + Vector3.RIGHT)
	_check(_saga.tally(&"dodged") == before + 1, "un colpo che arriva mentre si rotola: schivato, una volta")
	await _frames(90)
	for id: String in ["weapon_spear_base", "weapon_sword_steel", "weapon_axe_war"]:
		var foe: Node3D = load("res://game/world/enemies/draugr.tscn").instantiate()
		_main.map.add_child(foe)
		foe.global_position = _player.global_position - _player.visual.global_basis.z * 1.1
		foe.set_physics_process(false)
		await _frames(2)
		foe.health.health = 1.0
		var weapon: Resource = load("res://data/items/weapons/%s.tres" % id)
		_player.held = weapon
		_player._blow = weapon.action
		_player._melee_hit(weapon)
		Engine.time_scale = 1.0
		var family := id.get_slice("_", 1)
		_check(_saga.tally(&"felled", StringName(family)) == 1, "abbattuto con: %s" % family)
		await _frames(3)
	_player.held = null
	var foe: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(foe)
	await _frames(2)
	foe.health.damage(9999.0, _player.global_position)
	_check(_saga.tally(&"felled") == 3, "chi non cade per l'arma non conta")
	await _frames(3)


## La linguetta: dalla più vicina, le mai cominciate nascoste, il pallino che si spegne.
func _page() -> void:
	_saga.tallies = {}
	_feats._load({})
	_saga.note(&"sung", &"galdr_shout", 14)          # 14 di 15
	_saga.note(&"killed", &"enemy_wolf", 5)          # 5 di 10
	_saga.note(&"day", &"", 1)                       # 1 di 10
	_saga.note(&"place", &"place_base", 6)           # casa non è un luogo visto
	await _frames(3)
	var listed: Array = _feats.listed().map(func(feat: Resource) -> StringName: return feat.id)
	_check(listed == [&"feat_songs", &"feat_wolves", &"feat_days"], "dalla più vicina al prossimo gradino (%s)" % [listed])
	_saga.note(&"sung", &"galdr_shout", 1)
	await _frames(3)
	_check(_feats.unseen == 1, "un gradino nuovo da guardare")
	var panel: Control = _main.get_node("Hud").open_panel(&"SagaPanel")
	panel.show_tab(&"story")
	await _frames(2)
	_check(panel._feats_dot.visible, "il pallino sulla linguetta")
	panel.show_tab(&"feats")
	await _frames(3)
	_check(_feats.unseen == 0 and not panel._feats_dot.visible, "guardata la lista si spegne")
	var page: Node = panel.get_node("%Feats")
	_check(page._grid.get_child_count() == 3 and page._note.text.contains(str(_feats.all().size() - 3)), "tre schede, le altre si contano e basta")
	_main.get_node("Hud").close_panels()


## Una partita cominciata prima delle imprese: i conti ci sono già, i gradini arrivano insieme, con un avviso solo.
func _old_save() -> void:
	_saga.tallies = {"killed:": 60, "killed:enemy_wolf": 45, "day:": 12, "sung:": 20, "made:": 30, "gathered:": 90, "gathered:res_wood_base": 90}
	_progress._load({})
	_notices.clear()
	var given: Array[int] = []
	var on_fame := func(amount: int, reason: String) -> void:
		if reason == "Imprese":
			given.append(amount)
	_progress.fame_gained.connect(on_fame)
	_feats._load({})
	await _frames(3)
	_progress.fame_gained.disconnect(on_fame)
	_check(_feats.steps(_feat(&"feat_wolves")) == 2 and _feats.total() == 6, "vecchia partita: sei gradini già suoi (%d)" % _feats.total())
	_check(given == ([60 * 5 + 150] as Array[int]), "con tutta la loro Fama in una volta (%s)" % [given])
	_check(_notices.filter(func(n: String) -> bool: return n.begins_with("Impres")).size() == 1, "e un avviso solo (%s)" % [_notices])
	var kept: Dictionary = JSON.parse_string(JSON.stringify(_feats._save()))
	var before := _fame()
	_feats._load(kept)
	await _frames(3)
	_check(_feats.total() == 6 and _fame() == before, "riletta: niente due volte")
	_saga.tallies = {}
	_feats._load({})
	await _frames(3)
	_check(_feats.total() == 0 and _feats.unseen == 0, "partita nuova: si riparte da zero")


# --- attrezzi -------------------------------------------------------------

func _feat(id: StringName) -> Resource:
	for feat in _feats.all():
		if feat.id == id:
			return feat
	return null


## Fama presa in tutto, livelli compresi.
func _fame() -> int:
	var sum: int = _progress.fame
	for at in range(1, _progress.level):
		sum += _progress.cost(at)
	return sum


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
