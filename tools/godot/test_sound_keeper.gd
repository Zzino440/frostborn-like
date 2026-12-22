extends SceneTree
## Prova headless di SoundKeeper (docs/optimization.md → «Crash del filo dell'audio»): i suoni nel mondo partono subito, finiscono
## (`finished`), si ripetono, seguono chi si sposta e intanto scambiano i volumi molto meno spesso; la musica a volume fermo mai.
## timeout 60 Godot_Game_Engine_4.7.2_console.exe --headless --path . --max-fps 60 --script tools/godot/test_sound_keeper.gd
## A velocità vera, senza --fixed-fps: l'audio conta i secondi veri. Deve dare `SOUND KEEPER ok`.

var _fails := 0
var _world: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Engine.max_fps = 60
	_world = Node3D.new()
	root.add_child(_world)
	var camera := Camera3D.new()
	_world.add_child(camera)
	camera.position = Vector3(0, 8, 8)
	await _frames(3)

	var ends := [0]
	var shot := _player(_wave(0.4, false))
	shot.finished.connect(func() -> void: ends[0] += 1)
	var start := Time.get_ticks_msec()
	shot.play()
	await _frames(3)
	_check(shot.playing and shot.get_playback_position() >= 0.0 and shot.has_stream_playback(), "un colpo parte subito")
	var on := 0
	for i in 18:
		await physics_frame
		on += int(shot.is_physics_processing_internal())
	_check(on <= 5, "mentre suona si aggiorna %d volte in 18 passi" % on)
	while ends[0] == 0 and Time.get_ticks_msec() - start < 2000:
		await physics_frame
	_check(ends[0] == 1 and not shot.playing, "e quando finisce lo dice, una volta (%.2f s, dura 0,40)" % ((Time.get_ticks_msec() - start) / 1000.0))
	shot.play()
	await _frames(40)
	shot.play()                            # di nuovo, a metà
	await _frames(3)
	_check(shot.playing, "si può far ripartire")
	await _seconds(1.0)
	_check(ends[0] >= 2 and not shot.playing, "e finisce ancora")

	var used := _player(_wave(0.2, false))   # usa e getta, come i colpi del gioco
	used.finished.connect(used.queue_free)
	used.play()
	await _seconds(1.0)
	_check(not is_instance_valid(used), "un suono usa e getta si toglie da sé")

	var fire := _player(_wave(0.5, true))
	fire.autoplay = true
	fire.play()
	await _seconds(1.5)
	_check(fire.playing, "un suono in ciclo continua")
	on = 0
	for i in 60:
		await physics_frame
		on += int(fire.is_physics_processing_internal())
	_check(on >= 8 and on <= 24, "e in un secondo si aggiorna %d volte, non 60" % on)
	_world.remove_child(fire)
	_world.add_child(fire)
	await _frames(20)
	_check(fire.playing, "tolto e rimesso in scena suona ancora")
	fire.stop()
	await _frames(20)
	_check(not fire.playing, "fermato si ferma")

	var keeper: GDScript = load("res://game/systems/audio/sound_keeper.gd")
	var flat := AudioStreamPlayer.new()
	root.add_child(flat)
	flat.volume_db = -20.0
	var writes := 0
	var was := flat.volume_db
	for i in 600:                          # 10 s di sfumata, da -20 a -17 dB
		keeper.slide(-20.0 + 3.0 * (i + 1) / 600.0, flat, -17.0)
		writes += int(flat.volume_db != was)
		was = flat.volume_db
	_check(is_equal_approx(flat.volume_db, -17.0) and writes <= 31, "una sfumata lenta arriva giusta con %d scritture invece di 600" % writes)
	keeper.slide(-INF, flat)
	_check(flat.volume_db == -80.0, "e il silenzio è silenzio")
	print("SOUND KEEPER ok" if _fails == 0 else "SOUND KEEPER %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _player(stream: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	_world.add_child(p)
	return p


func _wave(seconds: float, loop: bool) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 44100
	var data := PackedByteArray()
	data.resize(int(44100 * seconds) * 2)
	wave.data = data
	if loop:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = data.size() / 2
	return wave


func _seconds(time: float) -> void:
	await create_timer(time, true, false, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
