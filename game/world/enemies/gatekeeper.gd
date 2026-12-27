class_name Gatekeeper
extends Enemy
## Il Portachiusa (docs/dungeon.md → «Le tre figure delle cripte»): un guerriero grosso che combatte con la porta della sua tomba al
## braccio e la sbarra che la chiudeva in mano. Finché la porta regge, di fronte passa poco: spinge, gira la sbarra da fuori, la
## pianta e la terra si apre, carica rannicchiato là dietro (contro un muro ci resta stordito). Ogni colpo che la porta non ferma (di
## fianco, o quando è scoperto dopo una mossa) ne porta via un pezzo; finiti quelli, o sotto metà vita, la porta scoppia e lui impugna la sbarra a due mani: più svelto, scoperto, colpi larghi.
## Modello e clip da script (tools/sculpt). Le mosse stanno in data/enemies/enemy_gatekeeper.tres: fase 1 la porta, fase 2 la furia.

enum Look { MOSS, ASH, FROST }         ## la terra in cui è sepolto: radici e muschio, cenere e braci, ghiaccio

const UPPER := [3, 4, 5]               ## i pezzi alti della porta, i primi ad andarsene (0–2 sono quelli bassi)
const GUARD := 0.5                     ## quanto ferma la porta con un pezzo solo di quelli alti: intera ferma `EnemyData.guard`
const PIECE_EVERY := 0.8               ## secondi fra un pezzo e il successivo: una raffica di colpi non la smonta da sola
const RUSH := 6.9                      ## m/s a cui i piedi di `charge_run` non scivolano
const PUSHES := 3.2                    ## m/s con cui scivola ancora quando frena
const GRABS := 0.56                    ## secondi di `draw` in cui afferra porta e sbarra…
const SLAMS := 1.2                     ## …e in cui la pianta davanti a sé
const FURY_SPEED := 1.3
const TURNS := 2.1                     ## rad/s: con la porta al braccio si volta piano, chi gli corre attorno gli arriva di lato
const TURNS_FURY := 4.5
const GLOW := {Look.MOSS: Color(0.42, 1.0, 0.38), Look.ASH: Color(1.0, 0.42, 0.1), Look.FROST: Color(0.3, 0.68, 1.0)}
const TINT := {Look.MOSS: Color(1.42, 1.55, 1.28), Look.ASH: Color(1.95, 1.66, 1.5), Look.FROST: Color(1.35, 1.52, 1.75)}     ## sopra 1: laggiù c'è poca luce, come per i guardiani
const EYES := 2.6                      ## quanto sono accesi gli occhi…
const EYES_FURY := 5.0
const SEAL := 1.1                      ## …e il sigillo sulla porta
const SEAL_FLASH := 4.0
const WOOD := preload("res://game/world/enemies/sounds/door_crack.tres")
const BURSTS := preload("res://assets/third_party/freesound/tree_fall_timber.ogg")

@export var look := Look.MOSS
@export var half := false              ## la porta è già rotta a metà (Bersi Mezzo-scudo)

var broken := false                    ## la porta non c'è più

var _pieces: Dictionary[int, MeshInstance3D] = {}
var _growth: MeshInstance3D            ## quello che è cresciuto sulla porta
var _bar: MeshInstance3D
var _body_look: StandardMaterial3D
var _seal: StandardMaterial3D
var _laid: Array[MeshInstance3D] = []  ## porta e sbarra appoggiate alla bara, finché non le prende
var _hits_left := 3                    ## colpi passati oltre la porta che le restano
var _piece_in := 0.0
var _trail_in := 0.0


