class_name BarrowForgeHall
extends BarrowHall
## La sala di Ketill il Fabbro (docs/dungeon.md → «La sala del Fabbro»): la sua officina più grande. Niente bracieri: ai piedi del muro
## gira una gola vuota, al posto dei pilastri stanno quattro forni a torre, sul pavimento c'è lo stampo di una spada lunga quattro metri.
## Al primo colpo di maglio due teste di bestia versano il metallo, che corre lungo i muri e chiude la sala alle spalle di chi è entrato;
## intanto prendono i forni, si riempie lo stampo e il re si alza. Caduto lui, il metallo si raffredda.

const MOULD := preload("res://assets/environment/barrow/barrow_ring_smith_v01.png")
const SHORE := RADIUS - 1.05           ## dal centro alla riva della gola
const LEVEL := 0.03                    ## altezza del metallo: sta sopra le lastre, lo tiene l'orlo di pietra
const TURN := TAU / SIDES
const SPOUT := PI - 2.0 * TURN         ## dove versano le teste (radianti da sud)
const SPILL := 1.9                     ## metri dalla bocca alla gola
const SPEED := 5.5                     ## m/s della colata
const FLOW := 0.35                     ## m/s della corrente
const LAMPS: Array[float] = [154.0, 120.0, 84.0, 48.0, 16.0]       ## gradi da sud: dove il metallo fa luce
const TOWERS: Array[float] = [135.0, 225.0, 45.0, 315.0]

var _warm: Array[Array] = []           ## [metri dalla bocca, fuoco, forza], dal primo che prende
var _sparks: Array[Array] = []         ## [bagliore o scintilla in `air`, forza]
var _hum := AudioStreamPlayer3D.new()


func _wall_name(angle: float) -> String:
	var piece := super(angle)
	return "forge_door" if piece == "king_headwall" else "forge_spout" if absf(absf(wrapf(angle, -PI, PI)) - SPOUT) < 0.01 else "wall_%d" % _rng.randi_range(0, 2) if piece == "niche" else piece


## Il muro come nelle altre sale, e ai suoi piedi la gola: l'orlo che la tiene, e nessuno che ci cammini.
func _side(angle: float, door: bool) -> void:
	super(angle, door)
	if door:
		add_piece("forge_gate", CENTER + Vector3(0.0, 0.0, -RADIUS))
		return
	add_piece("bank_%d" % _rng.randi_range(0, 2), CENTER + Vector3(sin(angle), 0.0, cos(angle)) * SHORE, rad_to_deg(angle), false, 0.9)
	_fence(angle, SHORE - 0.35, Vector3(1.84, 0.9, RADIUS - SHORE + 0.4))


func _furnish_hall() -> void:
	for side: float in [-1.0, 1.0]:
		_ring(side)
		_spout(side)
	for i in TOWERS.size():
		_tower(CENTER + Vector3(sin(deg_to_rad(TOWERS[i])), 0.0, cos(deg_to_rad(TOWERS[i]))) * 4.9, 1.7 + 0.35 * i)
	for side: float in [-1.0, 1.0]:       # i magli del re, incrociati dietro la sua testa
		add_piece("great_hammer", COFFIN + Vector3(0.78 * side, 0.0, -2.28 - 0.09 * side), 0.0 if side < 0.0 else 180.0)
		_block(COFFIN + Vector3(0.78 * side, 0.0, -2.3), Vector3(1.15, 1.2, 0.8))
	_tomb(MOULD)
	_circle.set_instance_shader_parameter(&"fill", 0.0)
	melt.set_instance_shader_parameter(&"flood", 0.0)
	_warm.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_hum.stream = BarrowKit.EMBERS
	_hum.bus = &"SFX"
	_hum.unit_size = 9.0
	_hum.volume_db = -40.0
	add_child(_hum)
	_hum.position = CENTER


## Metri dalla bocca a questo punto della gola (radianti da sud).
func _along(angle: float) -> float:
	return SPILL + absf(angle - SPOUT) * (SHORE + RADIUS) * 0.5


