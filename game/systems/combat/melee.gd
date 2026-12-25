class_name Melee
## Colpi in mischia: query fisiche all'istante dell'impatto (niente aree: con Jolt non vedono i corpi statici,
## e una hitbox sull'arma salterebbe i colpi a pochi fps). Funzioni statiche, nessuno stato.

const _HITSTOP_SCALE := 0.05
const STRONG := 1.4                    ## da questo moltiplicatore il numero del danno è quello dei colpi speciali
const PUSH_SPEED := 4.5                ## m/s a chi prende un colpo di peso 1 (si ferma in ~0,7 m)
const SLACK := 0.35                    ## metri in più, all'impatto, per il bersaglio agganciato: era a portata quando il colpo è partito
const STAGGER := 0.22                  ## secondi in cui un nemico comune resta fermo dopo un colpo pesante

static var _stop := 0                  ## numero dell'ultimo rallentamento: solo lui rimette il tempo normale
static var _running: SceneTreeTimer    ## quello in corso (null = tempo normale)


## Il punto del corpo di `target` più vicino a `from`, sul piano: il bordo della sua collisione, non il centro. Un orso o un lupo
## sono lunghi: dal muso alla coda il centro sbaglia di mezzo metro.
static func edge(target: Node3D, from: Vector3) -> Vector3:
	var at := target.global_position
	var radius := 0.0
	for child in target.get_children():
		var collision := child as CollisionShape3D
		if not collision or not collision.shape or collision.disabled:
			continue
		var shape := collision.shape
		at = collision.global_position
		if shape is CapsuleShape3D:
			radius = shape.radius
			var half := collision.global_basis.y.normalized() * maxf(shape.height * 0.5 - radius, 0.0)
			half.y = 0.0
			at = Geometry3D.get_closest_point_to_segment(Vector3(from.x, at.y, from.z), at - half, at + half)
		elif shape is CylinderShape3D or shape is SphereShape3D:
			radius = shape.radius
		elif shape is BoxShape3D:
			var half: Vector3 = shape.size * 0.5
			at = collision.global_transform * (collision.global_transform.affine_inverse() * from).clamp(-half, half)
		break
	at.y = from.y
	return at.move_toward(from, minf(radius, at.distance_to(from)))


## Metri sul piano da `from` al bordo di `target`.
static func gap(target: Node3D, from: Vector3) -> float:
	return edge(target, from).distance_to(from)


## Un muro (o una porta, un mobile alto) sta fra il corpo e il bersaglio. Alberi, massi, terreno e altri nemici non contano.
## Per ora ferma solo quello che va oltre la portata (passo, tolleranza): i nemici mordono attraverso i muri della base, e il PG
## deve poter rispondere. Se un giorno i muri fermano i loro colpi, fermino anche i suoi.
static func walled(body: CollisionObject3D, target: Node3D) -> bool:
	var up := Vector3.UP * 1.1
	var query := PhysicsRayQueryParameters3D.create(body.global_position + up, target.global_position + up, 1, [body.get_rid()])
	var space := body.get_world_3d().direct_space_state
	for i in 6:
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit.collider == target:
			return false
		if hit.collider is StaticBody3D and not hit.collider is ResourceNode and not Health.of(hit.collider):
			return true
		query.exclude = query.exclude + [hit.rid]
	return false


## C'è qualcosa di vivo da colpire entro `reach` (anche senza nome: vasi, ostacoli).
static func anything(body: CollisionObject3D, reach: float) -> bool:
	return _overlap(body, reach).any(func(result: Dictionary) -> bool:
		var health := Health.of(result.collider)
		return health != null and health.is_alive() and not Targeting.is_stranger(health))


