extends SceneTree
## Prova headless degli zaini (docs/gameplay.md → «Zaino: caselle e zaini»), coi clic veri del mouse sul pannello: 15 caselle senza niente
## sulla schiena, ricette a mano, doppio clic per indossare, togliere e scambiare, trascinare sulla Schiena e via, le cose che non si perdono
## mai (con troppa roba lo zaino resta su e un avviso dice perché), salvataggio, partite vecchie, morte.
## Poi addosso: con ogni giacca e ogni elmo del gioco, e nudi, il sacco sta appoggiato alla schiena, gli spallacci fuori dalla stoffa in ogni
## gesto, la faretra di fianco.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_backpack.gd
## Esce con 0 se tutto passa (riga finale `BACKPACK ok`), 1 altrimenti.

const SAVE := "user://test_backpack/character.json"
const BAG: ItemData = preload("res://data/items/bags/bag_backpack_base.tres")
const RECIPE: RecipeData = preload("res://data/recipes/recipe_bag_backpack_base.tres")

const TRAVEL: ItemData = preload("res://data/items/bags/bag_backpack_travel.tres")
const TRAVEL_RECIPE: RecipeData = preload("res://data/recipes/recipe_bag_backpack_travel.tres")
const CLOTH: ItemData = preload("res://data/items/resources/res_cloth_base.tres")
const THICK: ItemData = preload("res://data/items/resources/res_cloth_thick.tres")

const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")
const SWORD: ItemData = preload("res://data/items/weapons/weapon_sword_steel.tres")
const WEAR := "res://data/items/wear/"
const BACK := ItemData.Slot.BACK
const DEEP := 0.4                      ## quanta parte di uno spallaccio può stare sotto la stoffa: l'ultimo quarto ci si infila apposta (PackFit.TUCK)

var _fails := 0
var _save: Node
var _player: CharacterBody3D
var _inv: Inventory
var _panel: Control
var _told := ""
var _last := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_save = root.get_node("SaveGame")
	_save.path = SAVE
	_save.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_player = current_scene.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	for i in 10:
		await physics_frame
	_inv = _player.inventory
	_panel = current_scene.get_node("Hud/Root/InventoryPanel")
	var hud: Node = current_scene.get_node("Hud")
	load("res://game/systems/events/game_events.gd").notice.connect(func(_icon: Texture2D, _title: String, text: String) -> void: _told = text)
	_player.unwear(BACK)
	_inv.clear()

	_check(_inv.slots.size() == 15, "zaino iniziale: %d caselle" % _inv.slots.size())
	await _recipes()
	hud._toggle(_panel, true)
	await _frames(3)
	await _double_clicks()
	await _dragging()
	await _too_much()
	hud._toggle(_panel, false)
	await _saving()
	await _dying()
	await _on_the_body()

	print("BACKPACK ok" if _fails == 0 else "BACKPACK: %d errori" % _fails)
	quit(1 if _fails else 0)


# --- ricette -------------------------------------------------------------------------------------------------------------

func _recipes() -> void:
	var crafting: Control = current_scene.get_node("Hud/Root/CraftingPanel")
	_check(RECIPE in crafting.recipes and RECIPE.station == &"", "ricetta nel Crafting, a mano")
	for item in RECIPE.ingredients:
		_inv.add_item(item, RECIPE.ingredients[item])
	_check(Crafting.craft_for(RECIPE, _player) and _bag() == BAG and _inv.slots.size() == 20, "creato a schiena vuota: subito addosso, %d caselle" % _inv.slots.size())

	var progress: Node = root.get_node("Progress")
	var level: int = progress.level
	var loom: Node = load("res://game/systems/building/pieces/build_loom.tscn").instantiate()
	root.add_child(loom)
	progress.level = TRAVEL_RECIPE.level - 1
	_check(loom.recipe_for(CLOTH) == null, "prima del livello %d il telaio non prende il tessuto" % TRAVEL_RECIPE.level)
	progress.level = TRAVEL_RECIPE.level
	var made: RecipeData = loom.recipe_for(CLOTH)
	_check(made != null and made.result == THICK and made.ingredients[CLOTH] == 2, "telaio: 2 tessuti, un tessuto spesso")
	loom.queue_free()
	_check(TRAVEL_RECIPE in crafting.recipes and TRAVEL_RECIPE.station == &"", "zaino da viaggio nel Crafting, a mano")
	_inv.clear()
	for item in TRAVEL_RECIPE.ingredients:
		_inv.add_item(item, TRAVEL_RECIPE.ingredients[item])
	_check(Crafting.craft_for(TRAVEL_RECIPE, _player) and _inv.has_item(TRAVEL) and _bag() == BAG, "zaino da viaggio creato: va fra le cose, addosso resta quello che c'è")
	_check(ItemTooltip.is_better(TRAVEL) and not ItemTooltip.is_better(BAG), "la freccia «meglio» sullo zaino più grande")
	progress.level = level


