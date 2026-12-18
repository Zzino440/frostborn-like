class_name ZoneProps
extends Node3D
## Contenuto di una zona (nodo `Props` della sua scena): alberi, rocce e raccoglibili rimessi a caso a ogni ingresso,
## con un seed nuovo (docs/world.md → «Zone che si azzerano»). Stesse regole della bozza della base
## (tools/godot/bake_base_draft.gd): Poisson con distanza minima, gruppetti dal rumore, pini 60/20/20, metà delle rocce
## ai piedi di un albero, niente sul punto di partenza. Gruppi `Trees`, `Rocks`, `Pickups` come nella base (GameMap).
## Quali minerali ci sono lo dice la zona (`ore_rocks`, `ore_min`/`ore_max` giacimenti a visita): bosco di pini solo calcare,
## Pietraia anche ferro, 1–2 giacimenti (docs/gameplay.md → «Stazioni e metallo», docs/world.md → «Pietraia, cosa la distingue»).
## Facoltativi: massi e speroni non scavabili (`boulder`, messi per primi, gli altri li evitano) e nemici (`enemy`, sotto
## `Enemies`, lontani dall'arrivo e tra loro; tornano a ogni ingresso come il resto).

const TREES := [
	preload("res://game/world/tree_pine/tree_pine.tscn"),
	preload("res://game/world/tree_pine/tree_pine_dead.tscn"),
	preload("res://game/world/tree_pine/tree_pine_broken.tscn"),
]
const ROCK := preload("res://game/world/rock/rock.tscn")
const PICKUP_BRANCH := preload("res://game/world/pickup/pickup_branch.tscn")
const PICKUP_STONE := preload("res://game/world/pickup/pickup_stone.tscn")

@export var half := 20.0              ## fin dove si mettono le cose (m dal centro): l'inizio della nebbia
@export var tree_min_dist := 5.5
@export var tree_tries := 2000
@export var tree_max := 0             ## pini al massimo (0 = senza limite): zone allargate a 72 m con gli stessi pini di prima
@export_range(0.0, 1.0) var tree_chance := 1.0   ## quanti dei posti buoni diventano davvero un albero (Pietraia: pochi pini)
@export var rocks := 10
@export var ore_rocks: Array[PackedScene] = []   ## giacimenti di minerale della zona (rock_iron.tscn…); vuoto = solo calcare
@export var ore_min := 0              ## giacimenti di minerale a visita, tra le `rocks` (scelti a caso)
@export var ore_max := 0
@export var pickups := 24
@export_range(0.0, 1.0) var stone_share := 0.5   ## quota di sassi tra i raccoglibili (il resto rami)
@export var spawn_clear := 4.0        ## raggio libero attorno al punto di partenza
@export var boulder: PackedScene      ## masso non scavabile (boulder.tscn); null = niente massi
@export var boulder_count := 0
@export_range(0.0, 1.0) var spur_share := 0.4    ## quota di speroni (alti e stretti) tra i massi
@export var boulder_clear := 8.0      ## massi a più di tanti metri dal punto di partenza
@export var enemy: PackedScene        ## nemico della zona (wolf.tscn); null = nessuno
@export var enemy_min := 0
@export var enemy_max := 0
@export var enemy_clear := 16.0       ## nemici a più di tanti metri dal punto di partenza
@export var enemy_gap := 10.0         ## e almeno a tanti metri tra loro (isolati, non a branco)

var _groves := FastNoiseLite.new()
var _boulders: Array[Vector3] = []    ## punto di ogni masso
var _boulder_r := PackedFloat32Array()   ## e il suo raggio a terra