func _ready() -> void:
	data = data.duplicate()                # la porta che perde pezzi cambia `guard`: la risorsa è di tutti
	super()
	var parts: Dictionary[String, MeshInstance3D] = {}
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		parts[String(mesh.name)] = mesh
	for i in 6:
		_pieces[i] = parts["Door%d" % i]
	_bar = parts.Beam
	for kind: String in ["Roots", "Ice"]:
		var mine := kind == ("Roots" if look == Look.MOSS else "Ice" if look == Look.FROST else "")
		parts[kind + "Body"].visible = mine
		parts[kind + "Door"].visible = mine
		if mine:
			_growth = parts[kind + "Door"]
	_wear_land(parts.values())
	if half:
		_hits_left = 2
		for i in [3, 5]:
			_pieces[i].hide()
			_pieces.erase(i)
		if _growth:
			_growth.hide()
			_growth = null
		data.guard = _guard()
	var hand := BoneAttachment3D.new()     # la scia segue la sbarra: due punti, il modello è già quello
	hand.name = "HandR"
	_bones().add_child(hand)
	hand.bone_name = &"Bar"                # sotto lo scheletro, dopo: prima non si aggancia a niente
	var ends := Node3D.new()
	hand.add_child(ends)
	for point: Array in [["Grip", 0.1], ["Tip", 1.02]]:
		var spot := Node3D.new()
		spot.name = point[0]
		spot.position.y = point[1]
		ends.add_child(spot)
	health.damaged.connect(_on_struck)
	health.died.connect(_drop_door)


## I colori della terra in cui è sepolto, su copie dei materiali del modello.
func _wear_land(meshes: Array) -> void:
	var made := {}
	for mesh: MeshInstance3D in meshes:
		for i in mesh.mesh.get_surface_count():
			var was := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if not made.has(was):
				var now := was.duplicate() as StandardMaterial3D
				if not was.resource_name.ends_with("growth"):
					now.albedo_color = TINT[look]
				if now.emission_enabled:
					now.emission = GLOW[look]
					if was.resource_name.ends_with("door"):
						_seal = now
					else:
						_body_look = now
				made[was] = now
			mesh.set_surface_override_material(i, made[was])
	_body_look.emission_energy_multiplier = EYES
	_seal.emission_energy_multiplier = SEAL
	spark = Color(GLOW[look], 0.5)


func _bones() -> Skeleton3D:
	return _model.find_child("GeneralSkeleton", true, false)


# --- la porta -----------------------------------------------------------------------------------------------------------------------------

func _guard() -> float:
	return lerpf(GUARD, 0.7, (_hits_left - 1) / 2.0)


## Finché regge lo copre anche mentre prepara un colpo da là dietro: di fronte non passa niente. Quando gira la sbarra la scosta, e
## dopo ogni colpo resta scoperto.
func _guards_from(from: Vector3) -> bool:
	if broken:
		return false
	if _moves.current and not _moves.has_hit() and _moves.current.id != &"swing" and maxf(_held, _open_left) <= 0.0:
		var to := _flat(from - global_position)
		return to.length_squared() < 0.01 or global_basis.z.angle_to(to) <= deg_to_rad(data.guard_arc * 0.5)
	return super(from)


## Un colpo che la porta non ha fermato la prende dal lato o mentre è di traverso: ne salta un pezzo.
func _on_struck(_amount: float, from: Vector3) -> void:
	if broken or not health.is_alive() or _piece_in > 0.0 or _guards_from(from):
		return
	_lose_piece(_flat(global_position - from).normalized())


func _face(dir: Vector3, delta: float) -> void:
	var was := rotation.y
	super(dir, delta)
	var most := (TURNS_FURY if broken else TURNS) * delta
	rotation.y = was + clampf(angle_difference(was, rotation.y), -most, most)


func _lose_piece(way: Vector3) -> void:
	_piece_in = PIECE_EVERY
	_hits_left -= 1
	if _hits_left <= 0:
		_shatter(way)
		return
	var high := UPPER.filter(func(i: int) -> bool: return _pieces.has(i))
	_fling(high.pick_random() if high else _pieces.keys().pick_random(), way * 2.4, 2.6)
	data.guard = _guard()
	voice(WOOD)
	_flash_seal(0.35)
	BarrowKit.shake(self, 0.15)


## Il pezzo `i` si stacca da dove sta adesso e vola via.
func _fling(i: int, push: Vector3, lift: float) -> void:
	var mesh := _pieces[i]
	_pieces.erase(i)
	var at := _where(mesh)
	mesh.hide()
	Shard.fling(get_parent(), mesh, at, push, lift, global_position.y)
	var middle := at * mesh.get_aabb().get_center()
	_splinters(middle, 9, push * 0.5)


