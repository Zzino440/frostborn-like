class_name Targeting
## Scelta del bersaglio col tocco o col clic: il nemico la cui figura sullo schermo (dalla base alla barra)
## passa più vicina al punto toccato, entro una tolleranza da dito. In 3D il corpo è piccolo (camera a ~14 m):
## un raggio sulla collisione mancherebbe spesso.

const GROUP := &"targets"              ## i corpi con un `Health` che ha un nome (Health._ready)
const STRANGERS := &"strangers"        ## chi non ce l'ha col PG (Wanderer): si aggancia solo toccandolo, e i colpi che non sono per lui lo saltano
const TOLERANCE_PX := 56.0             ## px a 720p: un polpastrello


## Il bersaglio sotto `screen_pos` (null = nessuno vicino al tocco).
static func at_screen(viewport: Viewport, screen_pos: Vector2) -> Health:
	var camera := viewport.get_camera_3d()
	if not camera:
		return null
	var best: Health
	var best_distance := TOLERANCE_PX
	for body: Node3D in viewport.get_tree().get_nodes_in_group(GROUP) + viewport.get_tree().get_nodes_in_group(STRANGERS):
		var health := Health.of(body)
		if not health or camera.is_position_behind(body.global_position):
			continue
		var base := camera.unproject_position(body.global_position)
		var top := camera.unproject_position(body.global_position + Vector3.UP * health.bar_height)
		var distance := screen_pos.distance_to(Geometry2D.get_closest_point_to_segment(screen_pos, base, top))
		if distance < best_distance:
			best = health
			best_distance = distance
	return best


static func is_stranger(health: Health) -> bool:
	return health.get_parent().is_in_group(STRANGERS)


## Il contenitore (cadavere) sotto `screen_pos`: la sua figura a terra, dalla base a mezzo metro d'altezza.
static func container_at_screen(viewport: Viewport, screen_pos: Vector2) -> LootContainer:
	var camera := viewport.get_camera_3d()
	if not camera:
		return null
	var best: LootContainer
	var best_distance := TOLERANCE_PX
	for body: Node3D in viewport.get_tree().get_nodes_in_group(LootContainer.GROUP):
		if camera.is_position_behind(body.global_position):
			continue
		var base := camera.unproject_position(body.global_position)
		var top := camera.unproject_position(body.global_position + Vector3.UP * 0.5)
		var distance := screen_pos.distance_to(Geometry2D.get_closest_point_to_segment(screen_pos, base, top))
		if distance < best_distance:
			best = LootContainer.of(body)
			best_distance = distance
	return best