# --- doppio clic ---------------------------------------------------------------------------------------------------------

func _double_clicks() -> void:
	var back: ItemSlot = _panel._wear[BACK]
	await _click(_panel._slots[_find(TRAVEL)], 2)
	_check(_bag() == TRAVEL and _inv.slots.size() == 25 and _panel._slots.size() == 25, "doppio clic sul da viaggio: addosso, %d caselle nel pannello" % _panel._slots.size())
	_check(_inv.has_item(BAG) and back.item == TRAVEL, "quello di prima è tornato fra le cose, sulla Schiena si vede il nuovo")
	await _click(_panel._slots[_find(BAG)], 2)
	_check(_bag() == BAG and _inv.slots.size() == 20 and _panel._slots.size() == 20 and _inv.has_item(TRAVEL), "e al contrario: 20 caselle")
	await _click(back, 2)
	_check(_bag() == null and _inv.slots.size() == 15 and _panel._slots.size() == 15 and _inv.has_item(BAG), "doppio clic sulla Schiena: tolto, 15 caselle")
	await _click(back, 2)
	_check(_bag() == null, "sulla Schiena vuota non succede niente")
	for i in 5:                                  # avanti e indietro in fretta: sempre uno su e uno giù
		await _click(_panel._slots[_find(BAG)], 2)
		var on := _bag() == BAG
		await _click(back, 2)
		_check(on and _bag() == null and _inv.get_item_count(BAG) == 1 and _inv.get_item_count(TRAVEL) == 1, "giro %d: su e giù, niente copie e niente perso" % (i + 1))
	await _click(_panel._slots[_find(TRAVEL)], 1)
	_check(_bag() == null and _panel._action.text == "Indossa" and not _panel._action.disabled, "un clic solo lo sceglie: pulsante «%s»" % _panel._action.text)
	await _click(_panel._action, 1)
	_check(_bag() == TRAVEL, "«Indossa» lo mette")
	await _click(back, 1)
	_check(_bag() == TRAVEL and _panel._action.text == "Togli", "un clic sulla Schiena: «%s»" % _panel._action.text)
	await _click(_panel._action, 1)
	_check(_bag() == null and _inv.has_item(TRAVEL), "«Togli» lo toglie")
	# Gli stessi due clic su ogni altro posto del corpo, e sull'arma
	for path: String in ["wear/wear_helmet_hunter", "wear/wear_coat_hunter", "wear/wear_bracers_hunter", "wear/wear_trousers_hunter", "wear/wear_boots_hunter"]:
		var item: ItemData = load("res://data/items/%s.tres" % path)
		_player.unwear(item.slot)
		_inv.remove_item(item, 9)
		_inv.add_item(item)
		await _click(_panel._slots[_find(item)], 2)
		var on: bool = _player.equipment.get_item(item.slot) == item and not _inv.has_item(item)
		await _click(_panel._wear[item.slot], 2)
		_check(on and _player.equipment.get_item(item.slot) == null and _inv.get_item_count(item) == 1, "%s: su e giù col doppio clic" % item.display_name)
		_inv.remove_item(item)
	_player.hold_item(null)
	_inv.remove_item(SWORD, 9)
	_inv.add_item(SWORD)
	await _click(_panel._slots[_find(SWORD)], 2)
	var held: bool = _player.held == SWORD
	await _click(_panel._hand, 2)
	_check(held and _player.held == null and _inv.get_item_count(SWORD) == 1, "arma: su e giù col doppio clic")
	_inv.remove_item(SWORD)


