extends Node3D
## Rottura di un nodo risorsa all'ultimo colpo (shatter_fx_*.tscn): `count` pezzi saltano via, quasi tutti lontano da chi
## colpisce (-z locale, ResourceNode lo orienta), rimbalzano, poi sprofondano e la scena si toglie da sola.
## Solo tween, niente fisica (come la caduta del pino in resource_node.gd).

@export var piece: PackedScene                      ## modello di un pezzo (il sasso a terra)
@export var count := 6
@export var scale_range := Vector2(1.0, 2.0)
@export var distance_range := Vector2(0.9, 1.6)     ## dove atterrano, dal centro (fuori dal moncone)
@export var start_height := 0.6
@export var sound: AudioStream                       ## sassi che cadono e si fermano (bus SFX; null = niente)
@export var sound_volume_db := -8.0                 ## sotto il colpo del piccone
@export var sound_delay := 0.0                       ## il suono è già montato sui tempi dei pezzi: scroscio a 0 s, sassi che atterrano da 0,4 s


func _ready() -> void:
	Flurry.puff(global_position + Vector3.UP * 0.4, 26, {color = Color(0.56, 0.54, 0.5, 0.5), spread = Vector3(0.6, 0.3, 0.6), speed = 1.7, lift = 0.4, size = 0.5,
			life = 1.0, fall = 0.7, drag = 2.2, bits = 0.3})
	if sound:
		var snd := AudioStreamPlayer3D.new()
		snd.stream = sound
		snd.bus = &"SFX"
		snd.volume_db = sound_volume_db
		snd.unit_size = 6.0
		add_child(snd)
		get_tree().create_timer(sound_delay).timeout.connect(snd.play)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var longest := 0.0
	for i in count:
		var p := piece.instantiate() as Node3D
		add_child(p)
		var ang := rng.randf_range(-1.2, 1.2) if i < count - 2 else rng.randf_range(-PI, PI)  # gli ultimi due ovunque
		var dir := Vector3(sin(ang), 0.0, -cos(ang))
		var start := dir * 0.3 + Vector3.UP * start_height * rng.randf_range(0.6, 1.0)
		var end := dir * rng.randf_range(distance_range.x, distance_range.y)
		var peak := rng.randf_range(0.3, 0.6)
		var fly := rng.randf_range(0.4, 0.55)
		var rot0 := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		var spin := Vector3(rng.randf_range(-8, 8), rng.randf_range(-8, 8), rng.randf_range(-8, 8))
		p.scale = Vector3.ONE * rng.randf_range(scale_range.x, scale_range.y)
		p.position = start
		p.rotation = rot0
		var rest := rng.randf_range(0.6, 1.0)
		var tw := create_tween()
		tw.tween_method(func(t: float) -> void:
			p.position = start.lerp(end, t) + Vector3.UP * peak * 4.0 * t * (1.0 - t)
			p.rotation = rot0 + spin * t * fly, 0.0, 1.0, fly)
		tw.tween_property(p, "position:y", 0.06, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "position:y", 0.0, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_interval(rest)
		tw.tween_property(p, "position:y", -0.3, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		longest = maxf(longest, fly + 0.2 + rest + 0.8)
	if sound:
		longest = maxf(longest, sound_delay + sound.get_length())
	await get_tree().create_timer(longest + 0.1).timeout
	queue_free()
