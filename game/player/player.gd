extends CharacterBody3D
## Personaggio giocante: si muove sul piano rispetto alla camera e si gira verso la direzione di marcia.
## Input: azioni move_left/right/up/down (WASD/frecce su PC, VirtualJoystick su touch).

@export var speed := 3.2               ## metri al secondo: sotto la corsa (3,9), la locomozione fonde camminata e corsa
@export var acceleration := 30.0
@export var turn_speed := 12.0         ## quanto in fretta si gira verso la direzione di marcia
@export var reach := 1.2               ## raggio in cui un nodo risorsa è a portata del pulsante contestuale

## Raccolta a mano da terra (rami, sassi): con la destra a mani vuote, con la sinistra se la destra porta qualcosa.
const PICKUP_RIGHT := preload("res://assets/third_party/human_pack/pickup_loot_right.tres")
const PICKUP_LEFT := preload("res://assets/third_party/human_pack/pickup_loot_left.tres")
const PICKUP_TOUCH := 0.42             ## secondi dall'inizio del gesto in cui la mano tocca terra
const PICKUP_OFFSET := Vector2(0.12, -0.93)  ## dove tocca la mano destra rispetto al personaggio (x specchiata per la sinistra)

signal held_changed(item: ItemData)
signal target_changed(node: ResourceNode)  ## nodo risorsa più vicino a portata (null = nessuno)

@onready var visual: Node3D = $Visual  ## tutto ciò che si vede (ruota da solo, la collisione resta ferma)
@onready var model: CharacterModel = $Visual/CharacterModel
@onready var inventory: Inventory = $Inventory

var held: ItemData                     ## oggetto in mano (null = mani vuote)
var target: ResourceNode               ## nodo risorsa più vicino a portata
var gathering := false                 ## pulsante contestuale tenuto premuto: colpi di fila
var attacking := false                 ## pulsante Attacco tenuto premuto: colpi di fila
var _glide_speed := 0.0                ## m/s mentre si avvicina al bersaglio: le gambe camminano invece di scivolare
var _busy := false                     ## a metà raccolta: niente movimento né cambio di bersaglio
var _reach_query := PhysicsShapeQueryParameters3D.new()
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


## Mette in mano un oggetto dello zaino (null = mani vuote). Non a metà colpo.
## L'oggetto esce dallo zaino; quello che era in mano ci torna. Zaino pieno = resta tutto com'era.
func hold_item(item: ItemData) -> void:
	if model.is_striking() or (item and not item.can_hold()) or item == held:
		return
	if item:
		inventory.remove_item(item)
	if held and inventory.add_item(held) > 0:
		if item:
			inventory.add_item(item)
		return
	held = item
	if item and item.strike:
		model.set_strike_animation(item.strike)
	_show_held()
	held_changed.emit(held)


## Rimette in mano i modelli dell'arma: destra e, se l'arma ce l'ha, sinistra (scudo).
func _show_held() -> void:
	model.hold(held.held_scene.instantiate() if held else null)
	model.hold_off_hand(held.off_hand_scene.instantiate() if held and held.off_hand_scene else null)


## Pulsante Attacco: colpisce solo con un'arma in mano. Gli attrezzi colpiscono dal pulsante contestuale.
func can_attack() -> bool:
	return held != null and held.kind == ItemData.Kind.WEAPON and held.strike != null


## Un colpo d'arma; finché `attacking` resta vero (pulsante tenuto premuto) i colpi continuano senza pause.
func attack() -> void:
	if not can_attack() or _busy or model.is_striking():
		return
	_busy = true
	await _strike_loop(held, func() -> void: pass, func() -> bool: return attacking and can_attack())
	_busy = false


## Attrezzo dello zaino (o in mano) che serve per il nodo (null = non c'è o manca l'attrezzo).
func tool_for(node: ResourceNode) -> ItemData:
	return node.tool if node and _owns(node.tool) else null


## Il nodo si può raccogliere adesso: a mano (nessun attrezzo richiesto) o con l'attrezzo nello zaino o in mano.
func can_gather(node: ResourceNode) -> bool:
	return node != null and (node.tool == null or _owns(node.tool))


## In mano non è più nello zaino: va contato a parte.
func _owns(item: ItemData) -> bool:
	return held == item or inventory.has_item(item)


## Pulsante contestuale: prende l'attrezzo dallo zaino solo per il gesto, senza toccare `held`
## (l'arma resta quella sul pulsante Attacco), si mette alla distanza su cui il colpo è cotto e colpisce.
## Il materiale entra nello zaino all'impatto; finito il colpo torna in mano l'arma.
func gather() -> void:
	var node := target
	var tool := tool_for(node)
	if _busy or model.is_striking():
		return
	if node and not node.tool:
		await _pick_up(node)
		return
	if not tool:
		return
	_busy = true
	_stand_at(node, tool.target_offset)       # senza attendere: il gesto parte mentre si gira, senza fermarsi prima

	model.set_strike_animation(tool.strike)
	model.hold(tool.held_scene.instantiate())
	model.hold_off_hand(null)                     # lo scudo si toglie il tempo del gesto: l'attrezzo è a due mani
	var alive: WeakRef = weakref(node)            # la lambda non deve tenere il nodo: sparisce all'ultimo colpo
	await _strike_loop(tool, _harvest.bind(node),
			func() -> bool: return gathering and alive.get_ref() != null and not alive.get_ref().is_queued_for_deletion())
	_show_held()
	if held and held.strike:
		model.set_strike_animation(held.strike)
	_busy = false