# --- trascinare ----------------------------------------------------------------------------------------------------------

func _dragging() -> void:
	var back: ItemSlot = _panel._wear[BACK]
	await _drag(_panel._slots[_find(TRAVEL)], back)
	_check(_bag() == TRAVEL and _inv.slots.size() == 25, "trascinato sulla Schiena: addosso")
	await _drag(back, _panel._slots[24])
	_check(_bag() == null and _inv.slots.size() == 15 and _inv.get_item_count(TRAVEL) == 1, "trascinato via sull'ultima casella, che sparisce con lui: tolto lo stesso")
	await _drag(_panel._slots[_find(BAG)], _panel._wear[ItemData.Slot.CHEST])
	_check(_bag() == null and _player.equipment.get_item(ItemData.Slot.CHEST) == null, "sul Torso non ci va")


# --- troppa roba ---------------------------------------------------------------------------------------------------------

func _too_much() -> void:
	var back: ItemSlot = _panel._wear[BACK]
	_inv.clear()
	_inv.add_item(BAG)
	_player.equipment.set_item(BACK, null)
	_player.restore({BACK: TRAVEL}, null)
	_inv.add_item(STONE, STONE.max_stack * 24)
	var stones := _inv.get_item_count(STONE)
	await _frames(2)
	_told = ""
	await _click(back, 2)
	_check(_bag() == TRAVEL and _inv.slots.size() == 25 and _inv.get_item_count(STONE) == stones and _told.contains("libera prima 11 caselle"), "pieno: non si toglie, «%s»" % _told)
	_told = ""
	await _click(_panel._slots[_find(BAG)], 2)
	_check(_bag() == TRAVEL and _inv.has_item(BAG) and _told.contains("libera prima 5 caselle"), "pieno: non si scambia con uno più piccolo, «%s»" % _told)
	_inv.remove_item(STONE, STONE.max_stack * 5)
	stones = _inv.get_item_count(STONE)
	await _frames(2)
	await _click(_panel._slots[_find(BAG)], 2)
	_check(_bag() == BAG and _inv.slots.size() == 20 and _inv.get_item_count(STONE) == stones and _inv.has_item(TRAVEL), "liberate 5 caselle: scambiato, pieno giusto e niente perso")
	await _click(_panel._slots[_find(TRAVEL)], 2)
	_check(_bag() == TRAVEL and _inv.get_item_count(STONE) == stones, "e di nuovo quello grande, da zaino pieno")
	var last := _inv.slots.size() - 1
	_inv.clear()
	_inv.add_item(BAG)
	_inv.move(0, last)
	await _frames(2)
	await _click(_panel._slots[last], 2)
	_check(_bag() == BAG and _inv.has_item(TRAVEL) and _panel._selected < 20, "doppio clic sull'ultima casella, che sparisce: scambiato")


# --- partite salvate e morte ---------------------------------------------------------------------------------------------

func _saving() -> void:
	_inv.clear()
	_player.restore({BACK: TRAVEL}, null)
	_inv.add_item(BAG)
	_inv.move(0, 24)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_save._data()))
	_check(data.player.worn.get("BACK") == TRAVEL.resource_path and data.player.inventory_size == 25, "salvato addosso, con 25 caselle")
	_empty()
	_save.apply(_player, data)
	_check(_bag() == TRAVEL and _inv.slots.size() == 25 and _inv.slots[24].item == BAG, "riletto: addosso, l'ultima casella è ancora piena")
	for old: Array in [[20, BAG], [25, TRAVEL], [15, null]]:       # quando lo zaino si usava, nel file c'erano solo le caselle
		_empty()
		data.player.worn.erase("BACK")
		data.player.inventory_size = old[0]
		data.player.inventory = range(old[0]).map(func(_i: int) -> Array: return [STONE.resource_path, 1])
		_save.apply(_player, data)
		_check(_bag() == old[1] and _inv.slots.size() == old[0] and _inv.used() == old[0], "partita vecchia da %d caselle: %s sulla schiena, niente perso" % [old[0], old[1].display_name if old[1] else "niente"])
	_empty()
	data.player.inventory_size = 35                                 # uno degli zaini tolti il 2026-12-28
	data.player.inventory = range(35).map(func(_i: int) -> Array: return [STONE.resource_path, 1])
	_save.apply(_player, data)
	_check(_bag() == TRAVEL and _inv.used() == 35, "partita con uno zaino che non c'è più: il da viaggio, e tutte le sue cose")


