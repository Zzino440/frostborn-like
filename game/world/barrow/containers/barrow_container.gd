class_name BarrowContainer
extends "res://game/world/ruins/ruin_chest.gd"
## Quello che si apre in un tumulo o in una cripta (docs/dungeon.md → «I contenitori»): il sarcofago, chi non è tornato a casa, la tavola
## delle offerte, la giara sigillata, il forziere di cui il capo della stanza ha la chiave, il corredo di un morto, lo scrigno di ogni re.
## Dentro c'è quello che c'era nei bauli di prima: cambiano la forma, il gesto e il rischio. È fatto coi pezzi del kit
## (tools/blender/make_barrow_containers.py), quindi legge la luce della stanza come la pietra attorno. Una volta aperto resta aperto, e il
## mucchio se ne va quando è vuoto.
##   var box := BarrowContainer.new(&"tomb"); room.add_child(box); box.position = …; box.settle(room); box.fill(items)

signal loud                            ## si è aperto facendo rumore: chi dorme lì attorno l'ha sentito (Barrow._call_near)

const PUSH := preload("res://data/actions/action_door_push.tres")
const REACH_OUT := preload("res://data/actions/action_station_use.tres")
const LID := preload("res://assets/third_party/darkworld/chest/chest_lid_open_01.ogg")
const SATCHEL := preload("res://assets/third_party/darkworld/inventory/inv_cloth_place_02.ogg")
const CHAIN := preload("res://assets/third_party/freesound/barrow/lever.ogg")
const RATTLE := preload("res://assets/third_party/freesound/barrow/iron_tick_02.ogg")
const HOT := preload("res://assets/third_party/freesound/barrow/iron_tick_01.ogg")
const ICE: Array[AudioStream] = [preload("res://assets/third_party/freesound/blows/ice_crack_01.ogg"),
	preload("res://assets/third_party/freesound/blows/ice_crack_02.ogg"), preload("res://assets/third_party/freesound/blows/ice_burst_01.ogg")]
const SNUFF := preload("res://assets/third_party/freesound/barrow/trap_axe_02.ogg")

