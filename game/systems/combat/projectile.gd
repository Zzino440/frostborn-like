extends Node3D
## Una freccia: un raggio per passo di fisica dalla posizione di prima a quella dopo (niente Area3D: con Jolt non vede i corpi
## statici), così non attraversa niente. Il danno passa da Health.damage come i colpi in mischia. Alberi e massi la fermano
## (strato 1); i raccoglibili no.
## Come si vede (docs/combat.md → «La freccia»): vola ad arco girando su sé stessa, con una scia sottile dietro le penne. Nei corpi,
## nel legno e a terra resta piantata e vibra; sulla pietra rimbalza e cade.

signal landed(on_prey: bool)           ## arrivata: vero = ha preso chi doveva prendere

const HEIGHT := 1.3                    ## metri da terra a cui parte
const LIFE := 2.0                      ## secondi di volo al massimo
const ARC := 6.0                       ## m/s² che la piegano: passa dal punto mirato quando ci passerebbe dritta, poi scende a terra
const SPIN := 4.0                      ## giri al secondo
const THICK := 1.5                     ## più grossa del modello: dalla camera di gioco l'asta vera (1,5 cm) è un pixel
const PIERCE := 0.14                   ## metri di punta dentro quello che prende
const TAIL := 1.5                      ## metri di scia
const TAIL_WIDTH := 0.07
const STAYS := 8.0                     ## secondi in cui resta piantata; in un nemico, finché c'è lui
const STAYS_IN_PLAYER := 3.0           ## …nel PG, che se rotola se la toglie prima
const MOST := 12                       ## ferme tutte insieme: oltre, se ne va la più vecchia
const MEN: Array[StringName] = [&"Hips", &"Spine", &"Chest", &"UpperChest"]   ## ossa del tronco, uomini e non morti
const BEASTS: Array[StringName] = [&"root", &"spine2", &"spine_03"]    ## …lupi e orsi: la schiena, lontano dalla testa
const BODY := 0.12                     ## metri dall'osso alla pelle
const CHIPS := preload("res://game/systems/harvest/hit_fx_wood.tscn")
const FLY := preload("res://game/systems/combat/sounds/arrow_fly.tres")
const IN_BODY := preload("res://game/systems/combat/sounds/arrow_body.tres")
const IN_WOOD := preload("res://game/systems/combat/sounds/arrow_wood.tres")
const IN_GROUND := preload("res://game/systems/combat/sounds/arrow_ground.tres")
const ON_STONE := preload("res://game/systems/combat/sounds/arrow_stone.tres")

static var _stuck := []                ## quelle ferme, dalla più vecchia

## Freccia del PG (Bow.loose): chi segue un poco in volo, quanto (radianti al secondo), e chi dà il colpo al posto suo.
var prey: Node3D
var steer := 0.0
var strike := Callable()

var _velocity := Vector3.ZERO
var _damage := 0.0
var _shooter: CollisionObject3D
var _only: Node                        ## solo lui si fa male (frecce dei nemici: il PG), gli altri la fermano e basta
var _past: Array[RID] = []             ## chi non la ferma: chi l'ha tirata, e chi l'ha schivata anche se è ancora sulla sua strada
var _left := LIFE
var _shaft := Node3D.new()             ## il modello, con l'origine dove entra: lì fa perno quando vibra
var _tail: MeshInstance3D              ## la striscia che si lascia dietro in volo
var _nock := Vector3.ZERO              ## la cocca, da dove comincia
var _air: AudioStreamPlayer3D          ## il suo soffio in volo
var _twirl := 0.0                      ## rimbalzata: radianti al secondo a cui gira cadendo


