class_name ZoneProps
extends Node3D
## Contenuto di una zona (nodo `Props` della sua scena): alberi, rocce e raccoglibili rimessi a caso a ogni ingresso,
## con un seed nuovo (docs/world.md → «Zone che si azzerano»). Stesse regole della bozza della base
## (tools/godot/bake_base_draft.gd): Poisson con distanza minima, gruppetti dal rumore, metà delle rocce
## ai piedi di un albero, niente sul punto di partenza. Gruppi `Trees`, `Rocks`, `Pickups` come nella base (GameMap).
## Quali minerali ci sono lo dice la zona (`ore_rocks`, `ore_min`/`ore_max` giacimenti a visita): bosco di pini solo calcare,
## Pietraia anche ferro, 1–2 giacimenti (docs/gameplay.md → «Stazioni e metallo», docs/world.md → «Pietraia, cosa la distingue»).
## Facoltativi: massi e speroni non scavabili (`boulder`, messi per primi, gli altri li evitano) e nemici (`enemy`, sotto
## `Enemies`, lontani dall'arrivo e tra loro; tornano a ogni ingresso come il resto).
## Rovine (`ruins`, gruppo `Ruins`, dopo i massi): 1–2 diverse a visita, raccolte in un insediamento abbandonato, a volte
## col baule di risorse lavorate; sotto e attorno terra e ombra dipinte sul terreno, felci, alberi, ceppi, macerie e più
## raccoglibili (docs/world.md → «Mappe più vive», contenuto per zona in docs/balance.md → «Bottino delle rovine»).
## Funghi (`SHADE`, tra gli `extra_pickups`): solo ai piedi degli alberi, dal lato della camera; chi li cerca guarda lì.
## Oggetti bassi (scenario, gruppo `Decor`, dopo alberi e rocce): tronchi, cespugli… sparsi, metà ai piedi di un
## albero; assi e ossa (`ruin_decor`) attorno alle rovine. Il loro cerchio (`metadata/radius`) lo evitano raccoglibili e nemici.
## Ogni terra ha i suoi alberi (`tree_kinds`, docs/world.md → «Alberi: una famiglia per terra»), alcune anche contati (`rare_trees`),
## giacimenti contati per minerale (`ore_counts`), rupi su cui non si mette niente (`top`), roccia tinta (`rock_tint`).
## Bauli (ChestLoot, docs/balance.md → «Bottino delle rovine»): a ogni visita `simple_chests` semplici (il primo in una
## rovina), con `guarded_chance` uno sorvegliato (le guardie sono tra i nemici di oggi) e con `good_chance` uno buono, in
## fondo alla zona. Mai a meno di `chest_clear` m dall'arrivo. In più i sacchi dimenticati (`sacks`).
## Un luogo unico può portarsi le sentinelle (Marker3D `Post…` con `metadata/enemy`: ci va un nemico della zona, non uno in
## più) e il baule sorvegliato della visita (Marker3D `ChestSpot`, tabella `rich_*`). Uno che scava (`shape_ground`: la scala di una
## cripta) sta sui metri interi con la fronte alla camera, si fa il terreno da sé e davanti non ha alberi che lo nascondono.
## Nemici in branchi (`enemy_pack`, lo decide Seasons): quanti sono non cambia, cambia dove stanno. Uno su tre da solo, gli orsi
## sempre; gli altri insieme fra simili, bestie con bestie e gente con gente (docs/gameplay.md → «Nemici in gruppetti»).

const ROCK := preload("res://game/world/rock/rock.tscn")
const NEAR := 15.0                     ## metri dall'arrivo (`extra_near`)
const PICKUP_BRANCH := preload("res://game/world/pickup/pickup_branch.tscn")
const PICKUP_STONE := preload("res://game/world/pickup/pickup_stone.tscn")
const SHADE := ["res://game/world/pickup/pickup_mushroom.tscn", "res://game/world/pickup/pickup_mushroom_red.tscn"]
const SHADE_AT := Vector2(1.0, 1.7)    ## metri dal tronco a cui crescono
const SHADE_GAP := 3.0                 ## e tra un gruppo e l'altro
const SHADE_TRIES := 300               ## a vuoto di fila: ogni albero ha già i suoi, quelli che restano non crescono
const RUIN_CHEST := preload("res://game/world/ruins/ruin_chest.tscn")
const CHEST_FORGOTTEN := preload("res://game/world/zones/chests/chest_forgotten.tscn")
const CHEST_GUARDED := preload("res://game/world/zones/chests/chest_guarded.tscn")
const CHEST_HIDDEN := preload("res://game/world/zones/chests/chest_hidden.tscn")
const SACK := preload("res://game/world/zones/chests/sack_lost.tscn")
const GUARD := &"chest_guard"   ## segno di un nemico che sta a guardia di un baule
const WAY_WIDTH := 0.7    ## raggio sgombro davanti a un baule
const LEARNING := 2       ## prime visite al Bosco di pini: niente baule sorvegliato, due semplici
const RUBBLE := preload("res://assets/environment/rocks/limestone/rock_limestone_base_model_v03.glb")
const STUMP := preload("res://game/world/tree_fir/tree_fir_stump.tscn")   ## dentro un luogo: segna dove sta il ceppo di questa terra…
const LOG := preload("res://game/world/tree_fir/tree_fir_log.tscn")   ## …e il tronco a terra
const LOW_SCENES := ["res://game/world/ruins/ruin_bones.tscn", "res://game/world/ruins/ruin_planks.tscn"]   ## dentro un luogo si adagiano, coi tronchi (_lay_low)
const LEVEL_MAX := 1.3    ## dislivello che si spiana sotto un luogo unico (m); di più = parete o conca, altro posto
const LEVEL_FADE := 4.0   ## m di pendio attorno al ripiano
const VIEW_FRONT := Vector2(2.8, 9.0)  ## metri di lato, e davanti, da tenere liberi a un luogo che guarda la camera
const VIEW_TREES := Vector2(4.6, 10.0) ## …e dove un albero lo coprirebbe con la chioma: di lato, e a sud
const LONER := &"enemy_bear"            ## chi sta sempre da solo
const PACK_AT := Vector2(1.2, 2.2)     ## metri dal centro del branco a cui stanno i suoi
const PACK_ROAM := 2.0                 ## e quanto vagano dal loro punto, per restare insieme
const PACK_GAP := 12.0                 ## metri da tutti gli altri nemici: più di quanto vedono, non se ne tirano addosso due