## Come è fatto ognuno, e in che stato si vede ogni pezzo: `parts` sempre, `shut` finché è chiuso, `inside` da quando si apre, `hoard`
## [pezzo, dove, misura] da quando si apre finché non è vuoto. `lid` sta su `hinge` e gira di `turn` gradi. `box` = ingombro, da terra;
## `work` = secondi di lavoro la prima volta; `show` = secondi in cui lo si vede aprirsi prima del pannello, che ferma il 3D; `lamp` = dove sta
## il lume che lo fa vedere da lontano (senza, ha la luce sua: `wicks`, le fiammelle, x y z e altezza).
const SHAPES: Dictionary[StringName, Dictionary] = {
	&"tomb": {title = "Sarcofago", parts = [&"loot_tomb"], inside = [&"loot_tomb_in"], hoard = [&"loot_hoard", Vector3(0.0, 0.22, 0.55), 0.8],
		lid = &"loot_tomb_lid", hinge = Vector3(0.0, 0.72, 0.0), box = Vector3(1.06, 0.9, 2.16), gesture = PUSH, work = 1.6, show = 0.95,
		lamp = Vector3(-0.75, 0.0, 1.15), surface = &"stone"},
	&"fallen": {title = "Chi non è tornato", parts = [&"loot_fallen"], hoard = [&"loot_fallen_in", Vector3.ZERO, 1.0],
		lid = &"loot_fallen_lid", hinge = Vector3(-0.55, 0.25, 0.3), turn = 115.0, box = Vector3(1.1, 0.8, 0.8), low = true, work = 1.0, show = 0.4,
		lamp = Vector3(0.95, 0.0, 0.35), surface = &"wood"},
	&"altar": {title = "Offerte ai morti", parts = [&"loot_altar"], shut = [&"loot_altar_lit"], inside = [&"loot_altar_out"],
		hoard = [&"loot_hoard", Vector3(0.0, 0.85, 0.08), 0.42], box = Vector3(1.5, 0.85, 0.84), gesture = REACH_OUT, work = 0.8, show = 0.7,
		wicks = [Vector4(-0.6, 1.005, -0.06, 0.1), Vector4(-0.48, 1.125, -0.2, 0.1), Vector4(-0.4, 0.915, 0.0, 0.08), Vector4(0.5, 1.085, -0.18, 0.1),
			Vector4(0.6, 0.945, -0.02, 0.08), Vector4(0.4, 0.975, -0.26, 0.09)], surface = &"stone"},
	&"jar": {title = "Giara", shut = [&"loot_jar"], inside = [&"loot_jar_open"], hoard = [&"loot_jar_in", Vector3.ZERO, 1.0],
		box = Vector3(0.74, 0.95, 0.74), gesture = PUSH, work = 0.7, show = 0.5, lamp = Vector3(0.85, 0.0, 0.1), surface = &"stone"},
	&"coffer": {title = "Forziere", parts = [&"loot_coffer"], shut = [&"loot_coffer_lock"], hoard = [&"loot_coffer_in", Vector3.ZERO, 1.0],
		lid = &"loot_coffer_lid", hinge = Vector3(0.0, 0.55, -0.3), turn = 100.0, box = Vector3(1.02, 0.75, 0.66), work = 1.2, show = 0.6,
		lamp = Vector3(0.95, 0.0, 0.1), surface = &"metal"},
	&"grave": {title = "Corredo", parts = [&"loot_grave"], hoard = [&"loot_hoard", Vector3(0.0, 0.26, 0.0), 0.95],
		lid = &"loot_grave_lid", hinge = Vector3(0.0, 0.46, -0.29), turn = 100.0, box = Vector3(1.02, 0.62, 0.6), work = 1.2, show = 0.5,
		lamp = Vector3(0.95, 0.0, 0.1), surface = &"wood"},
	&"hunter": {title = "Corredo del Cacciatore", parts = [&"loot_hunter"], hoard = [&"loot_hoard", Vector3(0.0, 0.36, 0.0), 1.15],
		lid = &"loot_hunter_lid", hinge = Vector3(0.0, 0.6, -0.37), turn = 100.0, box = Vector3(1.24, 0.85, 0.78), work = 1.2, show = 0.6, surface = &"wood"},
	&"smith": {title = "Corredo del Fabbro", parts = [&"loot_smith"], hoard = [&"loot_hoard", Vector3(0.0, 0.36, 0.0), 1.15],
		lid = &"loot_smith_lid", hinge = Vector3(0.0, 0.6, -0.37), turn = 100.0, box = Vector3(1.24, 0.8, 0.78), work = 1.2, show = 0.6, surface = &"metal"},
	&"frost": {title = "Corredo del Gelido", parts = [&"loot_frost"], shut = [&"loot_frost_ice"], hoard = [&"loot_hoard", Vector3(0.0, 0.36, 0.0), 1.15],
		lid = &"loot_frost_lid", hinge = Vector3(0.0, 0.6, -0.37), turn = 100.0, box = Vector3(1.3, 0.85, 0.85), work = 1.4, show = 0.8, surface = &"wood"},
	&"nameless": {title = "Corredo del Senza Nome", parts = [&"loot_nameless", &"loot_nameless_vigil"], hoard = [&"loot_hoard", Vector3(0.0, 0.36, 0.0), 1.15],
		lid = &"loot_nameless_lid", hinge = Vector3(0.0, 0.6, -0.37), turn = 100.0, box = Vector3(1.5, 1.0, 1.0), gesture = PUSH, work = 1.4, show = 0.8,
		wicks = [Vector4(-0.44, 0.31, 0.5, 0.07), Vector4(-0.36, 0.24, 0.54, 0.06), Vector4(0.32, 0.35, 0.54, 0.07), Vector4(-0.74, 0.41, 0.18, 0.08),
			Vector4(-0.74, 0.28, 0.06, 0.06), Vector4(0.76, 0.45, 0.1, 0.08), Vector4(0.74, 0.3, -0.04, 0.06)], surface = &"stone"},
}
const LAMP := &"lamp_clay"             ## il lume accanto (Barrow._box)…
const LAMP_SIZE := 1.25
const LAMP_WICK := Vector3(0.0, 0.1, 0.117)    ## …dove sta la fiammella…
const LAMP_FLAME := Vector2(0.16, 0.24)
const LAMP_POWER := 1.3
const LAMP_GLOW := Vector3(0.0, 0.637, 0.04)   ## …e da dove illumina: più in alto
const CANDLES := 1.5                   ## la luce di una tavola piena di candele
const CANDLES_GLOW := Vector3(0.0, 1.3, 0.35)
const SLIPS := 0.13                    ## metri che la lastra cede mentre la si spinge
const ASLANT := Vector3(0.78, 0.0, 0.12)       ## dove si ferma la lastra caduta, e quanto resta storta
const ASLANT_DEG := Vector2(6.0, 62.0)
const EXTRA_SHOW := 0.35               ## secondi in più quando dentro c'è un pezzo da portare addosso
const CHIPS := 8
const KEY_AT := [&"Hips", Vector3(0.17, -0.04, 0.1), Vector3.ZERO]    ## la chiave addosso al capo: osso, posto, gradi (`metadata/key` del nemico: dove si vede meglio)

