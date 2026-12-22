class_name Melee
## Colpi in mischia: query fisiche all'istante dell'impatto (niente aree: con Jolt non vedono i corpi statici,
## e una hitbox sull'arma salterebbe i colpi a pochi fps). Funzioni statiche, nessuno stato.

const _HITSTOP_SCALE := 0.05


## Il bersaglio vivo più vicino entro `reach` dal corpo (null = nessuno): serve all'auto-mira.
static func find_target(body: CollisionObject3D, reach: float) -> Health:
	var best: Health
	var best_distance := INF
	for result in _overlap(body, reach):
		var health := Health.of(result.collider)
		if health and health.is_alive():
			var distance := body.global_position.distance_squared_to((result.collider as Node3D).global_position)
			if distance < best_distance:
				best = health
				best_distance = distance
	return best


## Colpisce tutti i bersagli vivi nel ventaglio davanti (`facing` sul piano): restituisce quanti.
## `only` = colpisce solo quel corpo (il morso dei mostri: solo il PG, non manichini né altri mostri).
## `scale` = moltiplicatore del danno (statistiche del PG, galdr); `each` = un altro per bersaglio, `each.call(health) -> float`
## (rune: chi non ti ha visto, chi cammina su due piedi…).
static func hit(body: CollisionObject3D, facing: Vector3, attack: AttackData, only: Node = null, scale := 1.0, each := Callable()) -> int:
	var count := 0
	facing.y = 0.0
	facing = facing.normalized()
	var half := deg_to_rad(attack.arc_deg) * 0.5
	for result in _overlap(body, attack.reach):
		if only and result.collider != only:
			continue
		var health := Health.of(result.collider)
		if not health or not health.is_alive():
			continue
		var to := (result.collider as Node3D).global_position - body.global_position
		to.y = 0.0
		if to.length_squared() > 0.0001 and facing.angle_to(to) > half:
			continue
		health.damage(attack.damage * scale * (each.call(health) if each.is_valid() else 1.0), body.global_position)
		count += 1
	return count


## Fermo immagine: rallenta tutto il gioco per `seconds` reali.
static func hitstop(tree: SceneTree, seconds: float) -> void:
	if seconds <= 0.0:
		return
	Engine.time_scale = _HITSTOP_SCALE
	await tree.create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0


## Tutti i bersagli vivi entro `radius` dal corpo, in ogni direzione (galdr attorno al PG).
static func around(body: CollisionObject3D, radius: float) -> Array[Health]:
	var out: Array[Health] = []
	for result in _overlap(body, radius):
		var health := Health.of(result.collider)
		if health and health.is_alive() and not health in out:
			out.append(health)
	return out


static func _overlap(body: CollisionObject3D, radius: float) -> Array[Dictionary]:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	query.shape = sphere
	query.exclude = [body.get_rid()]
	query.transform = Transform3D(Basis(), body.global_position + Vector3(0.0, 0.9, 0.0))
	return body.get_world_3d().direct_space_state.intersect_shape(query, 16)
