extends Node3D
## Freccia o arma lanciata: un raggio per passo di fisica dalla posizione di prima a quella dopo (niente Area3D: con Jolt
## non vede i corpi statici), così non attraversa niente. Il danno passa da Health.damage come i colpi in mischia. Alberi e
## massi la fermano (strato 1); i raccoglibili no. Ferma nel legno o nel sasso resta piantata un attimo, poi sparisce.

signal landed(on_prey: bool)           ## arrivata: vero = ha preso chi doveva prendere

const HEIGHT := 1.3                    ## metri da terra a cui parte
const LIFE := 2.0                      ## secondi di volo al massimo
const STUCK := 1.2                     ## secondi in cui resta piantata
const TAIL := 2.4                      ## metri di coda in volo

var _velocity := Vector3.ZERO
var _damage := 0.0
var _shooter: CollisionObject3D
var _only: Node                        ## solo lui si fa male (frecce dei nemici: il PG), gli altri la fermano e basta
var _dodged := false                   ## schivata: passa oltre, anche se chi è rotolato via è ancora sulla sua strada
var _left := LIFE
var _tail: MeshInstance3D              ## la striscia che si lascia dietro in volo


## Parte da chi tira verso `at` (un punto a terra). `scene` = modello con la punta verso −Z.
static func shoot(scene: PackedScene, shooter: CollisionObject3D, at: Vector3, attack: AttackData, only: Node = null, scale := 1.0, speed := 16.0) -> Node3D:
	var p := new()
	if scene:
		p.add_child(scene.instantiate())
	p._tail = WeaponTrail.tail(TAIL, 0.2, BlowTrail.WARM if shooter is Enemy else WeaponTrail.STEEL)
	p._tail.scale.z = 0.01
	p.add_child(p._tail)
	p._shooter = shooter
	p._only = only
	p._damage = attack.damage * scale
	shooter.get_parent().add_child(p)
	var from := shooter.global_position + Vector3.UP * HEIGHT
	p._velocity = (at + Vector3.UP - from).normalized() * speed
	p.global_position = from + p._velocity.normalized() * 0.5
	p.look_at(p.global_position + p._velocity)
	return p


func _physics_process(delta: float) -> void:
	_left -= delta
	var to := global_position + _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, to, 1)
	var past: Array[RID] = []
	if is_instance_valid(_shooter):
		past.append(_shooter.get_rid())
	if _dodged and is_instance_valid(_only):
		past.append((_only as CollisionObject3D).get_rid())
	query.exclude = past
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		var health := Health.of(hit.collider)
		var on_prey: bool = health != null and (_only == null or hit.collider == _only)
		if on_prey:
			var before := health.health
			health.damage(_damage, global_position - _velocity, _shooter if is_instance_valid(_shooter) else null)
			on_prey = health.health < before
		landed.emit(on_prey)
		if health:
			queue_free()
			return
		global_position = hit.position
		_tail.queue_free()
		set_physics_process(false)
		get_tree().create_timer(STUCK, false).timeout.connect(queue_free)
		return
	if is_instance_valid(_shooter) and _shooter is Enemy and _passes(_shooter.prey_was(), to):
		_dodged = true
		_shooter.slipped()
	global_position = to
	_tail.scale.z = minf(_velocity.length() * (LIFE - _left) / TAIL, 1.0)
	if _left <= 0.0:
		landed.emit(false)
		queue_free()


## In questo passo attraversa il punto da cui il PG è appena rotolato via.
func _passes(spot: Vector3, to: Vector3) -> bool:
	var at := Vector2(spot.x, spot.z)
	return spot.is_finite() and Geometry2D.get_closest_point_to_segment(at, Vector2(global_position.x, global_position.z), Vector2(to.x, to.z)).distance_to(at) < Enemy.PREY_BODY