var shape := &"grave"
var how: Dictionary = {}

var _shut: Array[MeshInstance3D] = []
var _inside: Array[MeshInstance3D] = []
var _hoard: MeshInstance3D
var _room: BarrowRoom
var _flames: Array[int] = []           ## le fiammelle in `BarrowRoom.air`
var _glow := -1                        ## la loro luce fra i fuochi della stanza
var _opened_at := -1.0
var _rng := RandomNumberGenerator.new()
var _strain: Tween


func _init(as_shape := &"grave") -> void:
	super()
	shape = as_shape
	how = SHAPES[shape]
	name = "Hoard"
	title = how.title
	set_meta(&"surface", how.surface)
	for piece: StringName in how.get("parts", []):
		_piece(piece)
	for piece: StringName in how.get("shut", []):
		_shut.append(_piece(piece))
	for piece: StringName in how.get("inside", []):
		_inside.append(_piece(piece))
	_hoard = _piece(how.hoard[0])
	_hoard.position = how.hoard[1]
	_hoard.scale = Vector3.ONE * float(how.hoard[2])
	for piece in _inside + [_hoard]:
		piece.hide()
	if how.has("lid"):
		lid = _piece(how.lid)
		lid.position = how.hinge
	var block := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = how.box
	block.shape = box
	block.position.y = box.size.y * 0.5
	add_child(block)
	var mark := MapMarker.new()
	mark.name = "MapMarker"
	mark.icon = MAP_CLOSED
	add_child(mark)
	if shape == &"jar":                    # si rompe anche con un colpo, come le urne
		var health := Health.new()
		health.name = "Health"
		health.max_health = 1.0
		add_child(health)
		health.died.connect(_break_open)


func _ready() -> void:
	var loot := LootContainer.of(self)
	loot.low = how.get("low", false)
	loot.work = how.work
	loot.gesture = how.get("gesture")
	loot.strained.connect(_give)
	loot.refused.connect(_rattle)
	loot.emptied.connect(_hoard.hide)


func _piece(called: StringName) -> MeshInstance3D:
	var node := BarrowKit.piece(called)
	node.layers = 2
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## Al suo posto in questa stanza, prima che la luce si cuocia: buio al piede, e le sue candele. Chi sale dal pavimento dopo la chiama quando è
## arrivato, e allora le candele prendono lì.
func settle(room: BarrowRoom, dark := true) -> void:
	_room = room
	_rng.seed = hash([shape, position.snappedf(0.1)])
	var here := room.global_transform.affine_inverse() * global_transform
	if dark:
		room.shades.append(Vector4(here.origin.x, here.origin.z, how.box.x * 0.55, 0.0))
	if not how.has("wicks"):
		return
	for wick: Vector4 in how.wicks:
		_flames.append(room.air.put(BarrowAir.Kind.FLAME, here * Vector3(wick.x, wick.y, wick.z), Vector2(0.6, 1.0) * wick.w, BarrowKit.look.glim,
				1.0, 1.5, _rng.randf(), BarrowAir.STAYS))
	_glow = room.add_heat(here * CANDLES_GLOW)
	room.tints[_glow] = BarrowKit.torch
	room.powers[_glow] = CANDLES * room.night


## Chi ha la chiave: finché sta in piedi il forziere non si apre.
func lock(why: String) -> void:
	LootContainer.of(self).locked = why


func unlock() -> void:
	LootContainer.of(self).locked = ""


## La chiave alla cintura di chi la porta. Ritorna il pezzo, che se ne va quando lui cade.
static func hang_key(on: Node3D) -> Node3D:
	var bodies := on.find_children("*", "Skeleton3D", true, false)
	var hook: Array = on.get_meta(&"key", KEY_AT)
	if bodies.is_empty() or (bodies[0] as Skeleton3D).find_bone(hook[0]) < 0:
		return null
	var belt := BoneAttachment3D.new()
	belt.bone_name = hook[0]
	bodies[0].add_child(belt)
	var key := BarrowKit.piece("loot_key")
	key.layers = 2
	key.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	belt.add_child(key)
	key.position = hook[1]
	key.rotation_degrees = hook[2]
	return belt


