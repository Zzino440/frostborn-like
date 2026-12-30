class_name Swathed
extends CryptFigure
## Il Veglio (docs/dungeon.md → «Le figure delle cripte»): alto, avvolto nelle bende, due monete sugli occhi. Lento, ma arriva lontano, e
## da chi gli sta addosso si fa tirare via da una benda. Due modi di combattere. Chi chiama i morti (cappuccio e verga): striscia senza
## che si vedano i passi, frusta con le bende, urla, batte la verga per terra. Chi ha le braci (bruciato, senza cappuccio): zoppica con le
## mani accese, schiaffeggia, lancia, soffia. A metà vita le bende del petto si strappano, le monete cadono e gli si vede il fuoco dentro.
## Modello e clip da script (tools/sculpt). Mosse di tutti e due in data/enemies/enemy_swathed.tres, di ognuno in
## data/crypts/moves/swathed_*.tres.

const EMBER := Color(1.0, 0.42, 0.1)
const BURNT := preload("res://assets/creatures/swathed/creature_swathed_base_burnt_v01.jpg")
const EMBERS := preload("res://assets/creatures/swathed/creature_swathed_base_embers_v01.jpg")
const FIRE := preload("res://game/world/enemies/burst_fx_fire.tscn")
const STRAIN := preload("res://assets/third_party/freesound/crypts/swathed_strain_01.ogg")
const WAKE := preload("res://assets/third_party/freesound/crypts/swathed_wake_01.ogg")      ## questo e i tre qui sotto sono a tempo con le loro clip
const IGNITE := preload("res://assets/third_party/freesound/crypts/swathed_light_01.ogg")
const DROP := preload("res://assets/third_party/freesound/crypts/swathed_drop_01.ogg")
const CRUMBLE := preload("res://assets/third_party/freesound/crypts/swathed_crumble_01.ogg")
const SILVER := preload("res://game/ui/sounds/coin_silver.tres")
const HANDS: Array[StringName] = [&"LeftHand", &"RightHand"]
const EYES_FURY := 4.4
const FLASH := 7.0
const STRAINS := 0.3                   ## secondo di `burst` in cui comincia a tirare le bende…
const RIPS := 0.98                     ## …in cui si strappano…
const RIPS_DOWN := 2.15                ## …e in cui ritocca terra
const LEAVES := 0.12                   ## `drag_*`: la benda ha preso e lui parte…
const LANDS_AT := 0.62                 ## …e quando rimette i piedi a terra
const HOOK := 1.0                      ## metri oltre l'arrivo a cui la benda si aggrappa
const SKIDS := 3.0
const CALLS := 0.62                    ## secondo di `wake` in cui apre la mano verso la verga…
const CATCHES := 0.98                  ## …in cui gli arriva…
const PLANTS := 1.42                   ## …e in cui la pianta
const LIGHTS := 1.28                   ## secondo di `e_wake` in cui le mani prendono fuoco
const HELD_FIRE := 0.62                ## quanto ardono le mani quando non fa niente

@export var embers := false            ## ha le braci invece della verga

var _fires: Array[Fire] = []
var _crackle: AudioStreamPlayer3D
var _fire := 0.0                       ## quanto ardono adesso…
var _fire_rest := HELD_FIRE            ## …e a che forza tornano
var _band: LinenBand                   ## la frusta di questo colpo
var _band_move: EnemyMoveData
var _fan: BreathFan
var _trail_in := 0.0


func _ready() -> void:
	if embers:                             # prima di `super`, che prepara queste
		clip_idle = &"e_idle"
		clip_walk = &"e_walk"
		clip_run = &"e_run"
		clip_dead = &"e_death"
		clip_dash = &"e_rush"
		walk_clip_speed = 1.57
		run_clip_speed = 2.7
		walk_step_times = [0.05, 0.62]
		run_step_times = [0.05, 0.52]
	super()
	if embers:                             # addosso a chi arde non cresce niente
		for kind: String in GROWS:
			_part(kind + "Body").hide()
	_part("Hood").visible = not embers
	_part("Staff").visible = not embers
	_anim.get_animation(&"stand").loop_mode = Animation.LOOP_LINEAR
	if embers:
		_lit.body.albedo_texture = BURNT
		_lit.body.emission_texture = EMBERS
		_light_hands()
	else:
		_hold_staff()
		_anim.get_animation(&"call").set_meta(&"cues", [[0.5, &"tap", &"Rod"], [0.95, &"tap", &"Rod"], [1.4, &"tap", &"Rod"], [1.86, &"raise", &"LeftHand"]])