## Parte da chi tira verso `at` (un punto a terra). `scene` = modello con la punta verso −Z.
static func shoot(scene: PackedScene, shooter: CollisionObject3D, at: Vector3, attack: AttackData, only: Node = null, scale := 1.0, speed := 16.0) -> Node3D:
	var p := new()
	p._tail = WeaponTrail.tail(TAIL, TAIL_WIDTH, BlowTrail.WARM if shooter is Enemy else WeaponTrail.STEEL)
	p._tail.scale.z = 0.01
	p.add_child(p._tail)
	if scene:
		var model := scene.instantiate() as Node3D
		var box := Ground.model_box(model, model.transform)
		model.position.z -= box.position.z + PIERCE
		p._shaft.add_child(model)
		p._nock.z = box.size.z - PIERCE
		p._tail.position = p._nock
	p._shaft.scale = Vector3(THICK, THICK, 1.0)
	p.add_child(p._shaft)
	p._shooter = shooter
	p._past.append(shooter.get_rid())
	p._only = only
	p._damage = attack.damage * scale if attack else 0.0
	shooter.get_parent().add_child(p)
	var from := shooter.global_position + Vector3.UP * HEIGHT
	var way := at + Vector3.UP - from
	p._velocity = way.normalized() * speed
	p.global_position = from + way.normalized() * 0.5
	p._velocity.y += ARC * (way.length() - 0.5) / speed * 0.5
	p.look_at(p.global_position + p._velocity)
	p._air = p._sound(FLY)
	return p


## La freccia di una mossa: scia d'oro.
func gild() -> void:
	var gold := WeaponTrail.tail(TAIL, TAIL_WIDTH * 1.8, WeaponTrail.GOLD)
	_tail.mesh = gold.mesh
	gold.free()


## Questi corpi li passa senza toccarli.
func spare(bodies: Array) -> void:
	for body: CollisionObject3D in bodies:
		_past.append(body.get_rid())


func _physics_process(delta: float) -> void:
	_left -= delta
	if _twirl != 0.0:
		_drop(delta)
		return
	if steer > 0.0 and is_instance_valid(prey):
		var to_prey := prey.global_position - global_position
		var turn := Vector2(_velocity.x, _velocity.z).angle_to(Vector2(to_prey.x, to_prey.z))
		if absf(turn) < PI * 0.5:          # già passata: non torna indietro
			_velocity = _velocity.rotated(Vector3.DOWN, clampf(turn, -steer * delta, steer * delta))
	var to := global_position + (_velocity + Vector3.DOWN * ARC * delta * 0.5) * delta
	var hit := _ahead(to)
	if hit and _meets(hit):
		return
	if is_instance_valid(_shooter) and _shooter is Enemy and _passes(_shooter.prey_was(), to):
		if is_instance_valid(_only):
			_past.append((_only as CollisionObject3D).get_rid())
		_shooter.slipped()
	_velocity.y -= ARC * delta
	global_position = to
	if is_instance_valid(_air):
		_air.global_position = to
	look_at(to + _velocity)
	_shaft.rotate_z(TAU * SPIN * delta)
	_tail.scale.z = minf(_velocity.length() * (LIFE - _left) / TAIL, 1.0)
	if _left <= 0.0:
		landed.emit(false)
		queue_free()


func _ahead(to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to, 1, _past))


## In questo passo attraversa il punto da cui il PG è appena rotolato via.
func _passes(spot: Vector3, to: Vector3) -> bool:
	var at := Vector2(spot.x, spot.z)
	return spot.is_finite() and Geometry2D.get_closest_point_to_segment(at, Vector2(global_position.x, global_position.z), Vector2(to.x, to.z)).distance_to(at) < Enemy.PREY_BODY