## Dove sta davvero una mesh che segue un osso solo: la porta il suo, la sbarra il suo.
func _where(mesh: MeshInstance3D) -> Transform3D:
	var skeleton := _bones()
	var bone := &"Bar" if mesh == _bar else &"Door"
	var skin := mesh.skin
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == bone:
			return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)) * skin.get_bind_pose(i)
	push_error("%s non segue l'osso %s" % [mesh.name, bone])
	return mesh.global_transform


func _splinters(at: Vector3, many: int, push := Vector3.ZERO) -> void:
	Flurry.puff(at, many, {color = Color(0.16, 0.095, 0.05, 0.95), ahead = push, speed = 1.8, lift = 1.5, size = 0.17, life = 0.9, fall = 8.0, spread = 0.2, bits = 0.85})
	Flurry.puff(at, many / 2, {color = BarrowKit.DUST, speed = 0.7, lift = 0.4, size = 0.4, life = 1.1, fall = 0.8, spread = 0.25, bits = 0.0})


## La porta scoppia. Un attimo a guardarsi la mano vuota, poi la sbarra a due mani e l'urlo: da qui è un altro scontro.
func _shatter(way: Vector3) -> void:
	_drop_door(way)
	if not health.is_alive():
		return
	data.guard = 0.0
	health.damage_reduction = 0.0
	data.speed *= FURY_SPEED
	clip_idle = &"fury_idle"
	clip_walk = &"fury_walk"
	clip_run = &"fury_run"
	clip_dash = &""
	run_clip_speed *= 1.5
	walk_clip_speed *= 1.19
	run_step_times = [0.02, 0.38]
	walk_step_times = [0.02, 0.56]
	for clip in [clip_idle, clip_run, clip_walk]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_moves.phase = 2
	_play_through(&"break")
	var eyes := create_tween()
	eyes.tween_property(_body_look, ^"emission_energy_multiplier", 0.4, 0.1)
	eyes.tween_interval(0.9)
	eyes.tween_property(_body_look, ^"emission_energy_multiplier", EYES_FURY, 0.35)
	eyes.parallel().tween_callback(func() -> void:
		if health.is_alive():
			_voice.cry(EnemyVoice.ROAR, data.phase_sound)
			BarrowKit.shake(self, 0.35)
			Flurry.puff(global_position + Vector3.UP * 0.1, 22, {color = BarrowKit.DUST, speed = 1.7, lift = 0.2, size = 0.45, life = 1.0, fall = 0.8, spread = Vector3(0.6, 0.05, 0.6), bits = 0.2})
			_motes(16, 2.4)).set_delay(0.15)


## Tutto quello che resta della porta vola via, e il sigillo si spegne con un ultimo lampo.
func _drop_door(way := Vector3.ZERO) -> void:
	if broken:
		return
	broken = true
	if way == Vector3.ZERO:
		way = _flat(global_basis.z)
	voice(BURSTS)
	voice(WOOD)
	BarrowKit.shake(self, 0.5)
	var door := _pieces.keys()
	if door:
		Burst.spawn(get_parent(), _where(_pieces[door[0]]).origin, {count = 26, color = Color(GLOW[look], 0.95), size = 0.09, speed = 3.4, seconds = 0.7, fall = -3.0, radius = 0.35, lift = 0.6, glow = true})
	for i: int in door:
		_fling(i, way.rotated(Vector3.UP, randf_range(-1.1, 1.1)) * randf_range(1.6, 3.6), 3.0)
	if _growth:
		_growth.hide()
	for thing in _laid:
		thing.queue_free()
	_laid.clear()
	_seal.emission_energy_multiplier = SEAL_FLASH      # lo stesso materiale dei pezzi che volano: si spengono in aria
	create_tween().tween_property(_seal, ^"emission_energy_multiplier", 0.0, 0.8)


func _on_phase(_phase: int) -> void:
	if not broken:
		_shatter(_flat(global_basis.z))