func _dying() -> void:
	_empty()
	_player.restore({BACK: BAG}, null)
	_inv.add_item(STONE, 3)
	_player.health.damage(99999.0)
	for i in 30:
		await physics_frame
	_check(_player.dead and _bag() == BAG and _inv.slots.size() == 20 and _inv.used() == 0, "morto: le cose restano a terra, lo zaino addosso")


func _empty() -> void:
	_player.equipment.set_item(BACK, null)
	_inv.clear()
	_inv.resize(15)


# --- addosso -------------------------------------------------------------------------------------------------------------

## Il modello da solo, coi capi che si vedono: distanze fra spallacci, sacco e stoffa, a riposo e nei gesti.
func _on_the_body() -> void:
	var model := CharacterModel.new()
	model.appearance = _player.model.appearance
	root.add_child(model)
	model.position.y = 500.0
	var coats: Array = [null]
	var heads := {}
	for file in ResourceLoader.list_directory(WEAR):
		var item: ItemData = load(WEAR + file)
		if item.slot == ItemData.Slot.CHEST:
			coats.append(item)
		elif item.slot == ItemData.Slot.HEAD:
			heads[item.id.get_slice("_", 2)] = item
	for coat: ItemData in coats:
		var outfit := coat.id.get_slice("_", 2) if coat else "nudo"
		model.set_wear(ItemData.Slot.CHEST, coat)
		model.set_wear(ItemData.Slot.HEAD, heads.get(outfit))
		for bag: ItemData in [BAG, TRAVEL]:
			model.set_wear(BACK, bag)
			await process_frame
			_measure(model, "%s, %s" % [outfit, bag.display_name])
	model.set_wear(BACK, null)
	_check(model._pack == null and not model._wear.has(BACK), "tolto: niente spallacci né sacco")
	for bow: String in ["base", "horn", "raven"]:
		model.equip(load("res://data/items/weapons/weapon_bow_%s.tres" % bow))
		var alone: Vector3 = model._quiver.position
		model.set_wear(BACK, TRAVEL)
		var beside: Vector3 = model._quiver.position
		model.set_wear(BACK, null)
		_check(beside.x < -0.2 and beside.z < alone.z and model._quiver.position.is_equal_approx(alone), "faretra %s: di fianco allo zaino, e di nuovo a tracolla senza" % bow)
	model.queue_free()


## Ogni punto degli spallacci contro la giacca, a riposo e in quattro pose dure per le spalle: quanto finisce sotto la stoffa.
func _measure(model: CharacterModel, what: String) -> void:
	var strap: MeshInstance3D = model._wear[BACK][0]
	var cloth: Array = model._wear.get(ItemData.Slot.CHEST, []).filter(func(m: MeshInstance3D) -> bool: return not m.has_meta(&"wear_zone"))
	if cloth.is_empty():
		cloth = [model.model.find_child("body_torso", true, false), model.model.find_child("body_upperarm", true, false)]
	var pack: float = model._pack.position.z
	var sunk := []
	var skeleton := model.skeleton
	skeleton.reset_bone_poses()
	for pose: Array in [[0.0, 0.0], [-75.0, 0.0], [-75.0, 45.0], [-75.0, -45.0], [20.0, 0.0]]:   # braccia: gradi in giù (−75 = lungo i fianchi), avanti
		for side in ["Left", "Right"]:
			var bone := skeleton.find_bone(side + "UpperArm")
			var way := 1.0 if side == "Left" else -1.0
			var turn := Basis(Vector3.RIGHT, deg_to_rad(pose[1])) * Basis(Vector3.BACK, deg_to_rad(pose[0]) * way)
			var rest := skeleton.get_bone_global_rest(bone)
			var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone))
			skeleton.set_bone_pose_rotation(bone, (parent.basis.inverse() * turn * rest.basis).get_rotation_quaternion())
		skeleton.force_update_all_bone_transforms()
		sunk.append(_sunk(_posed(strap, skeleton), cloth.map(func(m: MeshInstance3D) -> PackedVector3Array: return _posed(m, skeleton))))
	skeleton.reset_bone_poses()
	var worst: float = sunk.max()
	_check(worst <= DEEP and pack < -0.05 and pack > -0.2, "%s: schiena a %d cm, spallacci sotto la stoffa %s%% (al massimo %d)" % [what, roundi(-pack * 100.0),
			"/".join(sunk.map(func(x: float) -> String: return str(roundi(x * 100.0)))), roundi(DEEP * 100.0)])