## Ha incontrato qualcosa. Vero = si ferma lì; chi sta rotolando la vede passare oltre.
func _meets(hit: Dictionary) -> bool:
	var health := Health.of(hit.collider)
	var on_prey: bool = health != null and (_only == null or hit.collider == _only)
	if on_prey:
		var before := health.health
		var dodged := health.invulnerable
		if strike.is_valid():
			strike.call(health)
		else:
			health.damage(_damage, global_position - _velocity, _shooter if is_instance_valid(_shooter) else null)
		on_prey = health.health < before
		if dodged:
			_past.append(hit.rid)
			return false
	landed.emit(on_prey)               # prima di spostarla: chi ascolta guarda dov'è
	_tail.top_level = true             # la freccia entrando si gira, la scia no
	var close := _tail.create_tween()
	close.tween_property(_tail, ^"scale:z", 0.01, TAIL / _velocity.length())
	close.tween_callback(_tail.queue_free)
	if is_instance_valid(_air):        # la sua coda si scioglie sotto l'impatto
		_air.create_tween().tween_property(_air, ^"volume_db", -40.0, 0.09)
	var bones: Array = (hit.collider as Node).find_children("*", "Skeleton3D", true, false) if hit.collider is PhysicsBody3D else []
	if bones.is_empty() and _is_stone(hit.collider):
		_glance(hit)
		return true
	set_physics_process(false)
	if bones.is_empty():
		_stick(hit)
	else:
		_stick_in(hit.collider, bones[0], hit.position)
	return true


## Addosso a qualcuno: entra nel tronco e da lì si muove con lui. Se il corpo si sgretola, si sgretola anche lei (Passing).
func _stick_in(body: Node3D, skeleton: Skeleton3D, at: Vector3) -> void:
	var bone := BoneAttachment3D.new()
	var pose := skeleton.global_transform
	var near := INF
	var beast := skeleton.find_bone(MEN[0]) < 0
	if beast:                          # nella schiena, dall'alto: a chi corre incontro passerebbe dentro la testa
		_dive(60.0)
	for part in BEASTS if beast else MEN:
		var i := skeleton.find_bone(part)
		var its := skeleton.global_transform * skeleton.get_bone_global_pose(i) if i >= 0 else Transform3D()
		if i >= 0 and its.origin.distance_to(at) < near:
			near = its.origin.distance_to(at)
			bone.bone_name = part
			pose = its
	skeleton.add_child(bone)
	_enter(_into(pose.origin, BODY, at))
	var here := global_transform
	reparent(bone, false)
	transform = pose.affine_inverse() * here
	_sound(IN_BODY)
	_shake()
	if body.is_in_group(&"player"):
		body.model._add_xray(_shaft)   # se no la sagoma di chi è coperto le si disegna sopra
		body.dodged.connect(bone.queue_free.unbind(1))
		_stay(bone, STAYS_IN_PLAYER)
	else:
		_stay(bone)


## Nel legno o a terra.
func _stick(hit: Dictionary) -> void:
	var at: Vector3 = hit.position
	var earth: bool = hit.collider is Terrain3D
	if hit.collider is ResourceNode:   # un tronco
		var trunk := hit.collider as ResourceNode
		at = _into(Vector3(trunk.global_position.x, at.y, trunk.global_position.z), trunk.hit_radius * trunk.global_basis.get_scale().x, at)
	elif hit.normal.y > 0.6:           # di striscio sembrerebbe sdraiata
		_dive(40.0)
	_enter(at)
	hit.collider.tree_exiting.connect(queue_free)
	var part: Node = null              # quello che si muove se la porta dietro: il manichino si piega, un muro dell'assalto cade
	if Health.of(hit.collider):
		part = hit.collider.get_node(^"Model/Body")
	elif hit.collider.has_meta(&"piece"):
		part = hit.collider.get_node_or_null(^"Model")
	if part:
		reparent(part)
	if earth:
		Flurry.puff(at, 8, {color = Flurry.SNOW if Passing.on_snow(self) else Color(Passing.EARTH * 2.0, 0.5),
				ahead = hit.normal * 0.8, speed = 0.8, lift = 0.8, size = 0.12, life = 0.5})
		_sound(IN_GROUND)
	elif Health.of(hit.collider) == null:   # il manichino ha effetti suoi
		var chips := CHIPS.instantiate() as Node3D
		(chips.get_node(^"Chips") as CPUParticles3D).amount = 6
		var map := get_parent() as Node3D
		chips.transform = map.global_transform.affine_inverse() * Transform3D(Basis.looking_at(global_basis.z), hit.position)   # prima di entrare: partono subito
		map.add_child(chips)
		_sound(IN_WOOD)
	_shake()
	_stay(self, STAYS)


