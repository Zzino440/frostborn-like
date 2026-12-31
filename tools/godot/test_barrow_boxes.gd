extends "res://tools/godot/test_barrow_rooms.gd"
## Quello che si apre nei tumuli e nelle cripte (docs/dungeon.md → «I contenitori»): ogni forma ha i suoi pezzi, si apre e resta aperta, e il
## mucchio se ne va quando è vuota; il bottino è quello di prima, spostato; il forziere non si apre finché chi ha la chiave sta in piedi; una
## giara si rompe anche con un colpo, e chi dorme lì attorno la sente; le candele delle offerte si spengono.
## Uso: timeout 90 godot --headless --path . --script tools/godot/test_barrow_boxes.gd

const SILVER := preload("res://data/items/resources/res_silver_barrow.tres")
const BANDAGE := preload("res://data/items/consumables/con_bandage_base.tres")

var _notices := []


func _checks(world: Node3D) -> void:
	load("res://game/systems/events/game_events.gd").notice.connect(func(_icon: Texture2D, title: String, _text: String) -> void: _notices.append(title))
	load("res://game/systems/crafting/recipe_book.gd").all()      # in gioco le ha già lette la HUD: qui le leggerebbe il livello che sale al settimo baule, mentre se ne misura il tempo
	Engine.time_scale = 4.0
	await _shapes(world)
	await _moved(world)
	await _key(world)
	await _noise(world)
	await _candles(world)


func _shapes(world: Node3D) -> void:
	var Box = load("res://game/world/barrow/containers/barrow_container.gd")
	var Kit = load("res://game/world/barrow/barrow_kit.gd")
	for shape: StringName in Box.SHAPES:
		var how: Dictionary = Box.SHAPES[shape]
		var missing: Array = (how.get("parts", []) + how.get("shut", []) + how.get("inside", []) + [how.hoard[0]] + ([how.lid] if how.has("lid") else [])) \
				.filter(func(piece: StringName) -> bool: return not Kit.has_piece(piece))
		var box = Box.new(shape)
		world.add_child(box)
		box.fill({SILVER: 3, BANDAGE: 1})
		var loot = box.get_node(^"Loot")
		var solid: bool = box.get_children().any(func(n: Node) -> bool: return n is CollisionShape3D and n.shape is BoxShape3D)
		loot.open()
		box.open_lid(true)
		var shown: float = box.show_time()
		await _seconds(1.6)
		var open := _is_open(box)
		box.open_lid(false)                    # il pannello si chiude
		await _seconds(0.6)
		_check(missing.is_empty() and solid and open and _is_open(box) and shown > 0.0 and shown <= 1.0 and box.rarity() == 0,
				"%s: i suoi pezzi ci sono, si vede aprirsi (%.2f s) e resta aperto %s" % [how.title, shown, missing])
		var full: bool = box._hoard.visible
		loot.take_all(_player)
		_check(full and not box._hoard.visible and not box.is_in_group(&"containers"), "  preso tutto, il mucchio non c'è più")
		box.queue_free()
	await process_frame


func _is_open(box) -> bool:
	return (box.lid == null or box.lid.transform.origin.distance_to(box.how.hinge) > 0.5 or absf(box.lid.rotation.x) > 1.5) \
			and box._shut.all(func(piece) -> bool: return not piece.visible or piece.scale.y < 0.2) and box._inside.all(func(piece) -> bool: return piece.visible)


## Dove stanno, e che la roba in più viene tutta dal corredo del re: a lui restano i pezzi e almeno metà dell'argento.
func _moved(world: Node3D) -> void:
	for place: String in PLACES:
		var shapes := {}
		var wrong := []
		var most := 0.0
		for n in 14:
			load("res://game/world/barrow/barrow.gd").next_seed = 60 + n
			var map = load("res://game/world/barrow/barrow_%s.tscn" % place).instantiate()
			map.sure_side = n % 2 == 0
			world.add_child(map)
			var apart := {}
			for box in map.find_children("*", "BarrowContainer", true, false):
				shapes[box.shape] = shapes.get(box.shape, 0) + 1
				var room = box._room
				if box.get_parent() == room and not box.shape in [&"tomb", &"coffer"]:
					continue                      # il contenitore di sempre della stanza
				for slot in box.get_node(^"Loot").inventory.slots:
					if slot.item:
						apart[slot.item] = apart.get(slot.item, 0) + slot.quantity
			var king: Dictionary = map.data.king_loot.duplicate()
			king[SILVER] = map.data.silver.x
			var left: Dictionary = map._without_aside(king.duplicate())
			for item in king:
				if left.get(item, 0) + apart.get(item, 0) != king[item]:
					wrong.append("%d: %s %d + %d invece di %d" % [60 + n, item.id, left.get(item, 0), apart.get(item, 0), king[item]])
			most = maxf(most, float(apart.get(SILVER, 0)) / map.data.silver.x)
			map.free()
		_check(wrong.is_empty() and most <= 0.5, "%s: %s, e il bottino è quello di prima, spostato (argento tolto al re: al più %d%%) %s" % [place, shapes, roundi(most * 100.0), wrong])
	await process_frame