## La luce della prima apertura solo per quello che si porta addosso, si impugna o resta in casa: argento e materiali qui ci sono sempre.
func rarity() -> ItemData.Rarity:
	var top := ItemData.Rarity.COMMON
	for slot in LootContainer.of(self).inventory.slots:
		if slot.item and (slot.item.kind != ItemData.Kind.RESOURCE or slot.item.is_treasure()):
			top = maxi(top, slot.item.rarity) as ItemData.Rarity
	return top


func _show_on_map() -> void:
	if LootContainer.of(self).opened and not _told:
		_opened_at = Time.get_ticks_msec() / 1000.0
	super()


## Qui si vede sempre aprirsi, anche se dentro c'è roba comune.
func show_time() -> float:
	if _opened_at < 0.0:
		return 0.0
	var whole: float = how.show + (EXTRA_SHOW if _shown_at >= 0.0 else 0.0)
	return maxf(whole - (Time.get_ticks_msec() / 1000.0 - _opened_at), 0.0)


func open_lid(on: bool) -> void:
	if not on or _lid_up:
		return
	_lid_up = true
	if _strain:
		_strain.kill()
	if not LootContainer.of(self).is_empty():
		_hoard.show()
	match shape:
		&"tomb":
			_push_off()
			_inside[0].show()
		&"altar":
			_snuff()
		&"jar":
			_smash()
		_:
			if shape == &"frost":
				_shatter()
			elif shape == &"coffer":
				_drop_chain()
			_swing(0.15 if shape == &"frost" else 0.0)


# --- come si apre ognuno -------------------------------------------------------------------------------------------------------------------

## Il coperchio sulla sua cerniera.
func _swing(after: float) -> void:
	var stream := SATCHEL if shape == &"fallen" else BarrowKit.SLIDE if shape == &"nameless" else LID
	var tween := create_tween()
	tween.tween_interval(after)
	tween.tween_callback(func() -> void:
			BarrowKit.sound(self, stream, global_position + Vector3.UP * 0.5, -7.0 if shape == &"nameless" else 0.0, 1.25 if shape == &"nameless" else _rng.randf_range(0.92, 1.06))
			if shape == &"smith":
				BarrowKit.sound(self, HOT, global_position + Vector3.UP * 0.5, -4.0))
	tween.tween_property(lid, ^"rotation:x", deg_to_rad(-float(how.turn)), 0.62 if shape == &"nameless" else 0.42) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## La lastra finisce di scivolare, si inclina e cade di fianco, dalla parte opposta a chi spinge.