## Mezzo giro di metallo, da una soglia all'altra. `side` = 1 a est.
func _ring(side: float) -> void:
	var steps := 39
	var before: Array[int] = []
	for i in steps + 1:
		var angle := TURN * 0.5 + (PI - TURN) * i / steps
		var out := Vector3(sin(angle) * side, 0.0, cos(angle))
		var way := Vector2(cos(angle) * side, -sin(angle)) * signf(angle - SPOUT) * FLOW
		var row: Array[int] = []
		for bit: Array in [[SHORE - 0.1, 0.95], [SHORE + 0.22, 0.4], [SHORE + 0.52, 0.0], [RADIUS - 0.24, 0.4], [RADIUS + 0.1, 1.0]]:
			row.append(melt.dot(CENTER + out * bit[0] + Vector3.UP * LEVEL, 1.0 if i in [0, steps] else bit[1], _along(angle), way, 0.8))
		for k in 4 if i else 0:
			if side > 0.0:
				melt.face(before[k], row[k], row[k + 1], before[k + 1])
			else:
				melt.face(before[k], before[k + 1], row[k + 1], row[k])
		before = row
	for angle: float in [TURN * 0.5, PI - TURN * 0.5]:        # chiusa in cima e in fondo, dove si passa
		for far: float in [SHORE + 0.18, RADIUS - 0.28]:
			add_piece("bank_post", CENTER + Vector3((sin(angle) * far + 0.24) * side, 0.0, cos(angle) * far), 5.0 * side)
	for degrees in LAMPS:
		var angle := deg_to_rad(degrees)
		_warm.append([_along(angle), add_heat(CENTER + Vector3(sin(angle) * side, 0.0, cos(angle)) * (SHORE + 0.5) + Vector3.UP * 0.3), 1.5])
	for i in 9:
		var angle := randf_range(0.2, PI - 0.2)
		_sparks.append([air.put(BarrowAir.Kind.EMBER, CENTER + Vector3(sin(angle) * side, 0.0, cos(angle)) * (SHORE + 0.5) + Vector3.UP * 0.1, Vector2.ONE * randf_range(0.025, 0.045), BarrowKit.fire, 0.0, 0.7), 1.4])
	for degrees: float in [138.0, 100.0]:       # catene che pendono sul chiaro
		var angle := deg_to_rad(degrees)
		add_piece("chain_hook", CENTER + Vector3(sin(angle) * side, 0.0, cos(angle)) * (SHORE + 0.4) + Vector3.UP * randf_range(-0.4, 0.4), randf_range(0.0, 360.0))


## Una testa che versa: il metallo passa fra le zanne, piega sulla mascella e cade nella gola.
func _spout(side: float) -> void:
	var out := Vector3(sin(SPOUT) * side, 0.0, cos(SPOUT))
	var right := Vector3.UP.cross(-out)
	var foot := CENTER + out * RADIUS
	var pin := Vector2(foot.x, foot.z)
	var along := 0.0
	var last := Vector2(1.3, -0.1)
	var before: Array[int] = []
	for bit: Array in [[Vector2(1.3, -0.1), 0.2], [Vector2(1.31, 0.36), 0.2], [Vector2(1.28, 0.52), 0.19], [Vector2(1.17, 0.62), 0.16], [Vector2(0.92, 0.69), 0.14],
			[Vector2(0.5, 0.74), 0.13], [Vector2(LEVEL, 0.77), 0.2]]:
		along += last.distance_to(bit[0])
		last = bit[0]
		var row: Array[int] = []
		for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			row.append(melt.dot(foot + right * bit[1] * k - out * last.y + Vector3.UP * last.x, absf(k) * 0.5, along, Vector2.ZERO, 0.95, 1.0, false, pin))
		for k in 4 if before else 0:
			melt.face(before[k], before[k + 1], row[k + 1], row[k])
		before = row
	var splash := foot - out * 0.77 + Vector3.UP * (LEVEL + 0.04)
	_sparks.append([air.put(BarrowAir.Kind.GLOW, splash, Vector2(1.9, 1.5), BarrowKit.fire, 0.0), 0.55])
	for i in 8:
		_sparks.append([air.put(BarrowAir.Kind.EMBER, splash, Vector2.ONE * randf_range(0.03, 0.05), BarrowKit.fire, 0.0, 0.6), 1.4])