## Tornato al suo posto e di nuovo a vita piena la porta non ricresce: resta nella furia.
func _set_state(value: State) -> void:
	super(value)
	if broken and value == State.IDLE:
		_moves.phase = 2


## Una clip per intero, fermo e scoperto finché dura.
func _play_through(clip: StringName) -> void:
	hold(_anim.get_animation(clip).length - 0.05)
	_anim.speed_scale = 1.0
	_anim.play(clip, 0.1)
	_anim.queue(clip_idle)


func _physics_process(delta: float) -> void:
	_piece_in -= delta
	super(delta)
	if _moves and _moves._dash_left > 0.0:
		_scrape(delta)


# --- la carica ----------------------------------------------------------------------------------------------------------------------------

func dash_pose(at_speed: float) -> void:
	super(at_speed)
	_anim.speed_scale = at_speed / RUSH


## La porta raschia il pavimento: faville e polvere dietro.
func _scrape(delta: float) -> void:
	_trail_in -= delta
	if _trail_in > 0.0:
		return
	_trail_in = 0.06
	var ahead := _flat(global_basis.z).normalized()
	var toe := global_position + ahead * 0.55 + _flat(global_basis.x) * randf_range(-0.3, 0.45) + Vector3.UP * 0.05
	Flurry.puff(global_position - ahead * 0.2, 5, {color = BarrowKit.DUST, ahead = -ahead * 0.8, speed = 0.7, lift = 0.5, size = 0.42, life = 0.9, fall = 0.8, spread = Vector3(0.3, 0.04, 0.3), bits = 0.25})
	Burst.spawn(get_parent(), toe, {count = 5, color = Color(1.0, 0.66, 0.28), size = 0.035, speed = 2.6, seconds = 0.3, fall = -7.0, radius = 0.05, lift = 0.8, spread = 50.0, glow = true})


## Finita la corsa: contro un muro ci sbatte e resta stordito, all'aperto pianta i piedi e frena.
func end_dash() -> void:
	super()
	if not health.is_alive():
		return
	if not _against_wall():
		_push = _flat(global_basis.z).normalized() * PUSHES
		_anim.play(&"brake", 0.06)
		_anim.queue(clip_idle)
		return
	_play_through(&"crash")
	_open_left = _held
	HoldMark.put(self, _held, OPEN)
	voice(data.guard_sound)
	BarrowKit.sound(self, BarrowKit.SLAB, global_position + Vector3.UP, 3.0, 0.9)
	BarrowKit.shake(self, 0.7)
	var front := global_position + _flat(global_basis.z).normalized() * 0.8
	Flurry.puff(front + Vector3.UP, 26, {color = BarrowKit.DUST, speed = 1.2, lift = 0.2, size = 0.42, life = 1.2, fall = 1.4, spread = Vector3(0.5, 0.7, 0.5), bits = 0.35})
	if not broken:
		_lose_piece(-_flat(global_basis.z).normalized())


func _against_wall() -> bool:
	var hit := KinematicCollision3D.new()
	return test_move(global_transform, _flat(global_basis.z).normalized() * 0.5, hit) and hit.get_collider() != _player and hit.get_normal().y < FLOOR_Y


# --- i colpi arrivano ---------------------------------------------------------------------------------------------------------------------

## Il gesto torna alla sua velocità proprio quando il colpo tocca terra: qui quello che si vede.
func speed_up_gesture() -> void:
	super()
	var move := _moves.current
	if move == null:
		return
	var ahead := _flat(global_basis.z).normalized()
	match move.id:
		&"charge":
			_anim.speed_scale = move.speed / RUSH      # `Enemy` l'ha appena rimessa a 1
		&"shove":
			_dust_at(global_position + ahead * 1.0, 12, ahead * 2.2)
			BarrowKit.shake(self, 0.2)
		&"swing", &"hew":
			_dust_at(global_position + ahead * 1.4, 8, Vector3.ZERO)
			BarrowKit.shake(self, 0.12)
		&"plant":
			_flash_seal(0.7)
			_dust_at(global_position + ahead * 0.7, 26, Vector3.ZERO)
			BarrowKit.shake(self, 0.75)
		&"smash":
			_dust_at(global_position + ahead * move.ahead, 30, Vector3.ZERO)
			_motes(10, 1.8, ahead * move.ahead)
			BarrowKit.shake(self, 0.8)
		&"sweep":
			for k in 7:                    # la polvere segue la sbarra, da destra a sinistra
				var way := ahead.rotated(Vector3.UP, deg_to_rad(lerpf(-80.0, 80.0, k / 6.0)))
				get_tree().create_timer(0.02 * k, false).timeout.connect(_dust_at.bind(global_position + way * 1.9, 5, way.rotated(Vector3.UP, PI * 0.5) * 2.0))
			BarrowKit.shake(self, 0.3)


