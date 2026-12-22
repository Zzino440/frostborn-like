extends SceneTree
## Prova headless delle rune (docs/progression.md → «Rune»): 24 segni diversi, tre famiglie da otto in ordine, fra cui
## scegliere il prossimo di ognuna, un effetto vero per tutte, e quelle fuori dai combattimenti provate in gioco: bottino,
## piccone, raccolta a mano, albero che ne trascina un altro, passo, stazioni, minimappa, creazione. Poi i tetti di quello che
## rune, doni e livello danno insieme.
## timeout 90 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_runes.gd
## Scrive su un file di prova (user://test_runes/), mai sul salvataggio vero.

const SAVE := "user://test_runes/character.json"
const PICKAXE: Resource = preload("res://data/items/tools/tool_pickaxe_base.tres")
const AXE: Resource = preload("res://data/items/tools/tool_axe_base.tres")
const BANDAGE: Resource = preload("res://data/items/consumables/con_bandage_base.tres")
const WOLF: Resource = preload("res://data/enemies/enemy_wolf.tres")
const GAME := "res://game/"
const BATTLE := "res://game/systems/combat/battle_runes.gd"   ## le rune dei combattimenti stanno qui
## Tetti della somma di rune, doni (uno per re) e livello: statistica → massimo (docs/progression.md → «Rune»).
const CEILINGS := {0: 2.0, 1: 0.04, 4: 0.25, 5: 0.1, 7: 0.18, 8: 0.5}

var _errors := 0
var _main: Node
var _progress: Node
var _player: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_progress = root.get_node("Progress")
	root.get_node("SaveGame").path = SAVE
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	DirAccess.remove_absolute(SAVE)
	_data()
	_branches()
	_effects_exist()
	_ceilings()
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	while _main.get_node("LoadingScreen").visible:
		await process_frame
	_player = _main.get_node("Player")
	_plain_statistics()
	_loot()
	_making()
	await _gathering()
	await _pace()
	DirAccess.remove_absolute(SAVE)
	print("RUNES %s" % ("ok" if _errors == 0 else "%d errori" % _errors))
	quit(0 if _errors == 0 else 1)


func _data() -> void:
	var runes: Array = _progress.runes()
	var ids := {}
	var said := {}
	var places := {}
	var bad := []
	for rune in runes:
		ids[rune.id] = true
		said[rune.text] = true
		places[Vector2i(rune.aett, rune.order)] = true
		var file: String = rune.resource_path.get_file().get_basename()
		if file != rune.id or not rune.glyph or rune.glyph.get_size() != Vector2(128, 128) or rune.title == "" \
				or rune.meaning.length() < 10 or rune.meaning.length() > 80 or rune.text.length() > 100:
			bad.append(rune.id)
	_check(runes.size() == 24 and ids.size() == 24 and said.size() == 24, "24 rune, tutte diverse")
	_check(bad.is_empty(), "segno, nome, significato ed effetto per tutte %s" % [bad])
	var complete := places.size() == 24
	for aett in 3:
		for order in range(1, 9):
			complete = complete and places.has(Vector2i(aett, order))
	_check(complete, "tre famiglie da otto, posti da 1 a 8")


## Si sceglie sempre la prossima di ogni famiglia; una famiglia finita non offre più niente.
func _branches() -> void:
	_progress._load({"level": 40, "kings": ["enemy_king_hunter", "enemy_king_smith", "enemy_king_frost", "enemy_king_nameless"]})
	_check(_progress.rune_points() == 24, "dal livello 34 coi quattro re: tutte le 24 rune (%d)" % _progress.rune_points())
	_check(_ids(_progress.choices()) == [&"rune_fehu", &"rune_hagalaz", &"rune_tiwaz"], "all'inizio: la prima di ogni famiglia")
	_check(not _progress.carve(_rune(&"rune_uruz")) and _progress.carved.is_empty(), "una runa più avanti non si incide")
	_progress.carve(_rune(&"rune_hagalaz"))
	_check(_ids(_progress.choices()) == [&"rune_fehu", &"rune_naudiz", &"rune_tiwaz"], "incisa Hagalaz tocca a Naudiz")
	var steps := 1
	while not _progress.choices().is_empty() and _progress.carve(_progress.choices()[0]):
		steps += 1
	_check(steps == 24 and _progress.rune_points() == 0, "si arriva a inciderle tutte (%d)" % steps)
	_progress.forget_runes()
	_check(_progress.carved.is_empty() and _progress.rune_points() == 24, "rincidere: tornano tutte da scegliere")