@export var half := 20.0              ## fin dove si mettono le cose (m dal centro): l'inizio della nebbia
@export var tree_min_dist := 5.5
@export var tree_tries := 2000
@export var tree_max := 0             ## alberi al massimo (0 = senza limite)
@export_range(0.0, 1.0) var tree_chance := 1.0   ## quanti dei posti buoni diventano davvero un albero (Pietraia: pochi)
@export var tree_kinds: Array[PackedScene] = []   ## alberi di questa terra: vivi, secchi, spezzati; il ceppo del primo sta anche nei luoghi
@export var tree_odds := PackedFloat32Array()     ## peso di ognuno, stesso ordine
@export var rare_trees: Array[PackedScene] = []   ## alberi contati (legno duro): messi per primi, così a ogni visita ci sono
@export var rare_tree_counts: Array[Vector2i] = []   ## quanti di ognuno a visita, da–a
@export var top := 0.0                ## con le rupi (nodo `Cliffs`): oltre questa quota (m) è parete o tetto, non ci si mette niente
@export var rock_tint := Color.WHITE  ## tinta delle rocce da scavare (moltiplica la pietra; massi e rupi hanno il loro materiale)
@export var rocks := 10
@export var ore_rocks: Array[PackedScene] = []   ## giacimenti di minerale della zona (rock_iron.tscn…); vuoto = solo calcare
@export var ore_min := 0              ## giacimenti di minerale a visita, tra le `rocks` (scelti a caso)
@export var ore_max := 0
@export var ore_counts: Array[Vector2i] = []   ## giacimenti di ogni voce di `ore_rocks`, da–a, al posto di `ore_min`–`ore_max` presi a caso
@export var pickups := 24
@export_range(0.0, 1.0) var stone_share := 0.5   ## quota di sassi tra i raccoglibili (il resto rami)
@export var extra_pickups: Array[PackedScene] = []   ## altri raccoglibili a mano (ciuffi di fibre, cespugli di bacche, funghi), oltre ai `pickups`
@export var extra_pickup_counts: Array[Vector2i] = []   ## quanti a visita, da–a, per voce di `extra_pickups`
@export var extra_near := 0            ## quanti per voce stanno entro `NEAR` metri dall'arrivo: chi arriva ferito trova subito di che curarsi
@export var spawn_clear := 4.0        ## raggio libero attorno al punto di partenza
@export var boulder: PackedScene      ## masso non scavabile (boulder.tscn); null = niente massi
@export var boulder_count := 0
@export var boulder_material: Material   ## roccia dei massi (null = il calcare del modello)
@export_range(0.0, 1.0) var spur_share := 0.4    ## quota di speroni (alti e stretti) tra i massi
@export var boulder_clear := 8.0      ## massi a più di tanti metri dal punto di partenza
@export var ruins: Array[PackedScene] = []   ## rovine della zona (game/world/ruins/), diverse tra loro; vuoto = nessuna
@export var ruins_min := 0            ## rovine a visita
@export var ruins_max := 0
@export var ruin_clear := 16.0        ## rovine a più di tanti metri dal punto di partenza
@export var landmarks: Array[PackedScene] = []     ## luoghi unici (pietra runica, tumulo, tana…): ognuno una volta, dopo le rovine; `metadata/radius` = posto che occupa
@export var landmark_clear := 14.0    ## a più di tanti metri dal punto di partenza
@export var simple_chests := Vector2i(1, 1)        ## bauli semplici a visita, da–a
@export_range(0.0, 1.0) var guarded_chance := 0.0  ## visite col baule sorvegliato (dove c'è un luogo unico col suo `ChestSpot` lo dà quello, sempre)
@export_range(0.0, 1.0) var good_chance := 0.0     ## visite col baule buono
@export var chest_clear := 20.0                    ## bauli fuori dalle rovine a più di tanti metri dal punto di partenza
@export var sacks := Vector2i(0, 2)                ## sacchi dimenticati a visita, da–a
@export var chest_items: Array[ItemData] = []      ## cosa può esserci nel baule semplice (docs/balance.md → «Bottino delle rovine»)
@export var chest_counts: Array[Vector2i] = []     ## quanti, da–a, per voce
@export var chest_odds := PackedFloat32Array()     ## probabilità di ogni voce
@export var rich_items: Array[ItemData] = []       ## come `chest_*`, per il baule sorvegliato e quello buono
@export var rich_counts: Array[Vector2i] = []
@export var rich_odds := PackedFloat32Array()
@export var needed_items: Array[ItemData] = []     ## i materiali che questa terra dà a chi ne ha bisogno adesso (`ChestLoot.wanted`): ognuna i suoi
@export var ruin_ground_id := 1       ## texture di Terrain3D dipinta sotto le rovine (1 = terra)
@export_range(0.0, 1.0) var ruin_shade := 0.45   ## ombra di contatto ai piedi dei muri (color map)
@export var ruin_fern_id := 1         ## felce nell'instancer di Terrain3D (game/world/terrain/terrain_assets.tres)
@export var ruin_ferns := Vector2i(0, 0)      ## felci per rovina, da–a
@export var ruin_trees := Vector2i(0, 0)      ## alberi a ridosso di ogni rovina
@export var ruin_stumps := Vector2i(0, 0)     ## ceppi attorno
@export var ruin_rubble := Vector2i(0, 0)     ## sassi caduti dai muri (modello del calcare in piccolo, senza collisione)
@export_range(0.0, 1.0) var ruin_pickup_share := 0.0   ## quota dei raccoglibili messi attorno alle rovine
@export var ruin_decor: Array[PackedScene] = []   ## oggetti bassi attorno alle rovine (assi, ossa), a caso tra questi
@export var ruin_decor_count := Vector2i(0, 0)    ## per rovina, da–a
@export var decor: Array[PackedScene] = []        ## oggetti bassi sparsi nella zona (tronchi, cespugli…)
@export var decor_counts: Array[Vector2i] = []    ## quanti a visita, da–a, per voce di `decor`
@export var fern_groups := Vector2i(0, 0)    ## gruppetti di felci sparsi nella zona, da–a (felce `ruin_fern_id`)
@export var fern_per_group := Vector2i(2, 6)
@export var fern_scale := Vector2(0.7, 1.2)   ## scala delle felci sparse, da–a
@export var fern_tint := Color.WHITE     ## tinta delle felci in questa terra (bianco = quelle di sempre)
@export var ground_tint := Color.WHITE   ## tinta del suolo di tutta la zona, moltiplicata nel color map
@export_range(0.0, 1.0) var ground_patches := 0.0   ## quanto scuriscono le macchie larghe (0 = niente)
@export_range(0.0, 1.0) var ground_pools := 0.0     ## quanto è scura l'ombra sotto alberi, rocce e oggetti bassi (0 = niente)
@export var campfire: PackedScene    ## fuocherello spento con braci e fumo (ruin_campfire.tscn); null = nessuno
@export_range(0.0, 1.0) var campfire_chance := 0.25   ## rovine con il fuocherello davanti
@export var crow: PackedScene         ## corvo (game/world/crow/crow.tscn); null = nessuno
@export var crows := Vector2i(0, 0)   ## corvi a visita, da–a
@export_range(0.0, 1.0) var crow_perched_share := 0.4   ## quota posati (su un muro di rovina o accanto alle ossa)
@export var crow_clear := 10.0       ## posati a più di tanti metri dal punto di partenza (non volano via subito)
@export var enemies: Array[PackedScene] = []   ## nemici della zona (draugr.tscn, wolf.tscn); vuoto = nessuno
@export var enemy_counts: Array[Vector2i] = []  ## quanti di ognuno a visita, da–a (stesso ordine di `enemies`)
var enemy_might := 1.0                       ## quanto valgono, vita e danni (ZoneRules.weaken_enemies: le prime uscite)
@export var enemy_clear := 20.0       ## nemici a più di tanti metri dal punto di partenza (più di vista + giro del draugr: entrando non ti vedono)
@export var enemy_edge := 8.0         ## e a più di tanti metri dal bordo (`half`): vagando non entrano nella nebbia
@export var enemy_gap := 7.0          ## e almeno a tanti metri tra loro (10–16 a visita: a volte due vicini)
var enemy_pack := Vector2i.ONE        ## in quanti stanno insieme, da–a (Seasons)

var place: PlaceData                  ## il luogo di questa visita (lo scrive ZoneRules.prepare; null nelle prove)

var _data: Terrain3DData
var _open := {}                       ## con le rupi: quadrati da 1 m dove si arriva a piedi dall'arrivo (vuoto = ovunque)
var _groves := FastNoiseLite.new()
var _boulders: Array[Vector3] = []    ## punto di ogni masso
var _boulder_r := PackedFloat32Array()   ## e il suo raggio a terra
var _ways: Array[Vector3] = []        ## davanti ai bauli, da tenere sgombro: un albero nel varco di una capanna lo chiuderebbe
var _ruins: Array[Node3D] = []
var _posts: Array[Marker3D] = []      ## posti di guardia dei luoghi unici
var _leveled := false                 ## qualche luogo unico ha spianato o scavato il terreno
var _views: Array[Rect2] = []         ## a sud di un luogo che guarda la camera: un albero lì lo coprirebbe