func _dust_at(at: Vector3, many: int, push: Vector3) -> void:
	Flurry.puff(at + Vector3.UP * 0.08, many, {color = BarrowKit.DUST, ahead = push, speed = 1.5, lift = 0.45, size = 0.42, life = 1.0, fall = 1.2, spread = Vector3(0.35, 0.05, 0.35), bits = 0.35})


func _motes(many: int, speed: float, off := Vector3.ZERO) -> void:
	Burst.spawn(get_parent(), global_position + off + Vector3.UP * (0.3 if off else 1.4), {count = many, color = Color(GLOW[look], 0.9), size = 0.06, speed = speed, seconds = 1.3, fall = 0.4, radius = 0.5, lift = 0.8, drag = 0.8, glow = true})


func _flash_seal(seconds: float) -> void:
	if broken:
		return
	_seal.emission_energy_multiplier = SEAL_FLASH
	create_tween().tween_property(_seal, ^"emission_energy_multiplier", SEAL, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# --- dalla bara ---------------------------------------------------------------------------------------------------------------------------

## Porta e sbarra stanno appoggiate ai piedi della bara, dove la clip `draw` va a prenderle, col sigillo spento.
func bury() -> void:
	_seal.emission_energy_multiplier = 0.0
	_anim.play(&"draw", 0.0)
	_anim.seek(GRABS, true)
	var things: Array[MeshInstance3D] = [_bar]
	things.append_array(_pieces.values())
	if _growth:
		things.append(_growth)
	for mesh in things:
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.layers = mesh.layers
		for i in mesh.mesh.get_surface_count():
			copy.set_surface_override_material(i, mesh.get_active_material(i))
		get_parent().add_child(copy)
		copy.add_to_group(&"unlit")          # BarrowRoom: compare quando la sala si accende
		copy.global_transform = _where(mesh)
		_laid.append(copy)
		mesh.hide()
	_anim.play(clip_idle, 0.0)
	_anim.seek(0.0, true)


func take_up_lasts() -> float:
	return _anim.get_animation(&"draw").length


## Si volta, afferra le sue cose e pianta la porta davanti a sé: il sigillo si accende.
func take_up() -> void:
	_anim.play(&"draw", 0.25)
	_anim.queue(clip_idle)
	await get_tree().create_timer(GRABS, false).timeout
	for thing in _laid:
		thing.queue_free()
	_laid.clear()
	for piece: MeshInstance3D in _pieces.values() + [_bar]:
		piece.show()
	if _growth:
		_growth.show()
	BarrowKit.sound(self, BarrowKit.SLAB, global_position + Vector3.UP * 0.5, -10.0, 1.3)
	_dust_at(global_position - _flat(global_basis.z).normalized() * 0.7, 12, Vector3.ZERO)
	await get_tree().create_timer(SLAMS - GRABS, false).timeout
	var front := global_position + _flat(global_basis.z).normalized() * 0.65
	voice(data.moves[0].impact_sound)
	BarrowKit.sound(self, BarrowKit.SLAB, front, 2.0, 0.85)
	BarrowKit.shake(self, 0.8)
	_dust_at(front, 30, Vector3.ZERO)
	GroundCrack.split(get_parent(), front, global_basis.z, 1.7, 360.0, GLOW[look])
	_flash_seal(1.1)
	_motes(14, 1.6)
	await get_tree().create_timer(take_up_lasts() - SLAMS, false).timeout