## I triangoli della mesh nella posa di adesso.
func _posed(mesh: MeshInstance3D, skeleton: Skeleton3D) -> PackedVector3Array:
	var bones: Array[Transform3D] = []
	for i in mesh.skin.get_bind_count():
		bones.append(skeleton.get_bone_global_pose(skeleton.find_bone(mesh.skin.get_bind_name(i))) * mesh.skin.get_bind_pose(i))
	var out := PackedVector3Array()
	for surface in mesh.mesh.get_surface_count():
		var look := mesh.get_active_material(surface) as BaseMaterial3D
		if look and look.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var points := PackedVector3Array()
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			var at := Vector3.ZERO
			for k in 4:
				var weight: float = arrays[Mesh.ARRAY_WEIGHTS][i * 4 + k]
				if weight > 0.0:
					at += bones[arrays[Mesh.ARRAY_BONES][i * 4 + k]] * arrays[Mesh.ARRAY_VERTEX][i] * weight
			points.append(at)
		if arrays[Mesh.ARRAY_INDEX] == null:                        # gli spallacci: un vertice per angolo
			out.append_array(points)
		else:
			for corner: int in arrays[Mesh.ARRAY_INDEX]:
				out.append(points[corner])
	return out


## Quota dei triangoli in vista della striscia coperti dalla stoffa: dal loro centro, guardando in fuori, a meno di 4 cm ce n'è un'altra faccia.
func _sunk(strap: PackedVector3Array, cloth: Array) -> float:
	var all := PackedVector3Array()
	for part: PackedVector3Array in cloth:
		all.append_array(part)
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(all)
	var seen := 0
	var under := 0
	for i in range(0, strap.size(), 3):
		var out := (strap[i + 2] - strap[i]).cross(strap[i + 1] - strap[i]).normalized()
		var at := (strap[i] + strap[i + 1] + strap[i + 2]) / 3.0
		var from := Vector3(0.0, clampf(at.y, 1.0, 1.35), 0.02)
		if out.dot((at - from).normalized()) < 0.6:
			continue
		seen += 1
		var hit := mesh.intersect_ray(at, out)
		if hit and hit.position.distance_to(at) < 0.04:
			under += 1
	return float(under) / maxi(seen, 1)


# --- attrezzi ------------------------------------------------------------------------------------------------------------

func _bag() -> ItemData:
	return _player.equipment.get_item(BACK)


func _find(item: ItemData) -> int:
	return _inv.slots.find_custom(func(slot: Inventory.Slot) -> bool: return slot.item == item)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


## Clic veri, passando dal Viewport come quelli del mouse (e del dito, che il progetto traduce in mouse).
func _click(on: Control, times: int) -> void:
	var at := on.get_global_transform_with_canvas() * (on.size / 2.0)
	_point(at, 0)
	for i in times:
		_press(at, true, i % 2 == 1)
		await process_frame
		_press(at, false)
		await process_frame
	await create_timer(0.4, true, false, true).timeout            # il prossimo clic non è il secondo di questo


func _drag(from: Control, to: Control) -> void:
	var a := from.get_global_transform_with_canvas() * (from.size / 2.0)
	var b := to.get_global_transform_with_canvas() * (to.size / 2.0)
	_point(a, 0)
	_press(a, true)
	await process_frame
	for i in 8:
		_point(a.lerp(b, (i + 1) / 8.0), MOUSE_BUTTON_MASK_LEFT)
		await process_frame
	_press(b, false)
	await _frames(2)
	await create_timer(0.4, true, false, true).timeout


func _press(at: Vector2, down: bool, second := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	event.double_click = second and down
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _point(at: Vector2, mask: int) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = mask
	event.relative = at - _last
	_last = at
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