func dress(who: CryptDeadData, _i := 0) -> void:
	embers = who.attitude == CryptDeadData.Attitude.EMBERS


func light() -> Color:
	return EMBER if embers else super()


func warm(holder: Node3D, at: Vector3) -> void:
	super(holder, at)
	LinenBand.warm(holder, at)
	BreathFan.warm(holder, at)


## Com'è una sua benda sciolta (LinenBand).
func linen() -> Dictionary:
	var tint := _lit.body.albedo_color.srgb_to_linear()
	var cloth := LinenBand.LINEN.srgb_to_linear()
	return {color = Vector3(cloth.r * tint.r, cloth.g * tint.g, cloth.b * tint.b), burnt = 1.0 if embers else 0.0, glow = light()}


## Lo strappo a metà vita è una clip del modello.
func _prepare_moves() -> void:
	fury = _anim.get_animation(&"e_burst" if embers else &"burst").duplicate()
	fury.set_meta(&"cues", [[STRAINS, &"strain", &"Chest"], [RIPS, &"burst", &"Chest"], [RIPS_DOWN, &"land", &"Hips"]])
	super()


func _part(what: String) -> MeshInstance3D:
	return _model.find_child(what, true, false)


## La scia dei colpi segue la verga: due punti, il modello è già quello (BlowTrail).
func _hold_staff() -> void:
	var hand := BoneAttachment3D.new()
	hand.name = "HandR"
	_bones().add_child(hand)
	hand.bone_name = &"Rod"
	var ends := Node3D.new()
	hand.add_child(ends)
	for point: Array in [["Grip", 0.1], ["Tip", 0.95]]:
		var spot := Node3D.new()
		spot.name = point[0]
		spot.position.y = point[1]
		ends.add_child(spot)


func _light_hands() -> void:
	_fire = HELD_FIRE
	for bone in HANDS:
		var flame := Fire.new()
		flame.wide = false
		flame.size = Vector2(0.3, 0.42)
		flame.halo = 0.5
		flame.sparks = 3
		flame.top_level = true             # le fiamme salgono, comunque sia girata la mano
		add_child(flame)
		_fires.append(flame)
	_crackle = AudioStreamPlayer3D.new()   # da vicino lo si sente ardere
	_crackle.stream = BarrowKit.EMBERS
	_crackle.bus = &"SFX"
	_crackle.unit_size = 4.0
	_crackle.max_distance = 30.0
	_crackle.autoplay = true
	add_child(_crackle)


func _process(delta: float) -> void:
	if _fires.is_empty():
		return
	_fire = lerpf(_fire, 0.0 if state == State.DEAD else _fire_rest, 1.0 - exp(-delta * (1.6 if state == State.DEAD else 3.0)))
	for i in 2:
		var hand := bone_at(HANDS[i])
		_fires[i].global_position = hand.origin + (hand.basis.y.normalized() * 0.1 + Vector3.DOWN * 0.05)
		_fires[i].burn(_fire * Flurry.dice.randf_range(0.92, 1.08) if visible else 0.0, minf(_fire, 1.0))
	_crackle.volume_db = linear_to_db(maxf(_fire * 0.4, 0.0001)) if visible else -80.0


func _physics_process(delta: float) -> void:
	super(delta)
	var move := _moves.current if state == State.ATTACK else null
	if _band_move and move != _band_move:      # annullato a metà: la benda gli torna in mano
		if is_instance_valid(_band) and _band._time < 0.0:
			_band.drop()
		_band_move = null
	if _fan and move == null:
		_fan.stop()
		_fan = null
	if move == null:
		return
	var left := blow_left()
	match move.id:
		&"lash" when _band_move == null and left <= LinenBand.LASH_FROM:
			_unroll(LinenBand.lash(self, &"LeftHand", _moves._strikes[0].dir, move.reach, move.arc_deg, left), move)
		&"crack" when _band_move == null and left <= LinenBand.CRACK_FROM:
			_unroll(LinenBand.crack(self, &"LeftHand", _moves._strikes[0].dir, move.reach, left), move)
		&"rush" when _moves._dash_left > 0.0:
			_blaze_behind(delta)
	if _fan:
		_fan.follow(_mouth())
	if embers and move.warning > 0.0 and left < move.warning:    # più si avvicina il colpo più le mani ardono
		_fire = maxf(_fire, lerpf(1.25, _fire_rest, clampf(left / move.warning, 0.0, 1.0)))


