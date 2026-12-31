extends SceneTree
## Prova headless delle imprese (docs/progression.md → «Imprese»): i gradini si prendono una volta sola, coi fatti che esistono
## dall'inizio della partita, danno la loro Fama e all'ultimo la runa o il trofeo; una partita di prima li riceve tutti insieme;
## quando al gradino dopo manca poco un avviso lo dice una volta; ogni oro lascia qualcosa che in gioco vale, e il colpo pieno
## arriva ogni tanti nodi con lo stesso materiale;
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
	_events.announced_with.connect(func(title: String, text: String, _icons: Array) -> void: _titles.append("%s|%s" % [title, text]))
	_data()
	await _ladder()
	await _near()
	await _prizes()
	await _new_facts()
	await _gold()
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


## Al gradino dopo manca poco: un avviso, una volta; quello che era già vicino aprendo la partita non si dice.
func _near() -> void:
	var kept: Dictionary = _saga.tallies.duplicate()
	var had: Dictionary = _feats._save().duplicate(true)
	var told := func() -> Array: return _notices.filter(func(n: String) -> bool: return n.begins_with("Manca poco"))
	_saga.tallies = {}
	_feats._load({})
	await _frames(3)
	_notices.clear()
	_saga.note(&"gathered", &"res_wood_base", 53)
	await _frames(3)
	_check(told.call().is_empty(), "53 pezzi di legno su 60: ancora presto")
	for i in 3:
		_saga.note(&"gathered", &"res_wood_base", 2)
		await _frames(3)
	_check(told.call() == ["Manca poco al bronzo|Spaccalegna · 55/60"], "a 55 lo dice, una volta sola (%s)" % [told.call()])
	_saga.note(&"gathered", &"res_wood_base", 215)
	await _frames(3)
	_check(_feats.steps(_feat(&"feat_wood")) == 1 and told.call().back() == "Manca poco all'argento|Spaccalegna · 274/300", "e di nuovo per il gradino dopo (%s)" % [told.call()])
	_notices.clear()
	_feats._load(JSON.parse_string(JSON.stringify(_feats._save())))
	await _frames(3)
	_saga.note(&"gathered", &"res_wood_base", 1)
	await _frames(3)
	_check(_notices.is_empty(), "riaprendo la partita non lo ripete (%s)" % [_notices])
	_saga.tallies = kept
	_feats._load(had)
	await _frames(3)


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


## Ogni oro lascia qualcosa: è scritto, il codice lo nomina, e in gioco la differenza si misura.
func _gold() -> void:
	var code := _code("res://game/")
	var idle: Array = _feats.all().filter(func(feat: Resource) -> bool: return feat.prize() == "" or (feat.gives != "" and not code.contains('&"%s"' % feat.id)))
	_check(idle.is_empty(), "ogni oro lascia qualcosa %s" % [idle.map(func(feat: Resource) -> StringName: return feat.id)])
	_saga.tallies = {}
	_feats._load({})
	var plain := await _measures()
	var reached := {}
	for feat in _feats.all():
		reached[String(feat.id)] = 3
	_feats._load({"reached": reached})
	var gold := await _measures()
	for weapon: String in ["weapon_sword_steel", "weapon_axe_war", "weapon_spear_base"]:
		_check(plain[weapon] == 1.0 and gold[weapon] == 0.5, "%s: si consuma la metà (%s → %s)" % [weapon, plain[weapon], gold[weapon]])
	_check(gold.tool_axe_base == 1.0, "l'accetta no")
	_check(plain.raid == 1.0 and gold.raid == 0.0, "in un assalto le armi non si consumano")
	_check(gold.chests == plain.chests + 1, "un baule in più (%d)" % gold.chests)
	_check(gold.rest == plain.rest + 5, "Riposato: %d minuti invece di %d" % [gold.rest, plain.rest])
	_check(gold.food == plain.food * 2.0 and plain.food > 0.0, "un piatto dura %.0f s invece di %.0f" % [gold.food, plain.food])
	_check(plain.salve == gold.salve, "bende e unguenti no")
	_check(plain.dodge == 0.0 and gold.dodge == 4.0, "un colpo schivato ridà 4 di vita")
	_check(plain.crypts < 40 and gold.crypts == 40, "una cripta a ogni visita (prima %d su 40)" % plain.crypts)
	_check(not plain.seal and gold.seal, "chi porta il sigillo resta sulla minimappa")
	_check(is_equal_approx(gold.craft, plain.craft * 0.5), "a mano in metà tempo (%.1f s)" % gold.craft)
	_check(plain.free == [] and gold.free.size() == 1, "un urlo su cinque torna subito (%s)" % [gold.free])
	_check(plain.gaps.all(func(gap: int) -> bool: return gap >= 14 and gap <= 26) and plain.gaps.size() >= 2, "colpo pieno ogni 14–26 alberi intatti %s" % [plain.gaps])
	_check(gold.gaps.all(func(gap: int) -> bool: return gap <= 8) and gold.gaps.size() >= 7, "con l'oro ogni 4–8 %s" % [gold.gaps])
	_check(plain.woods.size() == 1 and gold.woods == plain.woods, "sempre la legna di tutto l'albero, né più né meno %s" % [plain.woods.keys()])
	_check(plain.worn.size() == 1 and gold.worn == plain.worn, "e la stessa usura dell'accetta %s" % [plain.worn.keys()])
	_feats._load({})