func _key(world: Node3D) -> void:
	var map
	var box
	for n in 20:                               # il primo numero in cui la cameretta ha qualcosa dentro
		load("res://game/world/barrow/barrow.gd").next_seed = 5 + n
		map = _with(world, "frost", ["pillar_hall", "offering", "urns"], 5 + n)
		var coffers: Array = _room(map, "pillar_hall").find_children("*", "BarrowContainer", true, false).filter(func(one) -> bool: return one.shape == &"coffer")
		if not coffers.is_empty():
			box = coffers[0]
			break
		map.queue_free()
		await process_frame
	var room = _room(map, "pillar_hall")
	_wake_room(map, room)
	room.side.door.open(true)
	var loot = box.get_node(^"Loot")
	var chief = room.enemies.filter(func(enemy) -> bool: return enemy.scene_file_path == map.data.champion.resource_path)[0]
	for enemy in room.enemies:
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	await _go(box.global_position + Vector3(0.0, 0.0, 1.2))
	_notices.clear()
	_player.choose_container(loot)
	await _player._open_container(loot)
	_check(loot.locked != "" and not loot.opened and "Chiuso a chiave" in _notices, "finché il capo sta in piedi il forziere non si apre, e il gioco dice perché %s" % [_notices])
	var bone: StringName = chief.get_meta(&"key", [&"Hips"])[0]       # chi la porta dove si vede meglio lo dice lui
	_check(chief.find_children("*", "BoneAttachment3D", true, false).any(func(hook) -> bool: return hook.bone_name == bone and hook.get_child_count() > 0),
			"  la chiave si vede addosso a lui (%s, %s)" % [chief.data.display_name, bone])
	chief.process_mode = Node.PROCESS_MODE_INHERIT
	chief.health.damage(99999.0)
	await _seconds(0.5)
	_check(loot.locked == "" and "La chiave del forziere" in _notices, "  caduto lui si può aprire")
	_player.choose_container(loot)
	await _player._open_container(loot)
	_check(loot.opened, "  e si apre")
	map.queue_free()
	await process_frame


func _noise(world: Node3D) -> void:
	var map = _with(world, "frost", ["urns", "catacomb", "guard_fire"], 5)
	var room = _room(map, "urns")
	_wake_room(map, room)
	var jar = _box_in(room, &"jar")
	await _go(room.to_global(Vector3(0.0, 0.0, -1.0)))
	jar.get_node(^"Health").damage(8.0)
	await _seconds(0.5)
	var loot = jar.get_node(^"Loot")
	_check(loot.opened and not loot.is_empty() and jar.is_in_group(&"containers") and jar.collision_layer == 0, "una giara colpita si rompe, e quello che c'era resta da raccogliere")
	room = _room(map, "catacomb")
	_wake_room(map, room)
	var tomb = _box_in(room, &"tomb")
	await _go(tomb.global_position + Vector3(0.0, 0.0, 1.6))
	await _seconds(0.5)
	var asleep: Array = room.enemies.filter(func(enemy) -> bool: return is_instance_valid(enemy) and enemy.has_node(^"Sleeper"))
	loot = tomb.get_node(^"Loot")
	loot.open()
	tomb.open_lid(true)
	await _seconds(4.0)
	var up := asleep.filter(func(enemy) -> bool: return not enemy.has_node(^"Sleeper")).size()
	_check(asleep.size() > 2 and up == 2, "la lastra del sarcofago che cade sveglia i due più vicini (%d di %d)" % [up, asleep.size()])
	map.queue_free()
	await process_frame


func _box_in(room, shape: StringName):
	return room.get_children().filter(func(one) -> bool: return one.has_method(&"open_lid") and one.shape == shape)[0]


func _candles(world: Node3D) -> void:
	var map = _with(world, "frost", ["offering", "urns", "guard_fire"], 5)
	var room = _room(map, "offering")
	_wake_room(map, room)
	var altar = _box_in(room, &"altar")
	var before: float = room.powers[altar._glow]
	altar.get_node(^"Loot").open()
	altar.open_lid(true)
	await _seconds(1.5)
	room.gasp()
	await _seconds(2.0)
	_check(before > 0.5 and room.powers[altar._glow] == 0.0, "le candele delle offerte si spengono, e non si riaccendono da sole")
	map.queue_free()
	await process_frame
