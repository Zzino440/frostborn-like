class_name BarrowCoffin
extends Node3D
## Un sarcofago con qualcuno dentro (sala del re, cripte): la vasca cucita nella stanza, il coperchio sciolto, e il risveglio di chi ci
## sta (docs/dungeon.md → «Come si alza dal sarcofago»). Il gesto è di CoffinRise, luce e polvere di
## CoffinWake; qui il coperchio, i colpi e l'attimo in cui diventa un nemico come gli altri.
## `place`, poi `lay` con chi ci dorme; al risveglio `stir` (qualcuno bussa da dentro) e `open`.

const RESTS := 0.24                    ## da un lato il coperchio caduto resta sullo zoccolo, alto così
const DRIFT := 0.2                     ## quanto cade più verso i piedi: dalla testa ci stanno le zanne
const TIPPED := 46.0                   ## gradi a cui il coperchio tocca terra col bordo, prima di abbattersi
const CLEAR := 1.3                     ## metri che si fa attorno quando scende
const DRUM_FROM := 3.06                ## da qui il tamburo di BarrowKit.KING_RISE (a 2,45 s) cade quando è in piedi
const PUSH := 2.6                      ## m/s con cui scosta chi c'è

signal kindled                         ## alza la testa e gli occhi si accendono

var size := Vector3.ONE

var _lid: MeshInstance3D
var _who: Enemy
var _rise: CoffinRise
var _wake: CoffinWake
var _layer := 0


## La vasca nella stanza, chiusa. `size` = quante volte il pezzo del kit.
static func place(room: BarrowRoom, where: Vector3, how_big := Vector3.ONE) -> BarrowCoffin:
	var coffin := BarrowCoffin.new()
	coffin.size = how_big
	room.add_child(coffin)
	coffin.position = where
	room.add_box("sarcophagus", where, how_big)
	coffin._lid = BarrowKit.piece("lid")
	coffin._lid.layers = 2
	coffin.add_child(coffin._lid)
	coffin._lid.scale = how_big
	coffin._lid.position.y = CoffinRise.OUTSIDE.y * how_big.y
	coffin._wake = CoffinWake.new(how_big, coffin._lid)
	coffin.add_child(coffin._wake)
	return coffin


## Chi ci dorme: nascosto e fermo finché non si apre. Il suo gesto si calcola adesso, mentre la stanza si monta.
func lay(who: Enemy) -> void:
	_who = who
	_rise = CoffinRise.of(who, who.idle_clip(), size)
	who.global_position = to_global(Vector3(0.0, 0.0, _rise.out))
	who.rotation.y = 0.0
	who.bury()
	_wake.cover(who)


## Due colpi da dentro, il secondo più forte. Poi silenzio.
func stir() -> void:
	for strength: float in [0.55, 1.0]:
		_hit(BarrowKit.SLAB, Vector3(0.0, 0.6, 0.0), lerpf(-20.0, -8.0, strength), 0.62, 0.3 * strength)
		_wake.knock(strength)
		_hop(0.035 * strength, 1.6 * strength)
		if strength == 1.0:
			BarrowKit.rattle(self, global_position, 0.0, 3)
		await get_tree().create_timer(0.85 if strength < 1.0 else 0.6, false).timeout


## Il coperchio cade, chi c'è si alza e scende: solo alla fine si può colpire.
func open() -> void:
	_who.process_mode = Node.PROCESS_MODE_INHERIT
	_who.set_physics_process(false)
	_layer = _who.collision_layer
	_who.collision_layer = 0               # finché è là dentro non ferma nessuno
	_who.act(_rise.clip)
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method(&"glance"):
		camera.call(&"glance", global_position + Vector3(0.0, 0.0, _rise.out * 0.5), CoffinRise.when(CoffinRise.LENGTH) + _who.take_up_lasts() - 0.8)
	_wake.open()
	_move_lid()
	_straighten()
	var room := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var long := CoffinRise.when(CoffinRise.LENGTH)
	room.tween_method(_make_room, 0.0, long, long)
	var beats := create_tween()
	var gone := 0.0
	for beat: Array in _beats():
		var at := CoffinRise.when(beat[0])
		beats.tween_interval(maxf(at - gone, 0.001))
		beats.tween_callback(beat[1])
		gone = at
	await beats.finished
	await _who.take_up()
	_who.home = _who.global_position
	_who.set_physics_process(true)
	_who.add_to_group(Targeting.GROUP)


