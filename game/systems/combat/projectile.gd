
extends Node3D
## Arrow / thrown weapon: one ray per physics tick from the last to the next position (no Area3D: with Jolt they do not
## see static bodies), so it never tunnels. Damage goes through Health.damage like Melee. Pickups are on layer 2: skipped.
var _velocity := Vector3.ZERO
var _damage := 0.0
var _shooter: CollisionObject3D
var _only: Node          ## only this body is hurt (enemy arrows: the player), the others just stop it
var _left := 2.0

static func shoot(scene: PackedScene, shooter: CollisionObject3D, at: Vector3, attack: AttackData, only: Node = null, scale := 1.0, speed := 16.0) -> Node3D:
	var p := new()
	if scene:
		p.add_child(scene.instantiate())
	p._shooter = shooter
	p._only = only
	p._damage = attack.damage * scale
	shooter.get_parent().add_child(p)
	var from := shooter.global_position + Vector3.UP * 1.3
	p._velocity = (at + Vector3.UP * 1.0 - from).normalized() * speed
	p.global_position = from + p._velocity.normalized() * 0.5
	p.look_at(p.global_position + p._velocity)      # the model's tip points to -Z
	return p

func _physics_process(delta: float) -> void:
	_left -= delta
	var to := global_position + _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, to, 1)
	if is_instance_valid(_shooter):
		query.exclude = [_shooter.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	global_position = to
	if hit:
		var health := Health.of(hit.collider)
		if health and (_only == null or hit.collider == _only):
			health.damage(_damage, global_position - _velocity, _shooter if is_instance_valid(_shooter) else null)
		queue_free()
	elif _left <= 0.0:
		queue_free()