func _push_off() -> void:
	var side := _away()
	var slab := create_tween()
	slab.tween_property(lid, ^"position:x", 0.5 * side, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slab.tween_property(lid, ^"position", ASLANT * Vector3(side, 1.0, 1.0), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slab.parallel().tween_property(lid, ^"rotation", Vector3(0.0, deg_to_rad(ASLANT_DEG.x * side), deg_to_rad(-ASLANT_DEG.y * side)), 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slab.tween_callback(func() -> void:
			var at := to_global(Vector3(1.15 * side, 0.1, 0.1))
			BarrowKit.sound(self, BarrowKit.SLAB, at, -3.0, 1.08)
			BarrowKit.dust(at, Vector3(0.2, 0.05, 0.9), 22)
			BarrowKit.shake(self, 0.12)
			loud.emit())


## Da che parte cade: via dal PG, o a destra se le sta di testa.
func _away() -> float:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return 1.0 if player == null or to_local(player.global_position).x < 0.4 else -1.0


## Preso quello che c'era, le candele si spengono una dopo l'altra, e la stanza con loro.
func _snuff() -> void:
	for piece in _shut:
		piece.hide()
	for piece in _inside:
		piece.show()
	BarrowKit.sound(self, SNUFF, global_position + Vector3.UP, -14.0, 0.7)
	if _room == null:
		return
	for n in _flames.size():
		get_tree().create_timer(0.09 * n, false).timeout.connect(func() -> void:
				if is_instance_valid(_room):
					_room.air.set_level(_flames[n], 0.0))
	_room.steady[_glow] = false
	create_tween().tween_method(func(v: float) -> void: _room.powers[_glow] = v, _room.powers[_glow], 0.0, 0.6)


## Spinta o colpita, la giara va in pezzi: quello che c'era dentro resta fra i cocci, da raccogliere.
func _smash() -> void:
	for piece in _shut:
		piece.hide()
	for piece in _inside:
		piece.show()
	(get_node(^"Health") as Health).health = 0.0       # non si colpisce due volte
	collision_layer = 0
	BarrowKit.sound(self, BarrowKit.URN, global_position, 1.0, 0.78)
	BarrowKit.dust(global_position + Vector3.UP * 0.4, Vector3(0.25, 0.3, 0.25), 14)
	_fling(&"shard", BarrowKit.CLAY, 7, Vector2(0.2, 0.7), 1.5)
	loud.emit()


## Rotta da un colpo: è già aperta, resta da raccogliere.
func _break_open() -> void:
	if not _lid_up:
		open_lid(true)
		LootContainer.of(self).open()


## La crosta di ghiaccio salta via.
func _shatter() -> void:
	for piece in _shut:
		piece.hide()
	BarrowKit.sound(self, ICE[2], global_position + Vector3.UP * 0.6, -1.0)
	_fling(&"loot_ice_chip", null, CHIPS, Vector2(0.45, 0.8), 1.0)
	BarrowKit.dust(global_position + Vector3.UP * 0.6, Vector3(0.6, 0.2, 0.4), 12)


## La catena col lucchetto si affloscia a terra davanti al forziere.
func _drop_chain() -> void:
	BarrowKit.sound(self, CHAIN, global_position + Vector3.UP * 0.4, -5.0, 1.2)
	var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_shut[0], ^"scale", Vector3(1.12, 0.08, 1.12), 0.16)
	fall.parallel().tween_property(_shut[0], ^"position", Vector3(0.0, 0.0, 0.08), 0.16)


## Pezzi che volano attorno e restano a terra un po'. `rise` = da che altezza a che altezza partono.
func _fling(piece: StringName, material: Material, many: int, rise: Vector2, size: float) -> void:
	for i in many:
		var bit := BarrowKit.piece(piece, material)
		bit.layers = 2
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bit)
		bit.scale = Vector3.ONE * size * _rng.randf_range(0.75, 1.2)
		var angle := TAU * i / many + _rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		bit.position = out * 0.3 + Vector3.UP * _rng.randf_range(rise.x, rise.y)
		bit.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU
		var tween := bit.create_tween()
		var time := _rng.randf_range(0.28, 0.5)
		tween.tween_property(bit, ^"position", out * _rng.randf_range(0.75, 1.35) + Vector3.UP * 0.05, time).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(bit, ^"rotation:x", -PI * 0.5, time)
		tween.tween_interval(6.0 + _rng.randf())
		tween.tween_property(bit, ^"scale", Vector3.ONE * 0.01, 0.4)
		tween.tween_callback(bit.queue_free)


# --- mentre il PG ci lavora ----------------------------------------------------------------------------------------------------------------

## La lastra cede a strappi, il ghiaccio scricchiola. Lasciato a metà resta com'è: la volta dopo si riparte da lì.
func _give(seconds: float) -> void:
	if _strain:
		_strain.kill()
	_strain = null
	if _lid_up or not shape in [&"tomb", &"frost"]:
		return
	_strain = create_tween()
	if shape == &"frost":
		for k in 2:
			_strain.tween_callback(func() -> void:
					BarrowKit.sound(self, ICE[k], global_position + Vector3.UP * 0.6, -8.0, _rng.randf_range(0.95, 1.1))
					_fling(&"loot_ice_chip", null, 2, Vector2(0.6, 0.85), 0.5))
			_strain.tween_interval(seconds * 0.45)
		return
	var side := _away()
	var from := absf(lid.position.x)
	BarrowKit.works(self, BarrowKit.SLIDE, global_position + Vector3.UP * 0.7, 3.0, 0.8)
	for k in 3:
		_strain.tween_property(lid, ^"position:x", side * minf(from + SLIPS * (k + 1) / 3.0, SLIPS * 1.6), seconds * 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_strain.tween_interval(seconds * 0.12)


## Senza la chiave il lucchetto balla e basta.
func _rattle() -> void:
	BarrowKit.sound(self, RATTLE, global_position + Vector3.UP * 0.4, -3.0, _rng.randf_range(0.95, 1.1))
	if _shut.is_empty():
		return
	var shake := create_tween()
	for turn: float in [2.5, -2.0, 1.2, 0.0]:
		shake.tween_property(_shut[0], ^"rotation:z", deg_to_rad(turn), 0.05)