## Sulla pietra non entra: una scintilla e rimbalza.
func _glance(hit: Dictionary) -> void:
	HitSpark.spawn(get_parent(), hit.position, global_position, HitSpark.STEEL, 0.6)
	_sound(ON_STONE)
	_enter(hit.position + global_basis.z * PIERCE)
	var middle := (_nock.z - PIERCE) * 0.5   # da qui gira attorno al suo centro
	_shaft.position.z = -middle
	translate_object_local(Vector3.BACK * middle)
	_velocity = _velocity.slide(hit.normal) * 0.3 - _velocity.project(hit.normal) * 0.12 + Vector3.UP * 1.5   # di striscio scivola oltre
	_twirl = 13.0 * (1.0 if randf() < 0.5 else -1.0)
	_left = LIFE


## Ricade girando e resta stesa dove tocca terra.
func _drop(delta: float) -> void:
	_velocity.y -= 9.8 * delta
	var to := global_position + _velocity * delta
	var hit := _ahead(to)
	if hit and hit.normal.y > 0.6:
		set_physics_process(false)
		global_transform = Transform3D(Basis.looking_at((-global_basis.z).slide(hit.normal), hit.normal), hit.position + hit.normal * 0.02)
		_stay(self, STAYS)
	elif hit:
		_velocity = _velocity.bounce(hit.normal) * 0.5
	else:
		global_position = to
		rotate_y(_twirl * delta)
	if _left <= 0.0:
		queue_free()


static func _is_stone(what: Object) -> bool:
	if what is ResourceNode:
		return what.tool.tool_family == ItemData.ToolFamily.PICKAXE
	return what.get_meta(&"surface", &"") in [&"stone", &"rock"]


## Si gira con la punta in giù di `degrees`.
func _dive(degrees: float) -> void:
	look_at(global_position + (_velocity * Vector3(1, 0, 1)).normalized() + Vector3.DOWN * tan(deg_to_rad(degrees)))


## Dove entra in una cosa tonda: a fermarla è la collisione, più larga di quello che si vede, e lì la punta resterebbe in aria.
func _into(middle: Vector3, radius: float, at: Vector3) -> Vector3:
	var way := -global_basis.z
	return middle + (at - middle).slide(way).limit_length(radius * 0.5) - way * radius


## Va dove entra, e la scia le si chiude sulla cocca.
func _enter(at: Vector3) -> void:
	global_position = at
	_tail.global_position = to_global(_nock)


## Vibra attorno a dove è entrata.
func _shake() -> void:
	create_tween().tween_method(func(t: float) -> void:
		_shaft.rotation.y = deg_to_rad(8.0) * pow(1.0 - t, 2.0) * sin(t * TAU * 5.0), 0.0, 1.0, 0.45)


## Resta per `seconds` (0 = finché c'è quello in cui è entrata), poi si assottiglia e sparisce. `what` = il nodo da togliere.
func _stay(what: Node, seconds := 0.0) -> void:
	_stuck = _stuck.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	_stuck.append(what)
	if _stuck.size() > MOST:
		_stuck.pop_front().queue_free()
	if seconds > 0.0:
		var tween := create_tween()
		tween.tween_interval(seconds)
		tween.tween_property(_shaft, ^"scale", Vector3(0.01, 0.01, 1.0), 0.3)
		tween.tween_callback(what.queue_free)


## Fuori dalla freccia: finisce anche se lei cambia posto o sparisce subito.
func _sound(stream: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.unit_size = 6.0                  # la camera di gioco sta a ~14 m
	p.finished.connect(p.queue_free)
	get_viewport().add_child(p)
	p.global_position = global_position
	p.play()
	p.notification(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)   # subito, insieme al colpo (Player._play_at)
	return p