func _ready() -> void:
	var terrain: Terrain3D = get_parent().get_node("Terrain3D")
	var spawn: Vector3 = get_parent().get_node("SpawnPoint").position
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for arg in OS.get_cmdline_user_args():   # -- --seed=N: stesso contenuto a ogni avvio, per confrontare screenshot
		if arg.begins_with("--seed="):
			rng.seed = int(arg.get_slice("=", 1))
	_groves.seed = rng.randi()
	_groves.frequency = 0.05
	_data = terrain.data
	_find_paths(spawn)
	_place_boulders(rng, terrain.data, spawn)
	_place_ruins(rng, terrain.data, spawn)
	_place_landmarks(rng, terrain.data, spawn)
	_place_chests(rng, terrain.data, spawn)
	_dress_ruins(rng, terrain)
	var trees := _place_trees(rng, terrain.data, spawn)
	var rocks_at := _place_rocks(rng, terrain.data, spawn, trees)
	_place_decor(rng, terrain.data, spawn, trees, rocks_at)
	_shade_ground(terrain.data, trees, rocks_at)
	_place_ferns(rng, terrain, spawn, trees, rocks_at)
	_place_pickups(rng, terrain.data, spawn, trees)
	_place_enemies(rng, terrain.data, spawn, trees)
	_place_crows(rng, terrain.data, spawn)


