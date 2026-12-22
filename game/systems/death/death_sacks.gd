extends Node
## Il sacco di chi muore (autoload DeathSacks, docs/balance.md → «Morte»): lo zaino non si perde, resta dove si è caduti e si va a
## riprenderlo; vestiti e arma restano addosso. Uno per luogo: morendo di nuovo la roba si somma. Sta nel salvataggio
## (`parts.sacks`), quindi aspetta anche a gioco chiuso.
## Nella base resta dov'è successo. Le zone si rifanno a ogni visita: lo si ritrova su un posto libero a metà della traversata
## (WAY), segnato sulla minimappa e sulla mappa del mondo. Nei tumuli il punto lo dà la mappa (`place(map, luogo, punto)`).
## Lo stesso sistema tiene a terra quello che non entra nello zaino (`spill`): un sacchetto ai piedi, che nella base resta e
## nelle zone sparisce uscendo.

signal changed                          ## un sacco in più o in meno, o svuotato in parte

const SACK := preload("res://game/systems/death/death_sack.tscn")
const WAY := Vector2(0.4, 0.6)          ## a che punto della traversata della zona, dall'arrivo al bordo opposto
const SIDE := 9.0                       ## e di quanti metri di lato, al massimo
const ROOM := 0.8                       ## raggio libero attorno
const GROUND := ":terra"                ## chiave del sacchetto di quello che non entra: luogo + questa

var _sacks := {}                        ## id del luogo (+ GROUND) → {items: [[path, quantità, usura]…], at: [x, z] | null}
var _nodes := {}                        ## stessa chiave → DeathSack nella mappa caricata
var _map: Node3D
var _place: PlaceData
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	SaveGame.register_part(&"sacks", func() -> Dictionary: return _sacks.duplicate(true), _load)


func _load(saved: Dictionary) -> void:
	_sacks.clear()
	for key: String in saved:
		if saved[key] is Dictionary and saved[key].get("items") is Array and not saved[key].items.is_empty():
			_sacks[key] = {"items": saved[key].items, "at": saved[key].get("at")}
	changed.emit()


## C'è un sacco di una morte ad aspettare in quel luogo (segno sulla mappa del mondo).
func has(where: PlaceData) -> bool:
	return where != null and _sacks.has(String(where.id))


## Quante caselle ci sono dentro, 0 = nessun sacco.
func count(where: PlaceData) -> int:
	return _sacks[String(where.id)].items.size() if has(where) else 0


## Morte del PG: tutto lo zaino passa nel sacco di quel luogo, che cade accanto al corpo. Restituisce quello che si è perso
## adesso, come nel salvataggio ([path, quantità, usura]): vuoto = niente sacco.
func drop(player: Node3D, where: PlaceData) -> Array:
	var lost := []
	for slot: Inventory.Slot in player.inventory.slots:
		if not slot.is_empty():
			lost.append(slot.to_save())
	player.inventory.clear()
	if not lost.is_empty():
		_put(String(where.id), lost, player.global_position)
	return lost


## Quello che non entra nello zaino non si perde: va nel sacchetto ai piedi del PG. Il motivo lo scrive chi chiama.
func spill(player: Node3D, item: ItemData, quantity: int) -> void:
	if quantity <= 0 or not _place:
		return
	var entries := []
	while quantity > 0:
		entries.append([item.resource_path, mini(quantity, item.max_stack)])
		quantity -= item.max_stack
	_put(String(_place.id) + GROUND, entries, player.global_position)


## Mappa pronta (main, o la mappa stessa di un tumulo, che sa dov'è la sala): rimette i sacchi di quel luogo. `at` = il punto;
## senza, lo si cerca. Chiamarla due volte sposta il sacco, non lo raddoppia.
func place(map: Node3D, where: PlaceData, at := Vector3.INF) -> void:
	if map != _map:
		_nodes.clear()
		_map = map
		_place = where
		if not map.persistent:
			_sacks.erase(String(where.id) + GROUND)   # quello lasciato a terra resta solo finché si è nella zona
	for key: String in [String(where.id), String(where.id) + GROUND]:
		if not _sacks.has(key):
			continue
		var fresh: bool = not is_instance_valid(_nodes.get(key))
		if fresh:
			_add_node(key)
		var saved: Variant = _sacks[key].at
		if at.is_finite():
			_nodes[key].stand(map, at)
		elif map.persistent and saved is Array and saved.size() == 2:
			_nodes[key].stand(map, Vector3(saved[0], 0.0, saved[1]))
		elif fresh:
			_find_spot(_nodes[key], map)


## Aggiunge `entries` al sacco `key`, che si sposta in `at` (dove si è morti l'ultima volta).
func _put(key: String, entries: Array, at: Vector3) -> void:
	var before: Array = _sacks[key].items if _sacks.has(key) else []
	_sacks[key] = {"items": before + entries, "at": [snappedf(at.x, 0.01), snappedf(at.z, 0.01)]}
	if is_instance_valid(_map) and _map.is_inside_tree():
		if is_instance_valid(_nodes.get(key)):
			_nodes[key].queue_free()
		_add_node(key)
		_nodes[key].stand(_map, at + Vector3(0.55, 0.0, 0.25), true)
	changed.emit()
	SaveGame.save_soon()


func _add_node(key: String) -> void:
	var sack: DeathSack = SACK.instantiate()
	sack.title = "Il tuo sacco" if not key.ends_with(GROUND) else "A terra"
	_nodes[key] = sack
	_map.add_child(sack)
	sack.fill(_sacks[key].items)
	sack.content_changed.connect(_on_content_changed.bind(key, sack))


func _on_content_changed(items: Array, key: String, sack: DeathSack) -> void:
	if _nodes.get(key) != sack:
		return
	if items.is_empty():
		_sacks.erase(key)
		_nodes.erase(key)
	elif _sacks.has(key):
		_sacks[key].items = items
	changed.emit()
	SaveGame.save_soon()


## Zona rifatta: un posto libero lungo la traversata, dall'arrivo al bordo opposto passando per il centro. Si aspettano due
## passi di fisica: solo allora alberi, massi e rovine appena messi si sentono. Mappa al chiuso senza punto: davanti all'arrivo.
func _find_spot(sack: DeathSack, map: Node3D) -> void:
	var from: Vector3 = map.spawn_point.global_position
	if not map.terrain:
		sack.stand(map, from - map.spawn_point.global_basis.z * 2.5)
		return
	sack.hide()
	for i in 2:
		await get_tree().physics_frame
	if not is_instance_valid(sack) or not sack.is_inside_tree():
		return
	var query := PhysicsShapeQueryParameters3D.new()
	var room := CylinderShape3D.new()
	room.radius = ROOM
	room.height = 1.2
	query.shape = room
	_rng.randomize()
	var limit: float = map.get_node(^"MapEdge").fog_start - 2.0
	var spot := from * 0.4
	for k in 300:
		var p := from.lerp(-from, _rng.randf_range(WAY.x, WAY.y)) + Vector3(_rng.randf_range(-SIDE, SIDE), 0.0, _rng.randf_range(-SIDE, SIDE))
		var height := Ground.height(map.terrain.data, p)
		if not is_finite(height) or absf(p.x) > limit or absf(p.z) > limit:
			continue
		query.transform = Transform3D(Basis(), Vector3(p.x, height + 1.0, p.z))
		if map.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			spot = p
			break
	sack.stand(map, spot)
	sack.show()
