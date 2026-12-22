class_name RaidMood
extends Node3D
## Quello che fa sentire l'assalto (Raid): i tamburi che salgono a ogni ondata, l'aria un filo più fredda, le fiaccole in mano a
## due di loro, il segno sulla minimappa da dove arrivano, i versi. La luce è quella di sempre: si scosta appena e torna indietro.

const TORCHES := 2                             ## accese insieme (una luce senza ombre ciascuna)
const TORCH := preload("res://game/systems/raid/raid_torch.tscn")
const MARK := preload("res://data/map_icons/map_icon_raid.tres")
const WAR_CRY := preload("res://game/world/enemies/sounds/war_horn.tres")
const LAUGH := preload("res://game/world/enemies/sounds/raider_effort.tres")
const STRUCK := preload("res://game/world/enemies/sounds/fire_burst.tres")
const WON := preload("res://assets/third_party/freesound/progress/hearth_raise.ogg")   ## il fuoco che riprende forza
const COLD_SUN := Color(0.72, 0.84, 1.0)       ## verso dove si sposta il sole…
const COLD_AIR := Color(0.44, 0.55, 0.7)       ## …e la luce ambiente
const COLD := 0.55                             ## di quanto
const DIMMER := 0.8                            ## forza del sole durante l'assalto
const DRUMS: PackedFloat32Array = [0.0, 0.15, 0.55, 1.0]   ## intensità dei tamburi: attesa e tre ondate

@export var music: KingMusic

var _torches: Array[Node3D] = []
var _marks: Array[MapMarker] = []
var _day := {}                                 ## luce della base com'era
var _tween: Tween


func begin(from: Array[StringName]) -> void:
	show_sides(from)
	music.begin()
	_cool(true)


## Segni sul bordo della minimappa, uno per lato da cui sbucano.
func show_sides(_from: Array[StringName]) -> void:
	_clear_marks()
	for at in (get_parent() as Raid).entrances():
		var mark := MapMarker.new()
		mark.icon = MARK
		add_child(mark)
		mark.global_position = at
		_marks.append(mark)


func wave(number: int) -> void:
	music.blend_to(DRUMS[number])
	for mark in _marks:
		_play(WAR_CRY, mark.global_position, 2.0, 0.82 if number == Raid.WAVES else 0.95)


## Fiaccola nella mano sinistra di chi ha uno scheletro umano, finché ce n'è una libera.
func maybe_torch(enemy: Enemy) -> void:
	_torches = _torches.filter(func(torch: Variant) -> bool: return is_instance_valid(torch))
	if _torches.size() >= TORCHES or not enemy.data.biped or enemy.data.keep.y > 0.0 or enemy.data.guard > 0.0:
		return
	var bones := enemy.get_node(^"Model").find_children("*", "Skeleton3D", true, false)
	if bones.is_empty() or bones[0].find_bone("LeftHand") < 0:
		return
	var hand := BoneAttachment3D.new()
	hand.bone_name = "LeftHand"
	bones[0].add_child(hand)
	var torch := TORCH.instantiate() as Node3D
	hand.add_child(torch)
	torch.basis = torch.basis.scaled(Vector3.ONE / maxf(hand.global_basis.get_scale().y, 0.001))
	_torches.append(torch)
	enemy.health.died.connect(func() -> void:
		if is_instance_valid(torch):
			torch.go_out())


func hearth_struck(at: Vector3) -> void:
	_play(STRUCK, at, -4.0, 0.9)
	var player := get_tree().get_first_node_in_group(&"player")
	if player and player.global_position.distance_to(at) < 14.0:
		player.nudge_camera(at - player.global_position, 0.35)


func won() -> void:
	calm()
	_play(WON, (get_parent() as Raid).plot.hearth.global_position, -9.0, 1.0)


## Risata: quattro colpi di voce che scendono, da chi è rimasto.
func lost(at: Vector3) -> void:
	calm()
	for i in 5:
		get_tree().create_timer(0.35 + 0.2 * i, false).timeout.connect(_play.bind(LAUGH, at, 1.0, 0.84 - 0.05 * i))


func calm() -> void:
	music.finish()
	_clear_marks()
	_cool(false)


func _clear_marks() -> void:
	for mark in _marks:
		mark.queue_free()
	_marks.clear()


func _cool(on: bool) -> void:
	var ambience := get_tree().get_first_node_in_group(&"ambience")
	if not ambience:
		return
	var sun: DirectionalLight3D = ambience.get_node(^"Sun")
	var air: Environment = ambience.get_node(^"WorldEnvironment").environment
	if on and _day.is_empty():
		_day = {sun = sun.light_color, energy = sun.light_energy, air = air.ambient_light_color}
	if _day.is_empty():
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	var time := 4.0 if on else 3.0
	_tween.tween_property(sun, ^"light_color", _day.sun.lerp(COLD_SUN, COLD) if on else _day.sun, time)
	_tween.tween_property(sun, ^"light_energy", _day.energy * DIMMER if on else _day.energy, time)
	_tween.tween_property(air, ^"ambient_light_color", _day.air.lerp(COLD_AIR, COLD) if on else _day.air, time)


func _play(stream: AudioStream, at: Vector3, volume_db: float, pitch: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = 12.0
	p.max_distance = 80.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = at + Vector3.UP
	p.play()