## Un forno a torre, che prende dopo `late` secondi: arde nella bocca, fra le pietre della gola e in cima.
func _tower(foot: Vector3, late: float) -> void:
	add_piece("pillar_forge", foot)
	add_piece("pillar_hoops", foot, 0.0, true)
	_block(foot, Vector3(1.05, 3.0, 1.05))
	var there := late * SPEED
	melt.plate(PackedVector3Array([foot + Vector3(-0.18, 0.29, -0.1), foot + Vector3(0.18, 0.29, -0.1), foot + Vector3(0.18, 0.27, 0.56), foot + Vector3(-0.18, 0.27, 0.56)]), there, 0.8)
	melt.plate(PackedVector3Array([foot + Vector3(-0.1, 2.05, 0.3), foot + Vector3(0.1, 2.05, 0.3), foot + Vector3(0.1, 1.3, 0.3), foot + Vector3(-0.1, 1.3, 0.3)]), there + 1.0, 0.85)
	var rim := PackedVector3Array()
	for k in 8:
		rim.append(foot + Vector3(sin(TAU * k / 8.0) * -0.24, 2.44, cos(TAU * k / 8.0) * 0.24))
	melt.plate(rim, there + 1.6, 0.9)
	add_torch(foot + Vector3.UP * 2.52, 0.0, Vector2(0.80, 0.78), BarrowKit.fire, 0.0, BarrowAir.STAYS, BarrowAir.Kind.PYRE)
	torches[-1] = foot + Vector3(0.0, 0.7, 0.95)       # la luce viene dalla bocca: in cima la fermerebbe la torre
	_warm.append([there, torches.size() - 1, 1.5])


# --- risveglio e fine ---------------------------------------------------------------------------------------------------------------------

func _light_up() -> void:
	create_tween().tween_method(BarrowRift.dim, GLOOM, 1.0, 3.2)
	BarrowKit.blow(self, to_global(CENTER), 0.6)
	await _wait(0.5)
	BarrowKit.blow(self, to_global(CENTER), 0.9)
	BarrowKit.sound(self, BarrowKit.BLAZE, to_global(COFFIN), 2.0, 0.6)
	_hum.play()
	create_tween().tween_property(_hum, ^"volume_db", -7.0, 2.0)
	for spark in _sparks:
		air.set_level(spark[0], spark[1])
	var end := _along(TURN * 0.5) + 1.0
	var pour := create_tween()
	pour.tween_method(_flood, 0.0, end, end / SPEED)
	pour.tween_callback(melt.set_instance_shader_parameter.bind(&"flood", 1000.0))
	await _wait(2.4)
	BarrowKit.glow(_circle, 0.9, 0.1)
	create_tween().tween_method(func(v: float) -> void: _circle.set_instance_shader_parameter(&"fill", v), 0.0, 1.2, 1.5)
	await _wait(0.6)
	get_tree().create_timer(2.5, false).timeout.connect(func() -> void: BarrowKit.glow(_circle, 0.32, 4.0))        # si fredda: ci si combatte sopra, i segnali dei colpi devono staccare


func _flood(front: float) -> void:
	melt.set_instance_shader_parameter(&"flood", front)
	while _warm and front > _warm[0][0]:
		var next: Array = _warm.pop_front()
		light_flame(next[1], next[2])


## La fucina muore con chi la teneva accesa: resta la brace.
func _on_king_died() -> void:
	super()
	create_tween().tween_property(_hum, ^"volume_db", -30.0, 5.0)
	create_tween().tween_method(func(v: float) -> void: melt.set_instance_shader_parameter(&"heat", v), 1.0, 0.55, 5.0)