func _unroll(band: LinenBand, move: EnemyMoveData) -> void:
	_band = band
	_band_move = move


# --- i colpi arrivano ---------------------------------------------------------------------------------------------------------------------

func speed_up_gesture() -> void:
	super()
	var move := _moves.current
	if move == null:
		return
	match move.id:
		&"jab":
			_dust_at(global_position + _ahead() * 1.4, 5, _ahead() * 1.6)
			shake(0.12)
		&"lash":
			_band.flash(0.9, 0.35)
			for k in 6:                        # la polvere segue la benda, da destra a sinistra
				var way := _ahead().rotated(Vector3.UP, deg_to_rad(lerpf(-0.45, 0.45, k / 5.0) * move.arc_deg))
				get_tree().create_timer(0.02 + 0.022 * k, false).timeout.connect(_dust_at.bind(global_position + way * move.reach * 0.75, 5, way.rotated(Vector3.UP, PI * 0.5) * 2.2))
			shake(0.2)
		&"crack":
			_band.flash(1.4, 0.4)
			shake(0.35)
		&"wail":
			_breathe_out(move, 0.75, {near = light().lerp(Color.WHITE, 0.35), far = light(), thick = 0.42, wide = 5.0, fast = 3.0, waves = 2.6})
			_flare(&"body", FLASH, _burning(), 0.9)
			_dust_at(global_position + _ahead() * 1.6, 16, _ahead() * 4.5)
			shake(0.4)
		&"toll":
			_ring_out(move.reach, 0.7)
		&"tolls":
			_ring_out(2.2, 0.55)
		&"palms":
			_slap()
		&"ash":
			_breathe_out(move, 0.7, {near = Color(1.0, 0.5, 0.14), far = Color(0.24, 0.21, 0.2), thick = 0.7, wide = 1.7, fast = 2.2})
			_flare(&"body", FLASH, _burning(), 1.2)
			for k in 9:
				var way := _ahead().rotated(Vector3.UP, deg_to_rad(Flurry.dice.randf_range(-0.45, 0.45) * move.arc_deg))
				Burst.spawn(get_parent(), _mouth() + way * 0.4, {count = 5, color = Color(1.0, 0.55, 0.18), size = 0.055, speed = Flurry.dice.randf_range(4.0, 8.0), seconds = 0.8, fall = -2.5, radius = 0.1, way = way + Vector3.DOWN * 0.12, spread = 9.0, drag = 2.4, glow = true})
				Flurry.puff(_mouth() + way * 0.8, 3, {color = Color(0.16, 0.14, 0.135, 0.85), ahead = way * 6.0 + Vector3.DOWN * 0.8, speed = 0.7, lift = 0.0, size = 0.5, life = 1.0, fall = 0.2, drag = 1.8, bits = 0.1})
			shake(0.3)
		&"pyre":
			_flare(&"body", FLASH, _burning(), 1.6)
			_fire = 2.4
			_motes(24, 3.2, _ahead() * 0.5)
			SweepRing.spawn(self, move.reach, Color(EMBER, 0.8), Color(1.0, 0.86, 0.55), 0.35)
			shake(0.7)


func cue(what: StringName, at: Transform3D) -> void:
	super(what, at)
	match what:
		&"strain":
			sound(STRAIN, self)
		&"land":
			_dust_at(global_position, 14, Vector3.ZERO)
			pound(global_position, 1.2)
			shake(0.3)
		&"tap":
			SweepRing.spawn(self, 1.5, Color(light(), 0.35), light().lerp(Color.WHITE, 0.4), 0.4)
			_dust_at(Vector3(at.origin.x, global_position.y, at.origin.z), 5, Vector3.ZERO)
			shake(0.15)
		&"raise":
			_flare(&"body", FLASH, _burning(), 1.4)
			_motes(18, 2.0)
			SweepRing.spawn(self, 6.0, Color(light(), 0.55), light().lerp(Color.WHITE, 0.5), 0.7)
			shake(0.35)


