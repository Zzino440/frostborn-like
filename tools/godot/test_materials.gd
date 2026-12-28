extends SceneTree
## Prova headless dei materiali stratificati, fase A (docs/gameplay.md → «Materiali stratificati, fase A»): fune a mano,
## telaio che fa tessuto, fucina che fa chiodi e lingotto dai rottami, conceria che fa strisce di pelle, lupo con 1 osso
## (fune a volte), bauli delle rovine con resina, rottami e strisce, fucina che non si crea senza minerale, ciuffi e
## cespugli nelle zone e nella base, funghi solo ai piedi degli alberi. Senza la scena del gioco: stazioni, lupo e zaino istanziati da soli.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_materials.gd
## Esce con 0 se tutto passa (riga finale `MATERIALS ok`), 1 altrimenti.

const R := "res://data/items/resources/"
const WOOD: ItemData = preload(R + "res_wood_base.tres")
const STONE: ItemData = preload(R + "res_stone_base.tres")
const ORE: ItemData = preload(R + "res_ore_iron_base.tres")
const INGOT: ItemData = preload(R + "res_ingot_iron_base.tres")
const PLANK: ItemData = preload(R + "res_plank_base.tres")
const LEATHER: ItemData = preload(R + "res_leather_base.tres")
const FIBER: ItemData = preload(R + "res_fiber_base.tres")
const BERRY: ItemData = preload(R + "res_berry_base.tres")
const ROPE: ItemData = preload(R + "res_rope_base.tres")
const CLOTH: ItemData = preload(R + "res_cloth_base.tres")
const NAIL: ItemData = preload(R + "res_nail_iron_base.tres")
const SCRAP: ItemData = preload(R + "res_scrap_iron_base.tres")
const STRIP: ItemData = preload(R + "res_leather_strip_base.tres")
const RESIN: ItemData = preload(R + "res_resin_base.tres")
const BONE: ItemData = preload(R + "res_bone_base.tres")
const SALVE: ItemData = preload("res://data/items/consumables/con_salve_base.tres")
const BANDAGE: ItemData = preload("res://data/items/consumables/con_bandage_base.tres")
const ROPE_RECIPE: Resource = preload("res://data/recipes/recipe_res_rope_base.tres")
const FORGE_RECIPE: Resource = preload("res://data/recipes/recipe_build_forge.tres")
const SALVE_RECIPE: Resource = preload("res://data/recipes/recipe_con_salve_base.tres")
const BANDAGE_RECIPE: Resource = preload("res://data/recipes/recipe_con_bandage_base.tres")
const WOLF: EnemyData = preload("res://data/enemies/enemy_wolf.tres")
const CRAFTING := "res://game/systems/crafting/crafting.gd"
const INVENTORY := "res://game/systems/inventory/inventory.gd"
const STATION := "res://game/systems/crafting/crafting_station.gd"
const NEW_ITEMS := [FIBER, BERRY, ROPE, CLOTH, NAIL, SCRAP, STRIP, RESIN, BONE, SALVE, BANDAGE]

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var crafting: GDScript = load(CRAFTING)
	var bag: Node = load(INVENTORY).new()
	root.add_child(bag)
	await process_frame

	# 1. Fune a mano: 3 fibre → 1, nel Crafting senza stazione
	bag.add_item(FIBER, 7)
	_check(ROPE_RECIPE.station == &"" and not ROPE_RECIPE.queued, "la fune si fa a mano")
	_check(crafting.craft(ROPE_RECIPE, bag) and crafting.craft(ROPE_RECIPE, bag), "2 funi da 6 fibre")
	_check(bag.get_item_count(ROPE) == 2 and bag.get_item_count(FIBER) == 1, "zaino: 2 funi e 1 fibra")
	_check(crafting.check(ROPE_RECIPE, bag) == 1, "con 1 fibra mancano ingredienti")

	# 2. Unguento e bende a mano, si usano dallo Zaino
	bag.add_item(FIBER, 1)
	bag.add_item(BERRY, 2)
	_check(crafting.craft(SALVE_RECIPE, bag) and bag.get_item_count(SALVE) == 1, "unguento: 2 fibre + 2 bacche")
	bag.add_item(CLOTH, 2)
	_check(crafting.craft(BANDAGE_RECIPE, bag) and bag.get_item_count(BANDAGE) == 1 and bag.get_item_count(ROPE) == 1,
			"bende: 2 tessuti + 1 fune")
	_check(SALVE.can_use() and BANDAGE.can_use() and BANDAGE.heal > SALVE.heal, "unguento cura poco, bende tanto")

	# 3. Fucina: senza minerale grezzo non si crea
	var b2: Node = load(INVENTORY).new()
	root.add_child(b2)
	await process_frame
	b2.add_item(WOOD, 40)
	b2.add_item(STONE, 40)
	b2.add_item(ROPE, 10)
	b2.add_item(PLANK, 10)
	_check(FORGE_RECIPE.ingredients.has(ORE), "la fucina chiede minerale di ferro")
	_check(crafting.check(FORGE_RECIPE, b2) == 1, "senza minerale la fucina non si crea")
	b2.add_item(ORE, FORGE_RECIPE.ingredients[ORE])
	_check(crafting.craft(FORGE_RECIPE, b2), "col minerale sì")

	# 4. Stazioni: telaio (tessuto), fucina (chiodi, lingotto dai rottami), conceria (strisce di pelle)
	root.get_node("Progress").level = 12   # telaio, chiodi e conceria aperti (i livelli si provano in test_gear.gd)
	var station: GDScript = load(STATION)
	station.clock_offset = 0.0
	var loom: Node = load("res://game/systems/building/pieces/build_loom.tscn").instantiate()
	var forge: Node = load("res://game/systems/building/pieces/build_forge.tscn").instantiate()
	var bench: Node = load("res://game/systems/building/pieces/build_tannery.tscn").instantiate()
	for s in [loom, forge, bench]:
		root.add_child(s)
	await process_frame
	_check(loom.station == &"loom" and loom.put(FIBER, 4) == 4 and loom.is_working(), "telaio: 4 fibre, lavora")
	station.clock_offset += loom.recipe().craft_time * 2 + 0.5
	loom.update()
	_check(loom.output.inventory.get_item_count(CLOTH) == 2 and loom.material.is_empty(), "telaio: 2 tessuti")

	forge.put(WOOD, 5)
	_check(forge.put(INGOT, 1) == 1 and forge.recipe().result == NAIL, "fucina: un lingotto sopra fa chiodi")
	station.clock_offset += forge.recipe().craft_time * 4 + 0.5
	forge.update()
	_check(forge.output.inventory.get_item_count(NAIL) == 4, "fucina: 1 lingotto + 1 legna → 4 chiodi")
	forge.output.inventory.remove_item(NAIL, 4)   # ritirati: l'uscita della fucina è una casella sola
	_check(forge.put(SCRAP, 4) == 4 and forge.recipe().result == INGOT, "fucina: 4 rottami fanno un lingotto")
	station.clock_offset += forge.recipe().craft_time + 0.5
	forge.update()
	_check(forge.output.inventory.get_item_count(INGOT) == 1 and forge.material.is_empty(), "fucina: lingotto dai rottami")

	_check(bench.put(LEATHER, 1) == 1, "conceria: cuoio sopra")
	station.clock_offset += bench.recipe().craft_time * 3 + 0.5
	bench.update()
	_check(bench.output.inventory.get_item_count(STRIP) == 3, "conceria: 1 cuoio → 3 strisce di pelle")

	# 5. Lupo: 1 osso sempre, la fune al 20% (dal 2026-12-21; erano 2 ossa e fune al 40%)
	_check(WOLF.drops.get(BONE, 0) == 1 and is_equal_approx(WOLF.chance_drops.get(ROPE, 0.0), 0.2), "lupo: 1 osso, fune al 20%")
	var ropes := 0
	for i in 30:
		var wolf: Node = load("res://game/world/enemies/wolf.tscn").instantiate()
		root.add_child(wolf)
		await process_frame
		wolf._on_died()
		var loot: Node = wolf.get_node("Loot")
		if loot.inventory.get_item_count(BONE) != 1 or loot.inventory.get_item_count(ROPE) > 1:
			_check(false, "cadavere: ossa %d, fune %d" % [loot.inventory.get_item_count(BONE), loot.inventory.get_item_count(ROPE)])
		ropes += loot.inventory.get_item_count(ROPE)
		wolf.queue_free()
	_check(ropes > 0 and ropes < 30, "30 lupi: osso sempre 1, fune in %d" % ropes)

	# 6. Bauli delle rovine e raccoglibili delle zone
	var forest: Node = _props("res://game/world/zones/pine_forest/pine_forest.tscn")
	var field: Node = _props("res://game/world/zones/stone_field/stone_field.tscn")
	_check(_odds(forest, RESIN) > 0.0 and _odds(forest, SCRAP) == 0.0, "bosco di pini: resina nei bauli, niente rottami")
	_check(_odds(field, SCRAP) > 0.0 and _odds(field, STRIP) > 0.0 and _odds(field, RESIN) == 0.0,
			"Pietraia: rottami e strisce nei bauli, niente resina")
	for props in [forest, field]:
		var paths: Array = props.extra_pickups.map(func(p: PackedScene) -> String: return p.resource_path)
		_check("res://game/world/pickup/pickup_fiber.tscn" in paths and "res://game/world/pickup/pickup_berry_bush.tscn" in paths,
				"%s: ciuffi di fibre e cespugli di bacche" % props.owner.name)
	_check(_grows(forest, "mushroom") and not _grows(forest, "mushroom_red") and not _grows(field, "mushroom"), "porcini nel bosco di pini, niente nella Pietraia")
	await _shade("res://game/world/zones/pine_forest/pine_forest.tscn", 6)
	await _shade("res://game/world/zones/dark_wood/dark_wood.tscn", 12)
	await _shade("res://game/world/zones/dead_forest/dead_forest.tscn", 3)
	var base := FileAccess.get_file_as_string("res://game/world/base/base.tscn")
	_check(base.count("instance=ExtResource(\"pickup_fiber\")") >= 10 and base.count("instance=ExtResource(\"pickup_berry\")") >= 3,
			"base: ciuffi e cespugli a terra")
	_check(base.contains("[node name=\"PlotFiber1\"") and base.contains("ExtResource(\"build_loom\")"), "base: ciuffi nel recinto, telaio negli Arredi")

	# 7. Ogni materiale nuovo dice dove si trova
	for item in NEW_ITEMS:
		_check(item.description.length() > 20, "%s ha la descrizione" % item.id)

	print("MATERIALS ok" if _fails == 0 else "MATERIALS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _grows(props: Node, kind: String) -> bool:
	return props.extra_pickups.any(func(p: PackedScene) -> bool: return p.resource_path == "res://game/world/pickup/pickup_%s.tscn" % kind)


## I funghi di una terra: almeno tanti gruppi, tutti accanto a un tronco e dal lato della camera (+Z).
func _shade(path: String, least: int) -> void:
	var zone: Node3D = load(path).instantiate()
	root.add_child(zone)
	await process_frame
	var trees := zone.get_node("Props/Trees").get_children()
	var groups := zone.get_node("Props/Pickups").get_children().filter(func(n: Node) -> bool: return "pickup_mushroom" in n.scene_file_path)
	var astray := 0
	for group: Node3D in groups:
		astray += int(not trees.any(func(t: Node3D) -> bool:
			var away: Vector3 = group.global_position - t.global_position
			var flat := Vector2(away.x, away.z).length()
			return flat > 0.9 and flat < 1.8 and away.z > -0.4))
	_check(groups.size() >= least and astray == 0, "%s: %d gruppi di funghi, lontani da un albero o dietro %d" % [zone.name, groups.size(), astray])
	zone.free()


func _props(path: String) -> Node:
	var zone: Node = (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)   # senza _ready: niente piazzamento
	var props: Node = zone.get_node("Props")
	props.owner = zone
	return props


## Probabilità che un baule della zona abbia quell'oggetto (0 = mai).
func _odds(props: Node, item: ItemData) -> float:
	var i: int = props.chest_items.find(item)
	return props.chest_odds[i] if i >= 0 else 0.0


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
