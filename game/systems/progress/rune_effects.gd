extends Node
## Quello che rune e doni dei re fanno fuori dai colpi (docs/progression.md → «Rune»), quando non basta una statistica
## (`RuneData.modifiers`): un posto solo, figlio di Progress, che ascolta i fatti di gioco. Le rune dei combattimenti le chiede
## chi colpisce, con `Progress.has(id)`.

const FERTILE := 1                     ## Jera: quante volte in più quello che si coglie a mano
const PICK_EVERY := 4                  ## Thurisaz: un pezzo in più ogni tanti colpi di piccone
const TREE_REACH := 5.0                ## Wunjo: metri entro cui l'albero che cade ne trascina un altro
const TREE_DELAY := 0.9                ## e dopo quanto cade
const WALK := 0.1                      ## Raidho
const CALM := 5.0                      ## secondi dall'ultimo colpo subito per dirsi fuori dal combattimento
const STATION_RUNE := 0.75             ## Kenaz: quota del tempo delle stazioni
const STATION_GIFT := 0.85             ## dono del Fabbro
const FIRST_BLOW := 0.4                ## dono del Cacciatore: danno in più a chi è ancora illeso
const NOT_PLANTS: Array[StringName] = [&"res_wood_base", &"res_wood_hard", &"res_stone_base"]   ## a mano, ma Jera non le raddoppia
const MAP_ICONS := "res://data/map_icons/"
## Ansuz fa restare sul bordo della minimappa tutto quello che si cerca; queste sono le cose che non si cercano.
const COMMON_ICONS: Array[String] = ["map_icon_tree", "map_icon_rock", "map_icon_building", "map_icon_enemy", "map_icon_corpse",
	"map_icon_corpse_opened", "map_icon_container_opened"]

var _hero: Node3D
var _hurt_at := -INF                   ## ora (s) dell'ultimo colpo subito
var _picks := 0
var _giving := false                   ## il pezzo in più passa dagli stessi segnali: non deve darne un altro
var _sought: Array[MapIconData] = []
var _rng := RandomNumberGenerator.new()   ## suo: le prove dei nemici contano sulla sequenza globale


func _ready() -> void:
	for file in ResourceLoader.list_directory(MAP_ICONS):
		if file.ends_with(".tres") and not file.get_basename() in COMMON_ICONS:
			var icon := load(MAP_ICONS + file) as MapIconData
			if icon and not icon.always:      # chi ci sta già sempre non dipende dalla runa
				_sought.append(icon)
	Progress.changed.connect(_apply)
	Progress.level_up.connect(func(_level: int) -> void: _heal_full.call_deferred())   # dopo che la vita massima è salita
	GameEvents.gathered.connect(_on_gathered)
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	GameEvents.crafted.connect(_on_made)
	GameEvents.produced.connect(_on_made)
	_apply()


## Quello che si tiene acceso o spento e basta.
func _apply() -> void:
	CraftingStation.pace = (STATION_RUNE if Progress.has(&"rune_kenaz") else 1.0) \
			* (STATION_GIFT if Progress.has_gift(&"gift_smith_3") else 1.0)
	for icon in _sought:
		icon.always = Progress.has(&"rune_ansuz")


## Statistiche che valgono solo in certi momenti: le somma Progress.stat a ogni lettura.
func boon(of_stat: StatModifier.Stat) -> float:
	if of_stat == StatModifier.Stat.MOVE_SPEED:
		return WALK if Progress.has(&"rune_raidho") and not fighting() else 0.0
	if of_stat == StatModifier.Stat.WEAPON_DAMAGE:
		return FIRST_BLOW if Progress.has_gift(&"gift_hunter_1") and _target_unhurt() else 0.0
	return 0.0