## La lash l'ha preso: la benda gli resta attorno alle gambe finché è rallentato.
func got_prey(move: EnemyMoveData) -> void:
	if move.id == &"lash":
		LinenBand.wrap(self, prey(), move.slow_time)


## Quanto sono accesi occhi e petto quando non succede niente.
func _burning() -> float:
	return EYES_FURY if _moves.phase > 1 else EYES


## La verga batte: un anello di luce corre sul pavimento, i sonagli si accendono.
func _ring_out(reach: float, force: float) -> void:
	SweepRing.spawn(self, reach, Color(light(), 0.5), light().lerp(Color.WHITE, 0.4), 0.35)
	_flare(&"body", FLASH, _burning(), 0.7)
	_dust_at(global_position + _ahead() * 0.55, roundi(24.0 * force), Vector3.ZERO)
	_motes(8, 1.8, _ahead() * 0.5)
	shake(force)


## Una mano di brace: faville nel verso dello schiaffo.
func _slap() -> void:
	_fire = 1.5
	var hands := HANDS.map(func(bone: StringName) -> Vector3: return bone_at(bone).origin)
	var at: Vector3 = hands[0] if (hands[0] - global_position).dot(_ahead()) > (hands[1] - global_position).dot(_ahead()) else hands[1]
	Burst.spawn(get_parent(), at, {count = 14, color = Color(1.0, 0.6, 0.2), size = 0.05, speed = 4.2, seconds = 0.45, fall = -6.0, radius = 0.08, way = _ahead() + Vector3.UP * 0.25, spread = 38.0, glow = true})
	shake(0.12)


func _breathe_out(move: EnemyMoveData, seconds: float, how: Dictionary) -> void:
	_fan = BreathFan.spawn(self, _mouth(), _ahead(), move.reach, move.arc_deg, seconds, how.merged({out = true}))


func _mouth() -> Vector3:
	return bone_at(&"Head").origin + _ahead() * 0.14


# --- a metà vita --------------------------------------------------------------------------------------------------------------------------

## Il petto si strappa: brandelli da tutte le parti, le monete cadono, dentro arde.
func _burst_out() -> void:
	super()
	SweepRing.spawn(self, 5.0, Color(light(), 0.7), light().lerp(Color.WHITE, 0.5), 0.5)
	_part("Wraps").hide()
	_part("Coins").hide()
	var chest := bone_at(&"Chest").origin + _ahead() * 0.12
	for i in 5:
		var way := _ahead().rotated(Vector3.UP, deg_to_rad(-70.0 + 35.0 * i + randf_range(-12.0, 12.0)))
		LinenBand.tear(self, chest, way * randf_range(4.5, 7.0) + Vector3.UP * randf_range(1.6, 3.4))
	for side: float in [-1.0, 1.0]:
		_drop_coin(bone_at(&"Head").origin + _ahead() * 0.16 + _flat(global_basis.x) * side * 0.04, side)
	_flare(&"body", FLASH, EYES_FURY, 1.6)
	_motes(22, 2.8)
	_fire = 2.2
	_fire_rest = 0.9


## Una moneta d'argento: rimbalza sulla pietra e resta lì.
func _drop_coin(at: Vector3, side: float) -> void:
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color(0.78, 0.79, 0.82)
	silver.metallic = 0.4
	silver.roughness = 0.35
	var disc := CylinderMesh.new()
	disc.top_radius = 0.034
	disc.bottom_radius = 0.034
	disc.height = 0.008
	disc.radial_segments = 10
	disc.rings = 0
	disc.material = silver
	var coin := MeshInstance3D.new()
	coin.mesh = disc
	Shard.fling(get_parent(), coin, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at), _ahead() * 1.2 + _flat(global_basis.x) * side * 0.6, 1.4, global_position.y)
	sound(SILVER, self, 1.15 + 0.1 * side, -4.0, 0.72 + 0.09 * side)
	coin.free()


## Tornato al suo posto a vita piena si riavvolge. Quando cade suona anche quello che cade con lui.
func _set_state(value: State) -> void:
	super(value)
	if value == State.DEAD:
		sound(CRUMBLE if embers else DROP, self)
	if value == State.IDLE:
		_part("Wraps").show()
		_part("Coins").show()
		_lit.body.emission_energy_multiplier = EYES
		_fire_rest = HELD_FIRE


