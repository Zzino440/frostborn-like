class_name ZoneProps
extends Node3D
## Contenuto di una zona (nodo `Props` della sua scena): alberi, rocce e raccoglibili rimessi a caso a ogni ingresso,
## con un seed nuovo (docs/world.md → «Zone che si azzerano»). Stesse regole della bozza della base
## (tools/godot/bake_base_draft.gd): Poisson con distanza minima, gruppetti dal rumore, pini 60/20/20, metà delle rocce
## ai piedi di un albero, niente sul punto di partenza. Gruppi `Trees`, `Rocks`, `Pickups` come nella base (GameMap).
## Quali minerali ci sono lo dice la zona (`ore_rocks`, `ore_chance`): bosco di pini solo calcare, Pietraia anche ferro
## (docs/gameplay.md → «Stazioni e metallo»).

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
@export var rocks := 10
@export var ore_rocks: Array[PackedScene] = []   ## giacimenti di minerale della zona (rock_iron.tscn…); vuoto = solo calcare
@export_range(0.0, 1.0) var ore_chance := 0.0    ## quota delle rocce che sono giacimenti di minerale
@export var pickups := 24
@export var spawn_clear := 4.0        ## raggio libero attorno al punto di partenza

var _groves := FastNoiseLite.new()


func _ready() -> void:
	var terrain: Terrain3D = get_parent().get_node("Terrain3D")
	var spawn: Vector3 = get_parent().get_node("SpawnPoint").position
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_groves.seed = rng.randi()
	_groves.frequency = 0.05
	var trees := _place_trees(rng, terrain.data, spawn)
	_place_rocks(rng, terrain.data, spawn, trees)
	_place_pickups(rng, terrain.data, spawn, trees)


func _place_trees(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3) -> Array[Vector3]:
	var group := _group(&"Trees")
	var placed: Array[Vector3] = []
	for k in tree_tries:
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if _flat(p - spawn) < spawn_clear + 2.0:
			continue
		if rng.randf() > 0.25 + 0.75 * smoothstep(-0.4, 0.4, _groves.get_noise_2d(p.x, p.z)):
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
	var placed := 0
	while placed < rocks:
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if rng.randf() < 0.5 and not trees.is_empty():
			var a := rng.randf() * TAU
			p = trees[rng.randi() % trees.size()] + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.0, 2.2)
		if _flat(p - spawn) < spawn_clear or _near(p, trees, 0.9):
			continue
		var ore := not ore_rocks.is_empty() and rng.randf() < ore_chance
		_add(group, ore_rocks[rng.randi() % ore_rocks.size()] if ore else ROCK, p, data, rng)
		placed += 1


func _place_pickups(rng: RandomNumberGenerator, data: Terrain3DData, spawn: Vector3, trees: Array[Vector3]) -> void:
	var group := _group(&"Pickups")
	var placed := 0
	while placed < pickups:
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		if _flat(p - spawn) < 1.5 or _near(p, trees, 1.3):
			continue
		_add(group, PICKUP_BRANCH if placed % 2 == 0 else PICKUP_STONE, p, data, rng)
		placed += 1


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


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