## Nessuna runa è solo un disegno: o dà una statistica, o il codice del gioco la nomina.
func _effects_exist() -> void:
	var code := _code(GAME)
	var idle := []
	for rune in _progress.runes():
		if rune.modifiers.is_empty() and not code.contains('&"%s"' % rune.id):
			idle.append(rune.id)
	if FileAccess.file_exists(BATTLE):
		_check(idle.is_empty(), "ogni runa fa qualcosa %s" % [idle])
	else:
		_check(idle.size() == 10, "manca %s: %d rune aspettano i combattimenti" % [BATTLE.get_file(), idle.size()])
	idle.clear()
	for gift in _progress.all_gifts():
		if gift.modifiers.is_empty() and not code.contains('&"%s"' % gift.id):
			idle.append(gift.id)
	_check(idle.is_empty(), "ogni dono fa qualcosa %s" % [idle])


func _code(dir: String) -> String:
	var out := ""
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out += FileAccess.get_file_as_string(dir + file)
	for sub in DirAccess.get_directories_at(dir):
		out += _code(dir + sub + "/")
	return out


## Tutte le rune, il dono più alto di ogni re e il livello massimo stanno sotto i tetti.
func _ceilings() -> void:
	for stat: int in CEILINGS:
		var total := 0.0
		for rune in _progress.runes():
			total += _of(rune.modifiers, stat)
		for king in _progress.KINGS:
			var best := 0.0
			for gift in _progress.gifts_of(king):
				best = maxf(best, _of(gift.modifiers, stat))
			total += best
		_check(total <= CEILINGS[stat] + 0.0001, "statistica %d: rune e doni danno al massimo %.3f (tetto %.3f)" % [stat, total, CEILINGS[stat]])


func _of(modifiers: Array, stat: int) -> float:
	var total := 0.0
	for modifier in modifiers:
		if modifier.stat == stat:
			total += modifier.value
	return total


func _plain_statistics() -> void:
	_carve([])
	var life: float = _player.health.max_health
	_carve([&"rune_uruz"])
	_check(_player.health.max_health == life + 25.0, "Uruz: %.0f → %.0f di vita" % [life, _player.health.max_health])
	_carve([&"rune_eihwaz"])
	_player.held_wear = 0.0
	_player.held = AXE
	_player.use_up(AXE)
	_check(is_equal_approx(_player.held_wear, 1.0 - 0.3333), "Eihwaz: un colpo consuma due terzi (%.2f)" % _player.held_wear)
	_player.held = null


func _loot() -> void:
	_carve([])
	var plain := _corpse_pieces()
	_carve([&"rune_fehu"])
	_check(plain > 0 and _corpse_pieces() == plain + 1, "Fehu: un pezzo in più nel cadavere (%d)" % plain)
	_progress._load({"level": 5, "kings": ["enemy_king_hunter"], "gifts": ["gift_hunter_3"]})
	_check(_corpse_pieces() == plain + 1, "Coltello del Cacciatore: un pezzo in più dalle bestie")


## Quanti pezzi restano in un cadavere col bottino del lupo (senza quelli a caso).
func _corpse_pieces() -> int:
	var corpse: Node3D = load("res://game/world/ruins/ruin_chest.tscn").instantiate()
	_main.map.add_child(corpse)
	var loot: Node
	for child in corpse.get_children():
		if child.has_method(&"fill"):
			loot = child
	loot.inventory.clear()
	loot.fill(WOLF.drops)
	_progress._effects._on_enemy_killed(WOLF, corpse)
	var total := 0
	for slot in loot.inventory.slots:
		total += slot.quantity
	corpse.free()
	return total