# --- la benda che lo tira via, la corsa ---------------------------------------------------------------------------------------------------

func step_pose(way: Vector3, seconds: float) -> void:
	var clip := &"drag_l" if way.dot(global_basis.x) > 0.0 else &"drag_r"
	_restart(StringName("e_" + clip) if embers else clip, 0.05)
	_anim.seek(LEAVES)
	_anim.speed_scale = (LANDS_AT - LEAVES) / seconds
	_anim.queue(clip_idle)
	LinenBand.haul(self, &"LeftHand", on_ground(global_position + way * (_moves.current.reach + HOOK)) + Vector3.UP * 0.04, seconds)
	_dust_at(global_position, 7, -way * 1.8)


func dash_pose(at_speed: float) -> void:
	super(at_speed)
	_fire = 2.0
	_trail_in = 0.0


func end_dash() -> void:
	if _moves.current.shape == EnemyMoveData.Shape.STEP:      # la clip va avanti da sé
		velocity = Vector3.ZERO
		_anim.speed_scale = 1.0
		_dust_at(global_position, 8, Vector3.ZERO)
		return
	super()
	_push = _ahead() * SKIDS
	_anim.play(&"e_skid", 0.08)
	_anim.queue(clip_idle)
	_dust_at(global_position + _ahead() * 0.6, 14, _ahead() * 1.8)
	Burst.spawn(get_parent(), global_position + _ahead() * 0.9 + Vector3.UP * 0.1, {count = 18, color = Color(1.0, 0.6, 0.2), size = 0.05, speed = 3.6, seconds = 0.6, fall = -5.0, radius = 0.3, lift = 0.9, glow = true})


## Corre a braccia tese: la strada dietro di lui prende fuoco un attimo.
func _blaze_behind(delta: float) -> void:
	_trail_in -= delta
	if _trail_in > 0.0:
		return
	_trail_in = 0.13
	var fire := FIRE.instantiate() as Blaze
	fire.position = (get_parent() as Node3D).to_local(global_position - _ahead() * 0.3)
	get_parent().add_child(fire)
	fire.spread(_ahead(), 0.6, 360.0, 0.05)


# --- dalla bara ---------------------------------------------------------------------------------------------------------------------------

func idle_clip() -> Animation:
	return _anim.get_animation(&"stand")


func bury() -> void:
	clip_idle = &"stand"
	if embers:
		_anim.play(&"stand", 0.0)
		_fire = 0.0
		_fire_rest = 0.0
	else:
		_lay_down({_part("Staff"): &"Rod"}, &"wake", 0.0)


func take_up_lasts() -> float:
	return _anim.get_animation(&"e_wake" if embers else &"wake").length


## Chi chiama tende la mano, e una benda gli porta la verga. Chi ha le braci stringe i pugni finché non si accendono.
func take_up() -> void:
	clip_idle = &"e_idle" if embers else &"idle"
	sound(IGNITE if embers else WAKE, self)
	_anim.play(&"e_wake" if embers else &"wake", 0.12)
	_anim.queue(clip_idle)
	if embers:
		await get_tree().create_timer(LIGHTS, false).timeout
		_fire = 2.4
		_fire_rest = HELD_FIRE
		_flare(&"body", FLASH, EYES, 1.4)
		for bone in HANDS:
			Burst.spawn(get_parent(), bone_at(bone).origin, {count = 16, color = Color(1.0, 0.6, 0.2), size = 0.05, speed = 2.8, seconds = 0.7, fall = -2.0, radius = 0.06, lift = 1.2, glow = true})
		shake(0.3)
		await get_tree().create_timer(take_up_lasts() - LIGHTS, false).timeout
		return
	await get_tree().create_timer(CALLS, false).timeout
	_clear_laid()
	_part("Staff").show()
	LinenBand.fetch(self, &"RightHand", &"Rod", CATCHES - CALLS)
	await get_tree().create_timer(PLANTS - CALLS, false).timeout
	_ring_out(3.0, 0.6)
	await get_tree().create_timer(take_up_lasts() - PLANTS, false).timeout