## Colpisce tutti i bersagli vivi nel ventaglio davanti (`facing` sul piano): restituisce quanti.
## `only` = colpisce solo quel corpo (il morso dei mostri: solo il PG, non manichini né altri mostri).
## `scale` = moltiplicatore del danno (statistiche del PG, galdr); `each` = un altro per bersaglio, `each.call(health) -> float`
## (rune: chi non ti ha visto, chi cammina su due piedi…); da STRONG in su è un colpo speciale. `weight` = peso del colpo
## (ActionData.weight): chi lo prende viene spinto (`stagger`). `locked` = il bersaglio agganciato che era a portata quando il colpo
## è partito: lo prende anche SLACK metri più in là, ma non oltre un muro. Senza `only` conta il bordo dei corpi anche nel ventaglio.
## `golden` = il terzo colpo della catena: il suo numero è sempre quello dei colpi speciali.
static func hit(body: CollisionObject3D, facing: Vector3, attack: AttackData, only: Node = null, scale := 1.0, each := Callable(), weight := 0.0, locked: Health = null, golden := false) -> int:
	var count := 0
	facing.y = 0.0
	facing = facing.normalized()
	var half := deg_to_rad(attack.arc_deg) * 0.5
	for result in _overlap(body, attack.reach + (SLACK if locked else 0.0)):
		if only and result.collider != only:
			continue
		var health := Health.of(result.collider)
		if not health or not health.is_alive() or (Targeting.is_stranger(health) and health != locked):
			continue
		var to := (result.collider as Node3D).global_position - body.global_position
		to.y = 0.0
		var angle := facing.angle_to(to) if to.length_squared() > 0.0001 else 0.0
		if not only:
			var near := edge(result.collider, body.global_position) - body.global_position
			if near.length() > attack.reach and (health != locked or walled(body, result.collider)):
				continue
			if near.length_squared() > 0.0001:
				angle = minf(angle, facing.angle_to(near))
		if angle > half:
			continue
		var special: float = each.call(health) if each.is_valid() else 1.0
		DamageNumber.strong = golden or special >= STRONG
		health.damage(attack.damage * scale * special, body.global_position, body)
		DamageNumber.strong = false
		if weight > 0.0:
			stagger(result.collider, to, weight)
		count += 1
	return count


## Spinge un nemico lungo `direction`: un re non si muove, uno forte metà. I comuni, col colpo pesante, restano fermi un attimo
## (il loro colpo già partito va a vuoto).
static func stagger(body: Node3D, direction: Vector3, weight: float) -> void:
	var data := body.get(&"data") as EnemyData
	if not data or not Health.of(body).is_alive():
		return
	var firm: float = [1.0, 0.5, 0.25, 0.0][data.rank]
	body.push(direction, PUSH_SPEED * weight * firm)
	if firm == 1.0 and weight >= 0.8:
		body.hold(STAGGER)


## Fermo immagine: rallenta tutto il gioco per `seconds` reali. `speed` più alta = rallentatore (la caduta di un nemico forte).
## Uno più corto non tronca quello in corso: il colpo che abbatte un nemico forte ne chiede due, il secondo è quello dell'arma.
static func hitstop(tree: SceneTree, seconds: float, speed := _HITSTOP_SCALE) -> void:
	if seconds <= 0.0 or (_running and _running.time_left > seconds):
		return
	_stop += 1
	var mine := _stop
	Engine.time_scale = speed
	_running = tree.create_timer(seconds, true, false, true)
	await _running.timeout
	if mine == _stop:
		_running = null
		Engine.time_scale = 1.0


## Tutti i bersagli vivi entro `radius` dal corpo, in ogni direzione (galdr attorno al PG).
static func around(body: CollisionObject3D, radius: float) -> Array[Health]:
	var out: Array[Health] = []
	for result in _overlap(body, radius):
		var health := Health.of(result.collider)
		if health and health.is_alive() and not health in out and not Targeting.is_stranger(health):
			out.append(health)
	return out


static func _overlap(body: CollisionObject3D, radius: float) -> Array[Dictionary]:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	query.shape = sphere
	query.exclude = [body.get_rid()]
	query.transform = Transform3D(Basis(), body.global_position + Vector3(0.0, 0.9, 0.0))
	return body.get_world_3d().direct_space_state.intersect_shape(query, 32)   # nel bosco fitto 16 corpi non bastavano