## Quello che si sente e la polvere che si alza, in ordine: [momento del gesto (CoffinRise), cosa].
func _beats() -> Array:
	var rim := CoffinRise.OUTSIDE * size
	var pull := -0.1 * size.z
	return [
		[0.02, func() -> void:
			_hit(BarrowKit.SLAB, Vector3(0.0, rim.y, 0.0), -9.0, 1.3, 0.2)
			_dust(Vector3(0.0, rim.y, 0.0), Vector3(rim.x, 0.03, rim.z), 16)],
		[0.12, _who.show],                 # un attimo dopo la prima posa: se no per un fotogramma lo si vede in piedi qui fuori
		[CoffinRise.SLIDES, func() -> void:
			BarrowKit.sound(self, BarrowKit.SLIDE, global_position, 1.0)
			_dust(Vector3(0.0, rim.y, 0.0), Vector3(rim.x, 0.05, rim.z), 24)],
		[CoffinRise.GRABS[0], _grab.bind(Vector3(-rim.x, rim.y, pull))],
		[CoffinRise.FALLS, func() -> void:
			_hit(BarrowKit.SLAB, Vector3(rim.x * 2.0, 0.0, DRIFT), 2.0, 1.0, 0.55)
			_dust(Vector3(rim.x + 0.9 * size.x, 0.1, DRIFT), Vector3(0.8 * size.x, 0.05, rim.z), 34)],
		[CoffinRise.GRABS[1], _grab.bind(Vector3(rim.x, rim.y, pull))],
		[DRUM_FROM, func() -> void: BarrowKit.sound(self, BarrowKit.KING_RISE, global_position + Vector3.UP, 3.0)],
		[CoffinRise.LOOKS - 0.06, func() -> void:
			_wake.kindle()
			kindled.emit()],
		[CoffinRise.STANDS - 0.3, func() -> void: _wake.shake_off()],
		[CoffinRise.RIM_STEP, func() -> void:
			_step(Vector3(0.0, rim.y, rim.z), 0.18)
			_dust(Vector3(0.0, rim.y, rim.z), Vector3(0.25, 0.02, 0.1), 8)],
		[CoffinRise.LANDS, func() -> void:
			_who.collision_layer = _layer
			_hit(BarrowKit.SLAB, Vector3(0.0, 0.0, _rise.out), -5.0, 1.2, 0.6)
			_step(Vector3(0.0, 0.0, _rise.out), 0.0)
			_wake.land(Vector3(0.0, 0.0, _rise.out))],
		[CoffinRise.FOLLOWS, func() -> void: _step(Vector3(0.0, 0.0, _rise.out), 0.15)],
		[CoffinRise.LENGTH, func() -> void: pass],
	]


func _hit(stream: AudioStream, at: Vector3, volume_db: float, pitch: float, strength: float) -> void:
	BarrowKit.sound(self, stream, to_global(at), volume_db, pitch)
	BarrowKit.shake(self, strength)