func _making() -> void:
	var events: GDScript = load("res://game/systems/events/game_events.gd")
	_player.inventory.clear()
	_carve([])
	events.crafted.emit(BANDAGE, 1)
	_check(_player.inventory.get_item_count(BANDAGE) == 0, "senza Gebo: niente in più")
	_carve([&"rune_gebo"])
	events.crafted.emit(BANDAGE, 1)
	_check(_player.inventory.get_item_count(BANDAGE) == 1, "Gebo: una benda in più, una sola")
	events.crafted.emit(PICKAXE, 1)
	_check(_player.inventory.get_item_count(PICKAXE) == 0, "Gebo: gli attrezzi no")

	var station: GDScript = load("res://game/systems/crafting/crafting_station.gd")
	_carve([])
	_check(station.pace == 1.0, "stazioni a tempo pieno")
	_carve([&"rune_kenaz"])
	_check(is_equal_approx(station.pace, 0.75), "Kenaz: tre quarti del tempo")

	var sought: Resource = load("res://data/map_icons/map_icon_iron.tres")
	var common: Resource = load("res://data/map_icons/map_icon_tree.tres")
	_carve([])
	_check(not sought.always, "senza Ansuz il ferro lontano non si vede")
	_carve([&"rune_ansuz"])
	_check(sought.always and not common.always, "Ansuz: il ferro lontano resta sul bordo della minimappa, gli alberi no")


func _gathering() -> void:
	var berries := _node("res://game/world/pickup/pickup_berry_bush.tscn")
	var branch := _node("res://game/world/pickup/pickup_branch.tscn")
	_carve([&"rune_jera"])
	_check(_gather(berries, null) == 4, "Jera: le bacche sono doppie")
	_check(_gather(branch, null) == 1, "Jera: i rami no")

	var rock := _node("res://game/world/rock/rock.tscn")
	rock.hits = 9
	_carve([&"rune_thurisaz"])
	var got := 0
	for i in 8:
		got += _gather(rock, PICKAXE)
	_check(got == 8 * rock.drop_per_hit + 2, "Thurisaz: otto colpi, due pezzi in più (%d)" % got)
	_player.target = null
	rock.free()

	var first := _node("res://game/world/tree_pine/tree_pine.tscn")
	var second := _node("res://game/world/tree_pine/tree_pine.tscn", Vector3(3.0, 0.0, 0.0))
	var far := _node("res://game/world/tree_pine/tree_pine.tscn", Vector3(9.0, 0.0, 0.0))
	_carve([&"rune_wunjo"])
	first.hits = 1
	_player.inventory.clear()
	var wood: int = _gather(first, AXE)
	var expected: int = second.hits * second.drop_per_hit
	var drop: Resource = second.drop
	await create_timer(1.2).timeout
	_check(not is_instance_valid(second), "Wunjo: l'albero vicino cade")
	_check(is_instance_valid(far) and far.hits > 1, "Wunjo: quello lontano resta in piedi, e la caduta non continua")
	_check(_player.inventory.get_item_count(drop) == wood + expected, "Wunjo: la sua legna è nello zaino (%d)" % expected)
	far.free()


func _pace() -> void:
	_carve([])
	var walk: float = _player.stats.factor(5)
	_carve([&"rune_raidho"])
	_check(is_equal_approx(_player.stats.factor(5), walk + 0.1), "Raidho: +10%% di passo (%.2f)" % _player.stats.factor(5))
	_player.health.invulnerable = false
	_player.health.damage(5.0)
	await process_frame
	_check(is_equal_approx(_player.stats.factor(5), walk), "Raidho: colpiti da poco non vale")


func _node(path: String, offset := Vector3.ZERO) -> Node3D:
	var node: Node3D = load(path).instantiate()
	_main.map.get_node("Props").get_child(0).add_child(node)
	node.global_position = _player.global_position + Vector3(1.0, 0.0, 1.0) + offset
	return node


## Un colpo (o una raccolta a mano) come lo dà il PG: quanti pezzi sono entrati nello zaino.
func _gather(node: Node3D, tool: Resource) -> int:
	var drop: Resource = node.drop
	var before: int = _player.inventory.get_item_count(drop)
	_player.target = node
	_player._harvest(node, tool)
	return _player.inventory.get_item_count(drop) - before


func _carve(ids: Array) -> void:
	_progress._load({"level": 5, "carved": ids})


func _rune(id: StringName) -> Resource:
	for rune in _progress.runes():
		if rune.id == id:
			return rune
	return null


func _ids(runes: Array) -> Array:
	return runes.map(func(rune: Resource) -> StringName: return rune.id)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_errors += 1