## Massi (uniformi) e speroni (alti e stretti), affondati nel terreno; il raggio a terra serve agli altri per evitarli.
func _place_boulders(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> void:
	if not boulder or boulder_count <= 0:
		return
	var group := _group(&"Boulders")
	for k in boulder_count * 50:
		if _boulders.size() >= boulder_count:
			break
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		var spur := rng.randf() < spur_share
		var wide := rng.randf_range(1.5, 2.0) if spur else rng.randf_range(2.0, 3.0)
		var tall := rng.randf_range(2.5, 4.0) if spur else wide
		var r := Boulder.RADIUS * wide
		if _flat(p - spawn) < boulder_clear + r or _blocked(p, r + 3.0):
			continue
		var node: Boulder = boulder.instantiate()
		node.setup(wide, tall, rng.randf_range(0.25, 0.35), deg_to_rad(rng.randf_range(0.0, 10.0 if spur else 4.0)), rng, boulder_material)
		node.position = p
		_sit_boulder(node, r, data)
		node.rotation.y = rng.randf() * TAU
		group.add_child(node)
		_boulders.append(p)
		_boulder_r.append(r)


## Un masso a terra: affonda di quanto sporge il bordo della sua collisione, oltre a quanto affonda già il suo setup.
func _sit_boulder(node: Node3D, r: float, data: Terrain3DData) -> void:
	node.position.y = Ground.height(data, node.position) - Ground.overhang(data, node.position, Vector3.UP, r * 0.9)


## Rovine (scenario, a volte col baule): diverse tra loro, su terreno quasi piano, lontane dall'arrivo. La prima dove
## capita, le altre attorno a lei a 1–3 m di distacco (insediamento); la palizzata (`metadata/face_site`) di fianco, come
## un recinto. Il loro cerchio (`metadata/radius` della scena) va tra quelli dei massi: gli altri le evitano allo stesso modo.
func _place_ruins(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> void:
	if ruins.is_empty() or ruins_max <= 0:
		return
	var group := _group(&"Ruins")
	var kinds := ruins.duplicate()
	for i in kinds.size():   # mescolate col seed della zona
		var j := rng.randi_range(i, kinds.size() - 1)
		var t: PackedScene = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	var count := mini(rng.randi_range(ruins_min, ruins_max), kinds.size())
	for i in count:
		var node: Node3D = kinds[i].instantiate()
		var r: float = node.get_meta(&"radius")
		for k in (400 if i == 0 else 200):
			var p := Vector3(rng.randf_range(-half + r, half - r), 0, rng.randf_range(-half + r, half - r))
			if i > 0:
				var a := rng.randf() * TAU
				var r0: float = _ruins[0].get_meta(&"radius")
				p = Vector3(_ruins[0].position.x, 0, _ruins[0].position.z) + Vector3(cos(a), 0, sin(a)) * (r0 + r + rng.randf_range(1.0, 4.0))
			var low := _low_ground(p, r, data)
			if absf(p.x) > half - r or absf(p.z) > half - r or _flat(p - spawn) < ruin_clear + r \
					or _blocked(p, r + (2.0 if i == 0 else 0.8)) or low == INF:
				continue
			node.position = Vector3(p.x, low, p.z)
			node.rotation.y = rng.randf() * TAU
			if i > 0 and node.has_meta(&"face_site"):
				var to := _ruins[0].position - node.position
				node.rotation.y = atan2(to.x, to.z) + rng.randf_range(-0.4, 0.4)
			group.add_child(node)
			_ruins.append(node)
			_boulders.append(p)
			_boulder_r.append(r)
			break
		if not node.is_inside_tree():
			node.free()
			if i == 0:
				return


## Luoghi unici della zona (gruppo `Landmarks`): su terreno quasi piano, lontani dall'arrivo e da massi e rovine, rivolti
## verso chi arriva (la fronte è +Z). Un posto non trovato = il luogo oggi non c'è (avviso nel log).
func _place_landmarks(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> void:
	if landmarks.is_empty():
		return
	var group := _group(&"Landmarks")
	for scene in landmarks:
		var node: Node3D = scene.instantiate()
		var r: float = node.get_meta(&"radius", 1.5)
		var posts := node.find_children("Post*", "Marker3D")
		var clear := landmark_clear if posts.is_empty() else maxf(landmark_clear, enemy_clear)   # le sentinelle non vedono chi arriva
		clear = maxf(clear, node.get_meta(&"clear", 0.0))   # un luogo può volersi più lontano (scala di una cripta)
		var reach := half - r if posts.is_empty() else half - r - enemy_edge
		if _settle_site(group, node, rng, data, spawn, clear + r, reach) and node.has_node(^"ChestSpot"):
			_add_chest(node, rng, data, ChestLoot.Kind.GUARDED)


## Trova il posto a un luogo e ce lo mette (posti di guardia e terra battuta compresi). `hidden`: tra i posti buoni il più
## lontano dall'arrivo e da rovine e luoghi, meglio se accanto a un masso. false = nessun posto, e il luogo non c'è.
func _settle_site(group: Node3D, node: Node3D, rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, clear: float, reach: float,
		hidden := false) -> bool:
	var r: float = node.get_meta(&"radius", 1.5)
	var middle: Vector3 = node.get_meta(&"middle", Vector3.ZERO)   # il centro del suo cerchio, dove non è l'origine
	var digs := node.has_method(&"shape_ground")
	var best := Vector3.INF
	var best_score := -INF
	var good := 0
	for k in 900:
		var p := Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		if digs:
			p = p.round()
			if p.z - middle.z > half - VIEW_FRONT.y:                     # davanti ci si deve stare, fuori dalla nebbia
				continue
		if _flat(p - spawn) < clear or _blocked(p, r + (2.0 if k < 300 else 0.8)):
			continue
		if _low_ground(p, r, data, LEVEL_MAX if digs else 0.3) == INF and (k < 300 or _low_ground(p, r, data, LEVEL_MAX) == INF):   # nessun piano libero: poi si spiana
			continue
		var score := _hiding(p, spawn) if hidden else 0.0
		if score > best_score:
			best = p
			best_score = score
		good += 1
		if not hidden or good >= 14:
			break
	if best == Vector3.INF:
		push_warning("Zona: nessun posto per %s" % node.scene_file_path)
		node.free()
		return false
	var low := 0.0
	if digs:
		low = node.shape_ground(data, best - middle)
		_resit_boulders(best, r + LEVEL_FADE, data)
		_leveled = true
		_views.append(Rect2(best.x - middle.x - VIEW_TREES.x, best.z - middle.z, VIEW_TREES.x * 2.0, VIEW_TREES.y))
	else:
		low = _low_ground(best, r, data)
		if low == INF:
			low = _level_ground(best, r, data)
	node.position = Vector3(best.x, low, best.z) - middle
	node.rotation.y = 0.0 if digs else atan2(spawn.x - best.x, spawn.z - best.z) + rng.randf_range(-0.5, 0.5)
	group.add_child(node)
	_boulders.append(best)
	_boulder_r.append(r)
	var step := node.get_node_or_null(^"Doorstep") as Node3D
	if step:   # davanti a una porta si sta in piedi: niente sassi sul gradino
		_boulders.append(step.global_position)
		_boulder_r.append(0.6)
	for post: Marker3D in node.find_children("Post*", "Marker3D"):
		_posts.append(post)
	if node.has_meta(&"ground"):   # terra battuta sotto, come alle rovine
		_paint_ground(node, r, [], data)
	if node.has_meta(&"stain"):
		_stain(best, r, node.get_meta(&"stain"), data)
	return true


## Quanto un posto è nascosto: lontano dall'arrivo e da dove si passa comunque, vicino a un masso.
func _hiding(p: Vector3, spawn: Vector3) -> float:
	var score := minf(_flat(p - spawn), 50.0)
	for ruin in _ruins:
		score -= maxf(16.0 - _flat(p - ruin.position), 0.0)
	var marks := get_node_or_null(^"Landmarks")
	for mark: Node3D in marks.get_children() if marks else []:
		score -= maxf(14.0 - _flat(p - mark.position), 0.0)
	for boulder_at: Node3D in get_node(^"Boulders").get_children() if has_node(^"Boulders") else []:
		if _flat(p - boulder_at.position) < 5.5:
			return score + 6.0
	return score


## I bauli della visita (i sorvegliati dei luoghi unici ci sono già) e i sacchi dimenticati. Un posto non trovato = quel
## baule oggi non c'è; il primo semplice sta in una rovina, che c'è sempre.
func _place_chests(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> void:
	if not chest_items.is_empty():
		var group := _group(&"Chests")
		var learning: bool = place != null and place.id == &"place_pine_forest" \
				and (Engine.get_main_loop() as SceneTree).root.get_node(^"Saga").tally(&"place", place.id) < LEARNING
		var free := _ruins.duplicate()
		for n in 2 if learning else rng.randi_range(simple_chests.x, simple_chests.y):
			if not free.is_empty() and (n == 0 or rng.randf() < 0.5):
				_add_chest(free.pop_at(rng.randi() % free.size()), rng, data, ChestLoot.Kind.SIMPLE)
			else:
				_add_chest_site(group, CHEST_FORGOTTEN, ChestLoot.Kind.SIMPLE, rng, data, spawn)
		if not learning and rng.randf() < guarded_chance:
			_add_chest_site(group, CHEST_GUARDED, ChestLoot.Kind.GUARDED, rng, data, spawn)
		if not learning and rng.randf() < good_chance:
			_add_chest_site(group, CHEST_HIDDEN, ChestLoot.Kind.GOOD, rng, data, spawn)
		for n in rng.randi_range(sacks.x, sacks.y):
			_add_sack(group, rng, data, spawn)
	for site: Node3D in find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.get_parent().name in [&"Chests", &"Landmarks"]):
		_lay_low(site, data)
	if _leveled:
		var terrain: Terrain3D = get_parent().get_node(^"Terrain3D")
		data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
		terrain.collision.build()   # la collisione può essere già fatta, con le quote vecchie
		Ground.settle_instances(terrain)   # e così le felci salvate nel terreno


## Ossa, tronchi e funghi che fanno già parte di un luogo: inclinati e affondati come il terreno sotto (la scena li ha in
## piano). Un ceppo resta dritto e affonda soltanto. Ceppi e tronchi diventano quelli di questa terra; i funghi passano dal lato che la
## camera vede (+Z).
func _lay_low(site: Node3D, data: Terrain3DData) -> void:
	for node: Node3D in site.get_children().filter(func(n: Node) -> bool: return n.scene_file_path == STUMP.resource_path):
		var stump: Node3D = _stump_kind().instantiate()
		stump.transform = node.transform
		site.add_child(stump)
		node.free()
		var p := stump.global_position
		stump.global_position.y = Ground.height(data, p) - Ground.overhang(data, p, Vector3.UP, Ground.base_radius(stump))
	var logs := []
	for node: Node3D in site.get_children().filter(func(n: Node) -> bool: return n.scene_file_path == LOG.resource_path):
		var trunk: Node3D = _log_kind().instantiate()
		trunk.transform = node.transform
		site.add_child(trunk)
		node.free()
		logs.append(trunk)
	for node: Node3D in site.get_children().filter(func(n: Node) -> bool: return n in logs or n.scene_file_path in LOW_SCENES or n.scene_file_path in SHADE):
		if node.scene_file_path in SHADE and site.global_basis.z.z < 0.0:
			node.position.z *= -1.0
		var p := node.global_position
		var over := p.y - site.global_position.y
		if over > 0.1:                           # appoggiato su altro, non a terra
			continue
		if &"under" in node:
			node.global_transform = Ground.rest(data, p, node.global_rotation.y, node.global_basis.get_scale().x, node.under)[0]
			continue
		var tilt := Ground.lie(data, p, node.global_rotation.y).scaled(node.global_basis.get_scale())
		node.global_basis = tilt
		node.global_position.y = Ground.height(data, p) - 0.03 - Ground.overhang_box(data, p, tilt, node)


func _add_chest_site(group: Node3D, scene: PackedScene, kind: ChestLoot.Kind, rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> void:
	var node: Node3D = scene.instantiate()
	var r: float = node.get_meta(&"radius")
	var guarded := kind == ChestLoot.Kind.GUARDED
	if _settle_site(group, node, rng, data, spawn, maxf(chest_clear, enemy_clear) + r, half - r - (enemy_edge if guarded else 1.0),
			kind == ChestLoot.Kind.GOOD):
		_add_chest(node, rng, data, kind)


## Un sacco lasciato lì, vicino a una rovina o dove capita: roba da poco.
func _add_sack(group: Node3D, rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> void:
	var reach := half - 2.0
	for k in 60:
		var p := Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		if not _ruins.is_empty() and k < 30 and rng.randf() < 0.5:
			var ruin := _ruins[rng.randi() % _ruins.size()]
			p = ruin.position + Vector3.BACK.rotated(Vector3.UP, rng.randf() * TAU) * (float(ruin.get_meta(&"radius")) + rng.randf_range(0.8, 2.0))
		if maxf(absf(p.x), absf(p.z)) > reach or _flat(p - spawn) < boulder_clear or _blocked(p, 0.9) or _low_ground(p, 0.5, data) == INF:
			continue
		var sack: Node3D = SACK.instantiate()
		group.add_child(sack)
		sack.position = Vector3(p.x, Ground.height(data, p), p.z)
		sack.rotation.y = rng.randf() * TAU
		_boulders.append(p)
		_boulder_r.append(0.5)
		var found := ChestLoot.contents(ChestLoot.Kind.SACK, self, _ring(), {}, rng)
		sack.fill(found.items)
		return


func _ring() -> int:
	return place.difficulty if place else PlaceData.Difficulty.EASY


## Attorno a ogni rovina: terra e ombra di contatto dipinte sul terreno (una volta al caricamento, costo zero in gioco),
## felci nell'instancer, sassi caduti e ceppi. Pini e raccoglibili vicini li mettono `_place_trees` e `_place_pickups`.
func _dress_ruins(rng: RandomNumberGenerator, terrain: Terrain3D) -> void:
	if _ruins.is_empty():
		return
	var data := terrain.data
	var ferns: Array[Transform3D] = []
	for ruin in _ruins:
		var r: float = ruin.get_meta(&"radius")
		var walls := ruin.get_children().filter(func(n: Node) -> bool: return n is CollisionShape3D and n.shape is BoxShape3D)
		_paint_ground(ruin, r, walls, data)
		for k in rng.randi_range(ruin_ferns.x, ruin_ferns.y):
			var p := _by_wall(ruin, walls, rng, 0.15, 1.0)
			if p != Vector3.INF:
				p.y = Ground.height(data, p)
				ferns.append(Transform3D(Ground.lie(data, p, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.15)), p))
		for k in rng.randi_range(ruin_rubble.x, ruin_rubble.y):
			var p := _by_wall(ruin, walls, rng, 0.05, 1.4)
			if p == Vector3.INF:
				continue
			var stone: Node3D = RUBBLE.instantiate()
			ruin.add_child(stone)
			stone.global_position = Vector3(p.x, Ground.height(data, p) - 0.04, p.z)
			stone.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
			stone.scale = Vector3.ONE * rng.randf_range(0.12, 0.3)
		for k in rng.randi_range(ruin_stumps.x, ruin_stumps.y):
			for t in 20:
				var a := rng.randf() * TAU
				var p := Vector3(ruin.position.x, 0, ruin.position.z) + Vector3(cos(a), 0, sin(a)) * (r + rng.randf_range(0.6, 1.8))
				var sink := Ground.overhang(data, p, Vector3.UP, 0.3)   # raggio del ceppo
				if _blocked(p, 0.5) or not _clear_of_chest(ruin, p) or sink > Ground.MAX_SINK_UPRIGHT:
					continue
				var stump: Node3D = _stump_kind().instantiate()
				ruin.add_child(stump)
				stump.global_position = Vector3(p.x, Ground.height(data, p) - sink, p.z)
				stump.rotation.y = rng.randf() * TAU
				_boulders.append(p)
				_boulder_r.append(0.4)
				break
		for k in (rng.randi_range(ruin_decor_count.x, ruin_decor_count.y) if not ruin_decor.is_empty() else 0):
			var node: Node3D = ruin_decor[rng.randi() % ruin_decor.size()].instantiate()
			var dr: float = node.get_meta(&"radius", 0.5)
			for t in 20:
				var a := rng.randf() * TAU
				var p := Vector3(ruin.position.x, 0, ruin.position.z) + Vector3(cos(a), 0, sin(a)) * (r + dr + rng.randf_range(0.2, 1.2))
				if _blocked(p, dr) or not _clear_of_chest(ruin, p):
					continue
				var tilt := Ground.lie(data, p, rng.randf() * TAU)
				var sink := Ground.overhang_box(data, p, tilt, node)
				if sink > Ground.MAX_SINK:
					continue
				ruin.add_child(node)
				node.global_basis = tilt
				node.global_position = Vector3(p.x, Ground.height(data, p) - 0.03 - sink, p.z)
				_boulders.append(p)
				_boulder_r.append(dr)
				break
			if not node.is_inside_tree():
				node.free()
		if campfire and rng.randf() < campfire_chance:
			_add_campfire(ruin, r, rng, data)
	data.update_maps()
	_add_ferns(terrain, ferns)


func _add_ferns(terrain: Terrain3D, ferns: Array[Transform3D]) -> void:
	if ferns.is_empty():
		return
	var tints := PackedColorArray()   # la tinta sta nell'istanza: la felce è la stessa di tutte le mappe
	tints.resize(ferns.size())
	tints.fill(fern_tint.srgb_to_linear())
	terrain.instancer.add_transforms(ruin_fern_id, ferns, tints, true)


## Felci a gruppetti in tutta la zona (instancer di Terrain3D, come nella base): metà al bordo della chioma degli alberi (sotto,
## dall'alto, non si vedono), le altre quasi ovunque tranne dove il rumore dei boschetti è più basso; mai su tronchi, rocce, oggetti bassi, rovine o il punto di partenza.
func _place_ferns(rng: RandomNumberGenerator, terrain: Terrain3D, spawn: Vector3, trees: Array[Vector3], rocks_at: Array[Vector3]) -> void:
	if fern_groups.y <= 0:
		return
	var data := terrain.data
	var ferns: Array[Transform3D] = []
	for g in rng.randi_range(fern_groups.x, fern_groups.y):
		var c := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if rng.randf() < 0.5 and not trees.is_empty():
			var a := rng.randf() * TAU
			c = trees[rng.randi() % trees.size()] + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.5, 4.5)   # fuori dalla chioma
		elif _groves.get_noise_2d(c.x, c.z) < -0.3:
			continue
		for n in rng.randi_range(fern_per_group.x, fern_per_group.y):
			var p := c + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
			if absf(p.x) > half or absf(p.z) > half or _flat(p - spawn) < spawn_clear or _near(p, trees, 0.6) \
					or _near(p, rocks_at, 1.2) or _blocked(p, 0.2):
				continue
			p.y = Ground.height(data, p)
			ferns.append(Transform3D(Ground.lie(data, p, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(fern_scale.x, fern_scale.y)), p))
	_add_ferns(terrain, ferns)


## Suolo più cupo nel color map (una volta al caricamento, costo zero in gioco): tinta di tutta la zona, macchie
## larghe più scure dal rumore e pozze d'ombra sotto alberi, rocce e oggetti bassi (niente SSAO col renderer Mobile).
func _shade_ground(data: Terrain3DData, trees: Array[Vector3], rocks_at: Array[Vector3]) -> void:
	if ground_patches <= 0.0 and ground_pools <= 0.0 and ground_tint == Color.WHITE:
		return
	var patches := FastNoiseLite.new()
	patches.seed = _groves.seed + 1
	patches.frequency = 0.07
	var spots: Array[Vector3] = []
	var radii := PackedFloat32Array()
	for t in trees:
		spots.append(t)
		radii.append(3.2)
	for r in rocks_at:
		spots.append(r)
		radii.append(1.8)
	for i in _boulders.size():
		spots.append(_boulders[i])
		radii.append(_boulder_r[i] + 0.8)
	var reach := ceili(half + 8.0)
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			var p := Vector3(x, 0, z)
			var k := 1.0 - ground_patches * smoothstep(-0.2, 0.5, patches.get_noise_2d(x, z))
			var col := data.get_color(p)
			data.set_color(p, Color(col.r * k * ground_tint.r, col.g * k * ground_tint.g, col.b * k * ground_tint.b, col.a))
	for i in spots.size():
		var c := spots[i]
		var r := radii[i]
		for x in range(floori(c.x - r), ceili(c.x + r) + 1):
			for z in range(floori(c.z - r), ceili(c.z + r) + 1):
				var p := Vector3(x, 0, z)
				var d := _flat(c - p)
				if d < r:
					var k := 1.0 - ground_pools * pow(1.0 - d / r, 1.5)
					var col := data.get_color(p)
					data.set_color(p, Color(col.r * k, col.g * k, col.b * k, col.a))
	data.update_maps()


## Terra sotto la rovina che sfuma verso il bordo (bordo mosso dal rumore) e ombra di contatto ai piedi dei muri.
func _paint_ground(ruin: Node3D, r: float, walls: Array, data: Terrain3DData) -> void:
	var inv := ruin.global_transform.affine_inverse()
	var c := ruin.position
	var reach := r + 2.5
	for x in range(floori(c.x - reach), ceili(c.x + reach) + 1):
		for z in range(floori(c.z - reach), ceili(c.z + reach) + 1):
			var p := Vector3(x, c.y, z)
			var d := _flat(p - c)
			if d > reach:
				continue
			var k := (1.0 - smoothstep(r * 0.6, reach, d)) * clampf(0.75 + 0.6 * _groves.get_noise_2d(x * 4.0, z * 4.0), 0.0, 1.0)
			var cur := data.get_control_blend(p)
			var same := data.get_control_overlay_id(p) == ruin_ground_id
			if same or k > cur:
				data.set_control_overlay_id(p, ruin_ground_id)
				data.set_control_blend(p, maxf(k, cur) if same else k)
			var wall := INF
			for w: CollisionShape3D in walls:
				wall = minf(wall, _box_dist(inv * p, w))
			var shade := 1.0 - ruin_shade * pow(1.0 - smoothstep(0.0, 1.4, wall), 2.0)
			var col := data.get_color(p)
			data.set_color(p, Color(col.r * shade, col.g * shade, col.b * shade, col.a))


## Macchia di colore sul terreno (sangue di una carcassa), sfumata e mossa verso il bordo.
func _stain(c: Vector3, r: float, tint: Color, data: Terrain3DData) -> void:
	for x in range(floori(c.x - r), ceili(c.x + r) + 1):
		for z in range(floori(c.z - r), ceili(c.z + r) + 1):
			var p := Vector3(x, 0, z)
			var k := 1.0 - smoothstep(r * 0.25, r, _flat(p - c) + _groves.get_noise_2d(x * 9.0, z * 9.0) * r * 0.5)
			var col := data.get_color(p)
			data.set_color(p, col.lerp(Color(tint.r, tint.g, tint.b, col.a), k * tint.a))


## Un punto a terra fuori dai muri, a `near`–`far` m da uno di loro, lontano dal baule; INF se non lo trova.
func _by_wall(ruin: Node3D, walls: Array, rng: RandomNumberGenerator, near: float, far: float) -> Vector3:
	for t in 12:
		var w: CollisionShape3D = walls[rng.randi() % walls.size()]
		var h: Vector3 = (w.shape as BoxShape3D).size * 0.5
		var local := w.position + Vector3(rng.randf_range(-h.x - far, h.x + far), 0, rng.randf_range(-h.z - far, h.z + far))
		local.y = 0.0
		var dist := INF
		for v: CollisionShape3D in walls:
			dist = minf(dist, _box_dist(local, v))
		var p := ruin.global_transform * local
		if dist >= near and dist <= far and _clear_of_chest(ruin, p):
			return p
	return Vector3.INF


## Distanza in pianta da un box di collisione (0 dentro), in coordinate della rovina.
func _box_dist(local: Vector3, w: CollisionShape3D) -> float:
	var q: Vector3 = (local - w.position).abs() - (w.shape as BoxShape3D).size * 0.5
	return Vector2(maxf(q.x, 0.0), maxf(q.z, 0.0)).length()


## Lontano dal baule e dal posto davanti, dove si ferma il PG.
func _clear_of_chest(ruin: Node3D, p: Vector3) -> bool:
	for c in ruin.get_children():
		if c.has_node(^"Loot"):
			var front: Vector3 = c.global_position + c.global_transform.basis.z * 0.9
			return _flat(p - c.global_position) > 0.9 and _flat(p - front) > 0.7
	return true


## Spiana il terreno sotto un luogo unico (raggio `r`), sfumando nel pendio attorno: un ripiano, non un gradino.
func _level_ground(c: Vector3, r: float, data: Terrain3DData) -> float:
	var sum := 0.0
	var count := 0
	for x in range(floori(c.x - r), ceili(c.x + r) + 1):
		for z in range(floori(c.z - r), ceili(c.z + r) + 1):
			if _flat(Vector3(x, 0, z) - c) <= r:
				sum += data.get_height(Vector3(x, 0, z))
				count += 1
	var level := sum / count
	var reach := r + LEVEL_FADE
	for x in range(floori(c.x - reach), ceili(c.x + reach) + 1):
		for z in range(floori(c.z - reach), ceili(c.z + reach) + 1):
			var p := Vector3(x, 0, z)
			var k := 1.0 - smoothstep(r + 0.3, reach, _flat(p - c))
			if k > 0.0:
				data.set_height(p, lerpf(data.get_height(p), level, k))
	_resit_boulders(c, reach, data)
	_leveled = true
	return level


## I massi, posati per primi (stessi numeri di `_boulders`), seguono il terreno appena cambiato entro `reach` m da `c`.
func _resit_boulders(c: Vector3, reach: float, data: Terrain3DData) -> void:
	var stones := get_node_or_null(^"Boulders")
	for i in (stones.get_child_count() if stones else 0):
		if _flat(_boulders[i] - c) < reach + _boulder_r[i]:
			_sit_boulder(stones.get_child(i), _boulder_r[i], data)


## Un albero qui nasconderebbe alla camera un luogo che la guarda.
func _hides(p: Vector3) -> bool:
	return _views.any(func(view: Rect2) -> bool: return view.has_point(Vector2(p.x, p.z)))


## Il punto più basso del terreno sotto la rovina, o INF se il terreno pende troppo (la rovina galleggerebbe): dislivello
## oltre `most` m.
func _low_ground(p: Vector3, r: float, data: Terrain3DData, most := 0.3) -> float:
	var low := Ground.height(data, p)
	var high := low
	for i in 8:
		var a := TAU * i / 8.0
		var h := Ground.height(data, p + Vector3(cos(a), 0, sin(a)) * r * 0.8)
		low = minf(low, h)
		high = maxf(high, h)
	return low if high - low <= most else INF


## Un giro della tabella di un baule: oggetto → quanti (vuoto = niente uscito).
static func roll(rng: RandomNumberGenerator, what: Array[ItemData], counts: Array[Vector2i], odds: PackedFloat32Array) -> Dictionary:
	var out := {}
	for i in what.size():
		if rng.randf() < odds[i]:
			var n := rng.randi_range(counts[i].x, counts[i].y)
			if n > 0:
				out[what[i]] = n
	return out


func _add_chest(ruin: Node3D, rng: RandomNumberGenerator, data: Terrain3DData, kind: ChestLoot.Kind) -> void:
	var found := ChestLoot.contents(kind, self, _ring(), ChestLoot.now(), rng)
	var spot: Marker3D = ruin.get_node("ChestSpot")
	var chest: Node3D = RUIN_CHEST.instantiate()
	ruin.add_child(chest)
	chest.transform = spot.transform
	chest.global_position.y = Ground.height(data, chest.global_position)
	chest.dress(kind)
	chest.fill(found.items, found.worn)
	for k in 3:
		_ways.append(chest.global_position + chest.global_basis.z * 1.3 * (k + 1))


## Fuocherello spento accanto alla rovina, fuori dai muri, dal baule e dagli altri oggetti; braci a caso tra un fuoco e l'altro.
func _add_campfire(ruin: Node3D, r: float, rng: RandomNumberGenerator, data: Terrain3DData) -> void:
	var fire: Node3D = campfire.instantiate()
	var fr: float = fire.get_meta(&"radius", 0.75)
	for t in 30:
		var a := rng.randf() * TAU
		var p := Vector3(ruin.position.x, 0, ruin.position.z) + Vector3(cos(a), 0, sin(a)) * (r + fr + rng.randf_range(0.3, 1.5))
		var sink := Ground.overhang(data, p, Vector3.UP, fr * 0.6)   # cerchio di pietre
		if _blocked(p, fr) or not _clear_of_chest(ruin, p) or sink > Ground.MAX_SINK:
			continue
		ruin.add_child(fire)
		fire.global_position = Vector3(p.x, Ground.height(data, p) - 0.04 - sink, p.z)
		fire.rotation.y = rng.randf() * TAU
		(fire.get_node(^"Embers") as GeometryInstance3D).set_instance_shader_parameter(&"seed", rng.randf())
		_boulders.append(p)
		_boulder_r.append(fr)
		return
	fire.free()


## Corvi: alcuni posati (in cima a un muro di rovina o accanto alle ossa, lontani dall'arrivo), gli altri in cerchio.
func _place_crows(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> void:
	if not crow or crows.y <= 0:
		return
	var perches := _crow_perches(rng, data, spawn)
	var group := _group(&"Crows")
	for k in rng.randi_range(crows.x, crows.y):
		var bird: Crow = crow.instantiate()
		group.add_child(bird)
		if not perches.is_empty() and rng.randf() < crow_perched_share:
			bird.perch_at(perches.pop_at(rng.randi() % perches.size()), rng.randf() * TAU)
		else:
			var c := Vector3(rng.randf_range(-half, half) * 0.7, 0, rng.randf_range(-half, half) * 0.7)
			c.y = Ground.height(data, c)
			bird.circle(c, data)


func _crow_perches(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for ruin in _ruins:
		for w in ruin.get_children():
			if w is CollisionShape3D and w.shape is BoxShape3D:
				var size: Vector3 = w.shape.size
				var along := Vector3(size.x, 0, 0) if size.x > size.z else Vector3(0, 0, size.z)
				var top: Vector3 = w.global_transform * (along * rng.randf_range(-0.35, 0.35) + Vector3.UP * size.y * 0.5)
				out.append(top)
	for b in find_children("*", "Node3D", true, false):
		if b.scene_file_path.ends_with("ruin_bones.tscn"):
			var a := rng.randf() * TAU
			var p: Vector3 = b.global_position + Vector3(cos(a), 0, sin(a)) * 0.7
			p.y = Ground.height(data, p)
			out.append(p)
	var far: Array[Vector3] = []
	far.assign(out.filter(func(p: Vector3) -> bool: return _flat(p - spawn) > crow_clear))
	return far


## Il ceppo dell'albero più comune di questa terra.
func _stump_kind() -> PackedScene:
	var tree: ResourceNode = tree_kinds[0].instantiate()
	var kind := tree.stump
	tree.free()
	return kind


## Il tronco a terra di questa terra: quello che ha già sparso fra gli oggetti bassi.
func _log_kind() -> PackedScene:
	for low in decor:
		if low.resource_path.ends_with("_log.tscn"):
			return low
	return LOG


## L'albero che capita: uno di `tree_kinds` secondo i pesi.
func _pick_tree(rng: RandomNumberGenerator) -> PackedScene:
	var r := rng.randf()
	var total := 0.0
	for w in tree_odds:
		total += w
	for i in tree_kinds.size():
		r -= tree_odds[i] / total
		if r < 0.0:
			return tree_kinds[i]
	return tree_kinds[-1]


## Alberi contati (legno duro): ovunque nella zona, lontani tra loro (si cercano) e dall'arrivo.
func _place_rare_trees(group: Node3D, placed: Array[Vector3], rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> void:
	for i in rare_trees.size():
		for n in rng.randi_range(rare_tree_counts[i].x, rare_tree_counts[i].y):
			for k in 200:
				var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
				if _flat(p - spawn) < spawn_clear + 4.0 or _blocked(p, 1.2) or _hides(p) or _near(p, placed, 9.0 if k < 100 else tree_min_dist):
					continue
				if _add(group, rare_trees[i], p, data, rng):
					placed.append(p)
					break


func _place_trees(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> Array[Vector3]:
	var group := _group(&"Trees")
	var placed: Array[Vector3] = []
	_place_rare_trees(group, placed, rng, data, spawn)
	for ruin in _ruins:   # a ridosso delle rovine: l'insediamento sta nel bosco, non in uno spiazzo
		var r: float = ruin.get_meta(&"radius")
		for n in rng.randi_range(ruin_trees.x, ruin_trees.y):
			for k in 20:
				var a := rng.randf() * TAU
				var p := Vector3(ruin.position.x, 0, ruin.position.z) + Vector3(cos(a), 0, sin(a)) * (r + rng.randf_range(1.2, 2.5))
				if _flat(p - spawn) < spawn_clear + 2.0 or _blocked(p, 1.0) or _hides(p) or _near(p, placed, tree_min_dist * 0.7) \
						or absf(p.x) > half or absf(p.z) > half:
					continue
				if _add(group, _pick_tree(rng), p, data, rng):
					placed.append(p)
					break
	for k in tree_tries:
		if tree_max > 0 and placed.size() >= tree_max:
			break
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if _flat(p - spawn) < spawn_clear + 2.0 or _blocked(p, 1.0) or _hides(p):
			continue
		if rng.randf() > (0.25 + 0.75 * smoothstep(-0.4, 0.4, _groves.get_noise_2d(p.x, p.z))) * tree_chance:
			continue
		var ok := true
		for q in placed:
			if _flat(q - p) < tree_min_dist:
				ok = false
				break
		if not ok:
			continue
		if _add(group, _pick_tree(rng), p, data, rng):
			placed.append(p)
	return placed


func _place_rocks(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, trees: Array[Vector3]) -> Array[Vector3]:
	var group := _group(&"Rocks")
	var at: Array[Vector3] = []
	var kinds: Array[PackedScene] = []   # un giacimento per voce
	for i in ore_counts.size():
		for n in rng.randi_range(ore_counts[i].x, ore_counts[i].y):
			kinds.append(ore_rocks[i])
	if ore_counts.is_empty() and not ore_rocks.is_empty():
		for n in rng.randi_range(ore_min, ore_max):
			kinds.append(ore_rocks[rng.randi() % ore_rocks.size()])
	var ores := mini(kinds.size(), rocks)
	var placed := 0
	while placed < rocks:
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if rng.randf() < 0.5 and not trees.is_empty():
			var a := rng.randf() * TAU
			p = trees[rng.randi() % trees.size()] + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.0, 2.2)
		if _flat(p - spawn) < spawn_clear or _near(p, trees, 0.9) or _blocked(p, 1.0):
			continue
		# ogni roccia è un giacimento con probabilità giacimenti rimasti / rocce rimaste: esattamente `ores`, a caso
		var ore := rng.randi_range(1, rocks - placed) <= ores
		if not _add(group, kinds[ores - 1] if ore else ROCK, p, data, rng):
			continue
		if ore:
			ores -= 1
		at.append(p)
		placed += 1
	return at


## Oggetti bassi sparsi: metà ai piedi di un albero, lontani da tronchi, rocce, massi e rovine e tra loro; leggermente
## affondati (sui pendii non restano sospesi).
func _place_decor(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, trees: Array[Vector3], rocks_at: Array[Vector3]) -> void:
	if decor.is_empty():
		return
	var group := _group(&"Decor")
	for i in decor.size():
		for n in rng.randi_range(decor_counts[i].x, decor_counts[i].y):
			var node: Node3D = decor[i].instantiate()
			var r: float = node.get_meta(&"radius", 0.5)
			for k in 30:
				var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
				if rng.randf() < 0.5 and not trees.is_empty():
					var a := rng.randf() * TAU
					p = trees[rng.randi() % trees.size()] + Vector3(cos(a), 0, sin(a)) * (r + rng.randf_range(0.8, 2.0))
				if absf(p.x) > half or absf(p.z) > half or _flat(p - spawn) < spawn_clear + r or _near(p, trees, 0.5 + r) \
						or _near(p, rocks_at, 1.0 + r) or _blocked(p, r):
					continue
				if not Ground.settle(node, data, p, rng.randf() * TAU, rng.randf_range(0.85, 1.15), true):
					continue
				if not &"under" in node:
					node.position.y -= 0.05
				group.add_child(node)
				_boulders.append(p)
				_boulder_r.append(r)
				break
			if not node.is_inside_tree():
				node.free()


func _place_pickups(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, trees: Array[Vector3]) -> void:
	var group := _group(&"Pickups")
	var scenes: Array[PackedScene] = []   # rami e sassi, poi gli altri: stesse regole per tutti
	for i in pickups:
		scenes.append(PICKUP_STONE if i < roundi(stone_share * pickups) else PICKUP_BRANCH)
	var near: Array[int] = []             # quali di loro stanno vicino all'arrivo
	for i in extra_pickups.size():
		for n in rng.randi_range(extra_pickup_counts[i].x, extra_pickup_counts[i].y):
			if n < extra_near and not extra_pickups[i].resource_path in SHADE:
				near.append(scenes.size())
			scenes.append(extra_pickups[i])
	var grown: Array[Vector3] = []        # i funghi già messi
	var missed := 0
	var placed := 0
	while placed < scenes.size():
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		var shade := scenes[placed].resource_path in SHADE and not trees.is_empty()
		if shade:
			missed += 1
			if missed > SHADE_TRIES:
				placed += 1
				continue
			var tree := trees[rng.randi() % trees.size()]
			p = Vector3(tree.x, 0, tree.z) + Vector3.RIGHT.rotated(Vector3.UP, -rng.randf_range(-0.2, PI + 0.2)) * rng.randf_range(SHADE_AT.x, SHADE_AT.y)   # +Z: dietro il tronco non si vedrebbero
			if absf(p.x) > half or absf(p.z) > half or _near(p, grown, SHADE_GAP):
				continue
		elif placed in near:
			p = spawn + Vector3(rng.randf_range(-NEAR, NEAR), 0, rng.randf_range(-NEAR, NEAR))
			if absf(p.x) > half or absf(p.z) > half or _flat(p - spawn) > NEAR:
				continue
		elif not _ruins.is_empty() and rng.randf() < ruin_pickup_share:
			var ruin := _ruins[rng.randi() % _ruins.size()]
			var a := rng.randf() * TAU
			p = Vector3(ruin.position.x, 0, ruin.position.z) + Vector3(cos(a), 0, sin(a)) * (ruin.get_meta(&"radius") + rng.randf_range(0.7, 2.5))
		if _flat(p - spawn) < 1.5 or _near(p, trees, SHADE_AT.x - 0.05 if shade else 1.3) or _blocked(p, 0.6):
			continue
		if _add(group, scenes[placed], p, data, rng, true):   # posti a caso: l'ordine non conta
			placed += 1
			if shade:
				grown.append(p)
				missed = 0


## Nemici sparsi (zone miste: più draugr che lupi), lontani dall'arrivo, dal bordo e dai massi; si mettono come nella base (`Enemies`), e prendono lì il loro punto.
func _place_enemies(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, trees: Array[Vector3]) -> void:
	var scenes: Array[PackedScene] = []
	for i in enemies.size():
		for n in rng.randi_range(enemy_counts[i].x, enemy_counts[i].y):
			scenes.append(enemies[i])
	if scenes.is_empty():
		return
	var group := _group(&"Enemies")
	var placed: Array[Vector3] = []
	var camps: Array[Vector3] = []       # chi sta in un branco: da loro stanno lontani tutti, anche chi è solo
	for site in find_children("*", "SongStone", true, false):
		camps.append(site.position)      # le sue guardie si mettono dopo, accanto a lei
	_posts.sort_custom(func(a: Marker3D, b: Marker3D) -> bool: return _duty(a) < _duty(b))
	for post in _posts:   # prima le sentinelle dei luoghi unici, prese tra i nemici di oggi
		if post.get_parent().has_method(&"guest"):   # o chi un luogo si porta di suo (ZoneFinds), al posto di uno di loro
			_add_enemy(group, post.get_parent().guest(place), post.global_position, post.global_rotation.y, data)
			placed.append(post.global_position)
			scenes.pop_back()
			continue
		for i in scenes.size():
			if scenes[i].resource_path.get_file().get_basename() in str(post.get_meta(&"enemy", "")).split(","):
				var guard := scenes[i].instantiate() as Node3D
				if _duty(post) == 1:
					guard.set_meta(GUARD, true)   # chi porta il sigillo non se lo prende (SealBearer)
				_add_enemy(group, guard, post.global_position, post.global_rotation.y, data)
				placed.append(post.global_position)
				scenes.remove_at(i)
				break
	var packs := _packs(rng, scenes)
	while not packs.is_empty():
		var pack: Array = packs.pop_back()
		var spots := _camp(rng, pack.size(), spawn, trees, placed, camps)
		for i in pack.size():
			if not spots.is_empty():
				if pack.size() > 1:
					pack[i].wander_radius = minf(pack[i].wander_radius, PACK_ROAM)
				_add_enemy(group, pack[i], spots[i], rng.randf() * TAU, data)
			elif pack.size() > 1:
				packs.append([pack[i]])   # insieme non ci stanno: ognuno per sé
			else:
				pack[i].free()
		placed.append_array(spots)
		if spots.size() > 1:
			camps.append_array(spots)


## Un posto per ognuno di un branco di `count`, vicini tra loro e lontani da tutto il resto; vuoto = non si trova.
func _camp(rng: RandomNumberGenerator, count: int, spawn: Vector3, trees: Array[Vector3], placed: Array[Vector3], camps: Array[Vector3]) -> Array[Vector3]:
	var reach := half - enemy_edge
	var spots: Array[Vector3] = []
	for k in 2000:
		var center := Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		var turn := rng.randf() * TAU
		spots.clear()
		for i in count:
			var p := center if count == 1 else center + Vector3.BACK.rotated(Vector3.UP, turn + TAU * i / count) * rng.randf_range(PACK_AT.x, PACK_AT.y)
			if maxf(absf(p.x), absf(p.z)) > reach or _flat(p - spawn) < enemy_clear or _near(p, placed, enemy_gap if count == 1 else PACK_GAP) \
					or _near(p, camps, PACK_GAP) or _near(p, trees, 1.2) or _blocked(p, 1.5):
				break
			spots.append(p)
		if spots.size() == count:
			return spots
	return []


## Chi sta con chi. L'ultimo della lista si mette per primo: i branchi, che vogliono più posto.
func _packs(rng: RandomNumberGenerator, scenes: Array[PackedScene]) -> Array[Array]:
	var packs: Array[Array] = []
	var kin := {true: [], false: []}   # EnemyData.biped → chi
	var foes: Array = scenes.map(func(scene: PackedScene) -> Node: return scene.instantiate())
	for i in range(foes.size() - 1, 0, -1):   # mescolati col seed della visita
		var j := rng.randi_range(0, i)
		var other: Node = foes[i]
		foes[i] = foes[j]
		foes[j] = other
	var alone := foes.size() if enemy_pack.y < 2 else roundi(foes.size() / 3.0)
	foes.sort_custom(func(a: Node, b: Node) -> bool: return a.data.id == LONER and b.data.id != LONER)
	for foe: Node in foes:
		if packs.size() < alone or foe.data.id == LONER:
			packs.append([foe])
		else:
			kin[foe.data.biped].append(foe)
	for herd: Array in kin.values():
		while not herd.is_empty():
			var count := rng.randi_range(enemy_pack.x, enemy_pack.y)
			if herd.size() - count == 1:   # nessuno resta fuori da solo
				count += 1 if count < enemy_pack.y else -1
			packs.append(herd.slice(0, count))
			herd = herd.slice(count)
	return packs


## Chi si serve prima dei nemici di oggi: chi un luogo si porta di suo, poi le guardie di un baule, poi gli altri.
func _duty(post: Marker3D) -> int:
	return 0 if post.get_parent().has_method(&"guest") else 1 if post.get_parent().has_node(^"ChestSpot") else 2


func _add_enemy(group: Node3D, node: Node3D, p: Vector3, yaw: float, data: Terrain3DData) -> void:
	if &"might" in node:
		node.might *= enemy_might
	node.position = Vector3(p.x, Ground.height(data, p), p.z)   # prima di entrare: lì prende il suo punto di partenza
	node.rotation.y = yaw
	group.add_child(node)


func _group(group_name: StringName) -> Node3D:
	var group := Node3D.new()
	group.name = group_name
	add_child(group)
	return group


## `flat`: oggetto basso (raccoglibile) inclinato come il terreno; gli altri restano dritti. Tutti affondati di quanto
## sporge il bordo della base; false (e niente oggetto) se il punto è così ripido da doverli affondare troppo.
func _add(parent: Node3D, scene: PackedScene, p: Vector3, data: Terrain3DData, rng: RandomNumberGenerator, flat := false) -> bool:
	var node: Node3D = scene.instantiate()
	if not Ground.settle(node, data, p, rng.randf() * TAU, rng.randf_range(0.9, 1.1), flat):   # misure omogenee: i colpi sono cotti sull'altezza
		node.free()
		return false
	if node is Deposit:
		node.land_tint = rock_tint
	parent.add_child(node)
	return true


func _near(p: Vector3, spots: Array[Vector3], radius: float) -> bool:
	for q in spots:
		if _flat(q - p) < radius:
			return true
	return false


## Il punto cade su un masso (o a meno di `margin` m dal suo bordo), o tra le rupi dove non si arriva.
func _blocked(p: Vector3, margin: float) -> bool:
	for i in _boulders.size():
		if _flat(_boulders[i] - p) < _boulder_r[i] + margin:
			return true
	for way in _ways:
		if _flat(way - p) < WAY_WIDTH + margin:
			return true
	if _open.is_empty():
		return false
	for i in 8:
		if not _open.has(_square(p + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0) * margin)):
			return true
	return not _open.has(_square(p))


## Dove si arriva a piedi dal punto di partenza, tra le rupi: niente finisce in una tasca chiusa o su un tetto.
func _find_paths(spawn: Vector3) -> void:
	var cliffs := get_parent().get_node_or_null(^"Cliffs") as Cliffs
	if not cliffs:
		return
	var walls := {}
	for rock in cliffs.rocks:
		var r := Cliffs.radius(rock) + 0.6   # il corpo di chi ci passa accanto
		for x in range(floori(rock.origin.x - r), ceili(rock.origin.x + r) + 1):
			for z in range(floori(rock.origin.z - r), ceili(rock.origin.z + r) + 1):
				if _flat(Vector3(x, 0, z) - rock.origin) < r:
					walls[Vector2i(x, z)] = true
	var reach := ceili(half) + 1
	var todo: Array[Vector2i] = [_square(spawn)]
	_open[todo[0]] = _data.get_height(spawn)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if _open.has(n) or walls.has(n) or maxi(absi(n.x), absi(n.y)) > reach:
				continue
			var h := _data.get_height(Vector3(n.x, 0, n.y))
			if h < top and absf(h - _open[c]) < 0.7:
				_open[n] = h
				todo.append(n)


func _square(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.z))


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