func _measures() -> Dictionary:
	var out := {}
	for id: String in ["weapon_sword_steel", "weapon_axe_war", "weapon_spear_base", "tool_axe_base"]:
		out[id] = _worn(load("res://data/items/%s/%s.tres" % ["tools" if id.begins_with("tool") else "weapons", id]))
	var raid: Node = get_first_node_in_group(&"raid")
	raid.phase = 2
	out.raid = _worn(load("res://data/items/weapons/weapon_sword_steel.tres"))
	raid.phase = 0
	out.chests = root.get_node("Hearth").max_chests()
	out.rest = root.get_node("Hearth").rest_minutes()
	_player.stats.clear_buffs()
	var stew: Resource = load("res://data/items/consumables/con_stew_hunter.tres")
	_player.inventory.clear()
	_player.inventory.add_item(stew)
	_player._consume(stew)
	out.food = _player.stats.buffs()[0].duration
	out.salve = _feats.buff_time(load("res://data/items/consumables/con_salve_base.tres"))
	_player.health.reset()
	_player.shield(0.0)
	_player.health.health -= 20.0
	_player._slipped = false
	_player._dodge_left = 0.3
	_player._on_avoided()
	_player._dodge_left = 0.0
	out.dodge = _player.health.health - (_player.health.max_health - 20.0)
	_saga.tallies["place:place_pine_forest"] = 5
	var crypts: GDScript = load("res://game/world/crypt/crypt_log.gd")
	out.crypts = range(40).filter(func(_i: int) -> bool: return crypts.hides_one(load("res://data/places/place_pine_forest.tres"))).size()
	out.seal = load("res://data/map_icons/map_icon_seal.tres").always
	out.craft = _main.get_node("Hud")._crafting._time_of(load("res://data/recipes/recipe_tool_axe_base.tres"))
	out.free = await _shouts()
	_fell(out)
	return out


## Consumo di un colpo di quello che si ha in mano.
func _worn(item: Resource) -> float:
	_player.held = item
	_player.held_wear = 0.0
	_player.use_up(item)
	_player.held = null
	return snappedf(_player.held_wear, 0.01)


## Cinque urli di fila: quali sono pronti appena usciti.
func _shouts() -> Array:
	_progress.songs.assign([&"galdr_flame"])
	_progress.slots.assign([&"galdr_flame"])
	var caster: Node = _player.galdr
	caster._shouts = 0
	var free := []
	for i in 5:
		caster._left.clear()
		caster.sing()
		await caster.sung
		if caster.left(caster.chosen()) <= 0.0:
			free.append(i)
		await _frames(60)
	return free


## Sessanta alberi intatti, un gesto a ognuno: ogni quanti il gesto li butta giù interi, con quanta legna e quanta usura.
func _fell(out: Dictionary) -> void:
	var scene: PackedScene = load("res://game/world/tree_fir/tree_fir.tscn")
	var axe: Resource = load("res://data/items/tools/tool_axe_base.tres")
	_player._to_full.clear()
	out.gaps = []
	out.woods = {}
	out.worn = {}
	var since := 0
	for i in 60:
		var pine: Node3D = scene.instantiate()
		_main.map.add_child(pine)
		pine.global_position = _player.global_position + Vector3(3.0, 0.0, 0.0)
		_player.inventory.clear()
		_player.inventory.add_item(axe)
		var hits: int = pine.hits
		_player._use_tool(pine, axe)
		since += 1
		if pine.is_queued_for_deletion():
			out.gaps.append(since)
			since = 0
			out.woods[_player.inventory.get_item_count(pine.drop) - hits * pine.drop_per_hit] = true
			out.worn[_player.inventory.most_worn(axe).wear - hits] = true
		else:
			pine.free()
	Engine.time_scale = 1.0


func _code(dir: String) -> String:
	var out := ""
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out += FileAccess.get_file_as_string(dir + file)
	for sub in DirAccess.get_directories_at(dir):
		out += _code(dir + sub + "/")
	return out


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
	var card: Node = page._grid.get_child(0)
	_check(card.studs.shown == 0 and _feats.steps(_feat(&"feat_songs")) == 1, "davanti quella col gradino nuovo, e la borchia manca ancora")
	await create_timer(0.9).timeout
	_check(card.studs.shown == 1 and page._grid.get_child(0) == card, "poi si pianta")
	_saga.note(&"killed", &"enemy_wolf", 1)
	await _frames(3)
	card = page._grid.get_child(0)
	_check(card.id == &"feat_songs" and card.studs.shown == 1, "la lista che si rifà non cambia chi sta davanti, né toglie la borchia")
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
