class_name DeathSack
extends Node3D
## Sacco a terra (DeathSacks): contenitore che si apre come un cadavere, con un filo di luce per ritrovarlo da lontano. Non ha
## collisione: non chiude mai il passo. Vuoto, si affloscia e sparisce.

signal content_changed(items: Array)     ## contenuto rimasto, come nel salvataggio; vuoto = sparisce

const SHOWN := 42                        ## caselle che stanno nel pannello Bottino (6 righe da 7)

var title := ""                          ## nome in testa al pannello Bottino
var _loot := LootContainer.new()
var _below: Array = []                   ## quello che nel pannello non ci sta: sale quando le caselle sono vuote


func _init() -> void:
	add_child(_loot)


## Da chiamare dopo l'ingresso nell'albero. Le caselle sono quante servono: più morti sommate non perdono niente.
func fill(items: Array) -> void:
	_loot.own = true
	_below = items
	_lift()
	_loot.changed.connect(_on_changed)
	_loot.emptied.connect(_vanish)
	add_to_group(LootContainer.GROUP)


## Mette nelle caselle quello che sta sotto, finché ce ne sono.
func _lift() -> void:
	_loot.inventory.grow_to(mini(_below.size(), SHOWN))
	var left := []
	for entry: Variant in _below:
		var slot := LootContainer.read_slot(entry)
		if not slot:
			continue
		slot.quantity -= _loot.inventory.add_from(slot)   # pile a metà di morti diverse: si uniscono
		if slot.quantity > 0:
			left.append(slot.to_save())
	_below = left


## Si posa sul terreno in `at` (al chiuso: all'altezza data). `falling` = cade adesso, accanto al corpo.
func stand(map: Node3D, at: Vector3, falling := false) -> void:
	if map.terrain:
		var data: Terrain3DData = map.terrain.data
		var height := Ground.height(data, at)
		if is_finite(height):
			at.y = height
			global_basis = Ground.lie(data, at, rotation.y)
	global_position = at
	if falling:
		$Model.position.y = 0.9
		var tween := create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_property($Model, ^"position:y", 0.0, 0.55).set_delay(0.25)


func _on_changed() -> void:
	if _loot.is_empty() and not _below.is_empty():
		_lift()
	content_changed.emit(_loot.to_save().filter(func(entry: Variant) -> bool: return entry != null) + _below)


func _vanish() -> void:
	remove_from_group(LootContainer.GROUP)
	$MapMarker.queue_free()
	$Glow.hide()
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property($Model, ^"scale", Vector3(1.15, 0.05, 1.15) * $Model.scale, 0.35)
	tween.tween_callback(queue_free)