func _ready() -> void:
	var terrain: Terrain3D = get_parent().get_node("Terrain3D")
	var spawn: Vector3 = get_parent().get_node("SpawnPoint").position
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_groves.seed = rng.randi()
	_groves.frequency = 0.05
	_place_boulders(rng, terrain.data, spawn)
	var trees := _place_trees(rng, terrain.data, spawn)
	_place_rocks(rng, terrain.data, spawn, trees)
	_place_pickups(rng, terrain.data, spawn, trees)
	_place_enemies(rng, terrain.data, spawn, trees)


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
		node.setup(wide, tall, rng.randf_range(0.25, 0.35), deg_to_rad(rng.randf_range(0.0, 10.0 if spur else 4.0)), rng)
		node.position = Vector3(p.x, data.get_height(p), p.z)
		node.rotation.y = rng.randf() * TAU
		group.add_child(node)
		_boulders.append(p)
		_boulder_r.append(r)


func _place_trees(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> Array[Vector3]:
	var group := _group(&"Trees")
	var placed: Array[Vector3] = []
	for k in tree_tries:
		if tree_max > 0 and placed.size() >= tree_max:
			break
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if _flat(p - spawn) < spawn_clear + 2.0 or _blocked(p, 1.0):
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
		var r := rng.randf()
		_add(group, TREES[0 if r < 0.6 else (1 if r < 0.8 else 2)], p, data, rng)
		placed.append(p)
	return placed


func _place_rocks(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, trees: Array[Vector3]) -> void:
	var group := _group(&"Rocks")
	var ores := 0 if ore_rocks.is_empty() else mini(rng.randi_range(ore_min, ore_max), rocks)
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
		if ore:
			ores -= 1
		_add(group, ore_rocks[rng.randi() % ore_rocks.size()] if ore else ROCK, p, data, rng)
		placed += 1


func _place_pickups(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, trees: Array[Vector3]) -> void:
	var group := _group(&"Pickups")
	var placed := 0
	while placed < pickups:
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if _flat(p - spawn) < 1.5 or _near(p, trees, 1.3) or _blocked(p, 0.6):
			continue
		_add(group, PICKUP_STONE if placed < roundi(stone_share * pickups) else PICKUP_BRANCH, p, data, rng)   # posti a caso: l'ordine non conta
		placed += 1


## Nemici isolati, lontani dall'arrivo e dai massi; si mettono come nella base (`Enemies`), e prendono lì il loro punto.
func _place_enemies(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, trees: Array[Vector3]) -> void:
	if not enemy or enemy_max <= 0:
		return
	var group := _group(&"Enemies")
	var count := rng.randi_range(enemy_min, enemy_max)
	var placed: Array[Vector3] = []
	for k in 2000:
		if placed.size() >= count:
			break
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if _flat(p - spawn) < enemy_clear or _near(p, placed, enemy_gap) or _near(p, trees, 1.2) or _blocked(p, 1.5):
			continue
		var node: Node3D = enemy.instantiate()
		node.position = Vector3(p.x, data.get_height(p), p.z)
		node.rotation.y = rng.randf() * TAU
		group.add_child(node)
		placed.append(p)


func _group(group_name: StringName) -> Node3D:
	var group := Node3D.new()
	group.name = group_name
	add_child(group)
	return group


func _add(parent: Node3D, scene: PackedScene, p: Vector3, data: Terrain3DData, rng: RandomNumberGenerator) -> void:
	var node: Node3D = scene.instantiate()
	node.position = Vector3(p.x, data.get_height(p), p.z)
	node.rotation.y = rng.randf() * TAU
	node.scale = Vector3.ONE * rng.randf_range(0.9, 1.1)   # misure omogenee: i colpi sono cotti sull'altezza
	parent.add_child(node)


func _near(p: Vector3, spots: Array[Vector3], radius: float) -> bool:
	for q in spots:
		if _flat(q - p) < radius:
			return true
	return false


## Il punto cade su un masso (o a meno di `margin` m dal suo bordo).
func _blocked(p: Vector3, margin: float) -> bool:
	for i in _boulders.size():
		if _flat(_boulders[i] - p) < _boulder_r[i] + margin:
			return true
	return false


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