## In combattimento: colpiti da poco, o col bersaglio che ci ha visto (un manichino e chi dorme non contano).
func fighting() -> bool:
	var hero := _player()
	if not hero:
		return false
	if Time.get_ticks_msec() * 0.001 - _hurt_at < CALM:
		return true
	var foe: Node = hero.enemy_target.get_parent() if is_instance_valid(hero.enemy_target) and hero.enemy_target.is_alive() else null
	return foe != null and foe.has_method(&"unaware") and not foe.unaware()


func _target_unhurt() -> bool:
	var hero := _player()
	var foe: Health = hero.enemy_target if hero and is_instance_valid(hero.enemy_target) else null
	return foe != null and foe.is_alive() and foe.health >= foe.max_health


## Il PG di adesso: con «Nuova partita» è un altro nodo.
func _player() -> Node3D:
	if not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group(&"player") as Node3D if is_inside_tree() else null
		if _hero:
			_hero.health.damaged.connect(func(_amount: float, _from: Vector3) -> void: _hurt_at = Time.get_ticks_msec() * 0.001)
	return _hero


func _heal_full() -> void:
	var hero := _player()
	if hero:
		hero.health.heal(hero.health.max_health)


## Un pezzo raccolto da un nodo: Jera (piante), Thurisaz (piccone), Wunjo (l'ultimo colpo a un albero).
func _on_gathered(item: ItemData, quantity: int) -> void:
	var hero := _player()
	var node: ResourceNode = hero.target if hero else null
	if _giving or not is_instance_valid(node) or item != node.drop:
		return
	if node.tool == null:
		if Progress.has(&"rune_jera") and not item.id in NOT_PLANTS:
			_give(item, quantity * FERTILE)
	elif node.tool.tool_family == ItemData.ToolFamily.PICKAXE and Progress.has(&"rune_thurisaz"):
		_picks += 1
		if _picks % PICK_EVERY == 0:
			_give(item, 1)
	elif node.falls and node.hits == 0 and Progress.has(&"rune_wunjo"):
		_drag_down(node)


## Wunjo: l'albero in piedi più vicino a quello abbattuto cade a sua volta, spinto via da lui, e la sua legna entra nello
## zaino. Se non ci sta tutta resta in piedi.
func _drag_down(felled: ResourceNode) -> void:
	var from := felled.global_position
	var near: ResourceNode
	var best := TREE_REACH
	for other in felled.get_parent().get_children():
		var tree := other as ResourceNode
		if tree and tree != felled and tree.falls and tree.hits > 0 and tree.tier <= felled.tier \
				and tree.global_position.distance_to(from) < best:
			near = tree
			best = tree.global_position.distance_to(from)
	if not near:
		return
	await get_tree().create_timer(TREE_DELAY, false).timeout
	if not is_instance_valid(near) or near.hits <= 0 or not _player():
		return
	var wood := near.hits * near.drop_per_hit
	if not _player().inventory.can_add(near.drop, wood):
		return
	near.hits = 1
	near.hit(from)
	_give(near.drop, wood)


## Fehu e il Coltello del Cacciatore: un pezzo in più di quello che c'è già nel cadavere.
func _on_enemy_killed(data: EnemyData, enemy: Node3D) -> void:
	var more := int(Progress.has(&"rune_fehu")) + int(Progress.has_gift(&"gift_hunter_3") and not data.biped)
	var loot := LootContainer.of(enemy)
	if more > 0 and loot:
		var kinds: Array = data.drops.keys()
		if not kinds.is_empty():
			loot.fill({kinds[_rng.randi() % kinds.size()]: more})


## Gebo: un cibo o una cura in più, creato a mano o uscito da una stazione (uno zaino no: si usa ma non è un consumabile).
func _on_made(item: ItemData, quantity: int) -> void:
	if not _giving and Progress.has(&"rune_gebo") and item.can_use() and item.bag_size == 0:
		_give(item, quantity)


## Pezzi in più nello zaino, con la stessa notifica e contati dalla saga come gli altri. Quelli che non ci stanno si perdono.
func _give(item: ItemData, quantity: int) -> void:
	if not _player():
		return
	_giving = true
	_player().gather_item(item, quantity)
	_giving = false