## Chi sta dove cade il coperchio o dove lui scende viene spinto via a piedi, piano: niente lastre in testa, e nessuno dentro nessuno.
func _make_room(t: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if player == null:
		return
	for spot: Array in [[Vector3(CoffinRise.OUTSIDE.x * size.x + 0.9, 0.0, DRIFT), 1.5 * size.z, 0.6, CoffinRise.FALLS], [Vector3(0.0, 0.0, _rise.out), CLEAR, CoffinRise.STANDS, CoffinRise.LENGTH]]:
		var away := player.global_position - to_global(spot[0])
		away.y = 0.0
		if t >= CoffinRise.when(spot[2]) and t <= CoffinRise.when(spot[3]) and away.length() < spot[1]:
			var way := away.normalized() if away.length() > 0.05 else global_basis.z
			player.move_and_collide(way * PUSH * get_physics_process_delta_time())


## Una mano che si chiude sul bordo di pietra.
func _grab(at: Vector3) -> void:
	_hit(BarrowKit.SLAB, at, -13.0, 1.6, 0.0)
	_dust(at, Vector3(0.12, 0.03, 0.2), 9)


func _step(at: Vector3, strength: float) -> void:
	if _who.data.step_sound:
		BarrowKit.sound(self, _who.data.step_sound, to_global(at), -2.0, 0.9)
	BarrowKit.shake(self, strength)


func _dust(at: Vector3, extents: Vector3, many: int) -> void:
	_wake.puff(at, extents, many)


## Le pieghe che tiene sempre (HunchModifier) sposterebbero le mani dal bordo: tornano mentre scende.
func _straighten() -> void:
	for node in _who.find_children("*", "SkeletonModifier3D", true, false):
		var hunch := node as HunchModifier
		if hunch:
			var full := hunch.influence
			hunch.influence = 0.0
			var tween := create_tween()
			tween.tween_interval(CoffinRise.when(CoffinRise.STANDS))
			tween.tween_property(hunch, ^"influence", full, CoffinRise.when(CoffinRise.LENGTH) - CoffinRise.when(CoffinRise.STANDS)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# --- il coperchio -------------------------------------------------------------------------------------------------------------------------

## Un colpo da sotto lo alza di `high` metri, storto di `lean` gradi, e lui ricade (0,17 s).
func _hop(high: float, lean: float) -> Tween:
	var top := CoffinRise.OUTSIDE.y * size.y
	var tween := create_tween()
	tween.tween_property(_lid, ^"position:y", top + high, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_lid, ^"rotation:z", deg_to_rad(-lean), 0.07)
	tween.tween_property(_lid, ^"position:y", top, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_lid, ^"rotation:z", 0.0, 0.1)
	return tween


## Un colpo da sotto lo fa sobbalzare, poi scorre, passa il bordo, tocca terra con un fianco e si abbatte.
func _move_lid() -> void:
	var tween := _hop(0.055, 2.2)
	tween.tween_interval(CoffinRise.SLIDES - 0.17)
	tween.tween_method(_slide, 0.0, 1.0, CoffinRise.TIPS - CoffinRise.SLIDES).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_method(_fall, 0.0, 1.0, CoffinRise.FALLS - CoffinRise.TIPS)
	var down := _lid_down()
	tween.tween_property(_lid, ^"rotation:z", down.basis.get_euler().z - deg_to_rad(1.6), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_lid, ^"rotation:z", down.basis.get_euler().z, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _slide(x: float) -> void:
	_lid.position = Vector3((CoffinRise.OUTSIDE.x + 0.04) * size.x * x, CoffinRise.OUTSIDE.y * size.y, DRIFT * 0.5 * x)
	_lid.rotation = Vector3(0.0, deg_to_rad(4.0) * x, 0.0)


func _fall(x: float) -> void:
	var edge := Vector3(CoffinRise.OUTSIDE.x * size.x, CoffinRise.OUTSIDE.y * size.y, DRIFT * 0.5)
	var tip := deg_to_rad(TIPPED)
	var half := CoffinRise.LID.x * size.x
	if x < 0.62:                           # gira sul bordo della vasca, scivolando
		var part := x / 0.62
		part *= part
		var along := lerpf(0.04 * size.x, edge.y / sin(tip) - half, part)
		_lid.position = edge + Vector3(cos(tip * part), -sin(tip * part), 0.0) * along
		_lid.rotation = Vector3(0.0, deg_to_rad(4.0), -tip * part)
	else:
		var part := (x - 0.62) / 0.38
		var from := edge + Vector3(cos(tip), -sin(tip), 0.0) * (edge.y / sin(tip) - half)
		var down := _lid_down()
		_lid.position = from.lerp(down.origin, part)
		_lid.rotation = Vector3(0.0, deg_to_rad(lerpf(4.0, 6.0, part)), lerpf(-tip, down.basis.get_euler().z, part * part))


## A terra: un fianco sullo zoccolo, l'altro sul pavimento.
func _lid_down() -> Transform3D:
	var half := CoffinRise.LID.x * size.x
	var lean := asin(RESTS / (half * 2.0))
	return Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(6.0), -lean)), Vector3(CoffinRise.PLINTH * size.x - 0.1 + half * cos(lean), RESTS * 0.5, DRIFT * size.z))