## Raccolta a mano: si gira, si china e l'oggetto entra nello zaino quando la mano tocca terra.
func _pick_up(node: ResourceNode) -> void:
	_busy = true
	var left := held != null
	var shield := held != null and held.off_hand_scene != null   # la sinistra raccoglie: lo scudo sparisce il tempo del gesto
	await _stand_at(node, PICKUP_OFFSET * Vector2(-1.0 if left else 1.0, 1.0))
	if shield:
		model.hold_off_hand(null)
	model.set_strike_animation(PICKUP_LEFT if left else PICKUP_RIGHT)
	model.strike()
	await get_tree().create_timer(PICKUP_TOUCH).timeout
	_harvest(node)
	while model.is_striking():
		await get_tree().process_frame
	if shield and held:
		model.hold_off_hand(held.off_hand_scene.instantiate())
	if held and held.strike:
		model.set_strike_animation(held.strike)
	_busy = false


## Si mette in 0,2–0,45 s (in proporzione alla distanza, con uscita dolce) dove il gesto è cotto: il nodo finisce in `offset` (x, z) rispetto al personaggio.
func _stand_at(node: ResourceNode, target_offset: Vector2) -> void:
	velocity = Vector3.ZERO
	var to := node.global_position - global_position
	var offset := Vector3(target_offset.x, 0.0, target_offset.y)
	# Distanza tollerante: se è già quasi alla distanza giusta non si sposta (5 cm più vicino, 12 più lontano),
	# altrimenti va solo fino al bordo della fascia
	var reach := offset.length()
	var current := Vector2(to.x, to.z).length()
	offset *= clampf(current, reach - 0.05, reach + 0.12) / reach
	var yaw := atan2(-to.x, -to.z) - atan2(-offset.x, -offset.z)
	var stand := node.global_position - offset.rotated(Vector3.UP, yaw)
	stand.y = global_position.y
	var turn := visual.rotation.y + wrapf(yaw - visual.rotation.y, -PI, PI)
	var distance := global_position.distance_to(stand)
	var duration := clampf(distance / 2.5, 0.2, 0.45)
	_glide_speed = distance / duration * 0.5
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position", stand, duration)
	tween.tween_property(visual, "rotation:y", turn, duration)
	await tween.finished
	_glide_speed = 0.0


## Colpi di fila: a ogni colpo chiama on_impact all'impatto; se again() è ancora vero, a `chain_at`
## il colpo riparte da `chain_from` sfumando (ItemData), così il gesto è continuo e non torna in posa.
func _strike_loop(item: ItemData, on_impact: Callable, again: Callable) -> void:
	var restart_at := item.chain_at if item.chain_at > 0.0 else item.strike.length - model.strike_fadeout()
	restart_at = maxf(restart_at, item.impact_time)
	var time := 0.0
	model.strike()
	while true:
		await get_tree().create_timer(maxf(item.impact_time - time, 0.0)).timeout
		on_impact.call()
		await get_tree().create_timer(restart_at - maxf(item.impact_time, time)).timeout
		if not again.call():
			break
		time = item.chain_from
		model.chain_strike(time)
	while model.is_striking():
		if Input.get_vector("move_left", "move_right", "move_up", "move_down").length_squared() > 0.01:
			model.stop_strike()      # si muove mentre ripone l'attrezzo: la posa sfuma e riparte subito
			break
		await get_tree().process_frame


## Impatto dell'attrezzo: il materiale entra nello zaino; all'ultimo colpo il nodo non è più il bersaglio.
func _harvest(node: ResourceNode) -> void:
	if not is_instance_valid(node):
		return
	var drop := node.drop
	var extra := node.extra_drop
	var extra_count := node.extra_per_hit
	var leftover := inventory.add_item(drop, node.hit(global_position))
	if leftover > 0:
		print("Zaino pieno: persi %d %s" % [leftover, drop.display_name])  # a terra quando ci saranno gli oggetti a terra
	if extra and extra_count > 0:
		leftover = inventory.add_item(extra, extra_count)
		if leftover > 0:
			print("Zaino pieno: persi %d %s" % [leftover, extra.display_name])
	if node.is_queued_for_deletion():
		if node.tool:
			target = null
			target_changed.emit(null)
		else:
			_update_target()  # a mano: passa subito al prossimo a portata, così il pulsante resta premuto e si continua


func _physics_process(delta: float) -> void:
	if not _busy:
		_update_target()
		if gathering:
			gather()
		elif attacking:
			attack()
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0.0, input.y)
	if model.is_striking() or _busy:
		dir = Vector3.ZERO
		velocity.x = 0
		velocity.z = 0
	var cam := get_viewport().get_camera_3d()
	if cam:
		dir = dir.rotated(Vector3.UP, cam.global_rotation.y)

	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()
	model.set_move_speed(maxf(Vector2(velocity.x, velocity.z).length(), _glide_speed))

	if dir.length_squared() > 0.01:
		var yaw := atan2(-dir.x, -dir.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-turn_speed * delta))


## Interroga la fisica invece di usare un Area3D: con Jolt le aree non vedono i corpi statici (alberi, rocce).
func _update_target() -> void:
	if not _reach_query.shape:
		var sphere := SphereShape3D.new()
		sphere.radius = reach
		_reach_query.shape = sphere
		_reach_query.exclude = [get_rid()]
	_reach_query.transform = Transform3D(Basis(), global_position + Vector3(0.0, 0.9, 0.0))
	var best: ResourceNode
	var best_distance := INF
	for hit in get_world_3d().direct_space_state.intersect_shape(_reach_query, 16):
		var node := hit.collider as ResourceNode
		if node and not node.is_queued_for_deletion() and can_gather(node):
			var distance := global_position.distance_squared_to(node.global_position)
			if distance < best_distance:
				best = node
				best_distance = distance
	if best != target:
		target = best
		target_changed.emit(target)
