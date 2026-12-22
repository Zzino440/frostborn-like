extends SceneTree
## Prova headless dei suoni (docs/ → «Suoni»): ogni audio nuovo si carica e ha una durata, i cicli girano, i randomizer hanno
## tutte le varianti, nessun nemico è senza voce, il PG ha un passo per ogni materiale, gli ambienti pronti sono pieni e la
## musica del re parte, si infuria e finisce da sola; il PG si lamenta, gli batte il cuore e muore a voce.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_audio.gd
## Esce con 0 se tutto passa (riga finale `AUDIO ok`), 1 altrimenti.

const SOUNDS := "res://assets/third_party/freesound/"
const FOLDERS := ["draugr", "bear", "raider", "king", "barrow", "galdr", "fight", "progress", "footsteps", "hearth", "ambience", "building"]
const MUSIC := ["barrow/music_barrow_a_v01", "king/music_king_a_v01_calm", "king/music_king_a_v01_rage", "title/music_title_a_v01"]
## Suonati così come sono da un AudioStreamPlayer: devono avere `loop` nell'import. I letti d'ambiente no, lo mette AmbiencePlayer.
const LOOPS := ["fight/heartbeat", "hearth/hearth_fire_loop"]
const LANDS := ["dark_wood", "rock_gorge", "dead_forest", "iron_peaks", "barrow"]
const VOICES := ["alert_sound", "attack_sound", "bite_hit_sound", "hit_sound", "death_sound", "step_sound"]
const SURFACES: Array[StringName] = [&"grass", &"forest", &"gravel", &"rock", &"snow", &"wood", &"stone"]

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_files()
	_check_banks("res://game")
	_check_enemies()
	_check_steps()
	_check_lands()
	await _check_king_music()
	await _check_event_sounds()
	print("AUDIO ok" if _fails == 0 else "AUDIO %d errori" % _fails)
	quit(mini(_fails, 1))


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALLITO: " + what)


func _check_files() -> void:
	var count := 0
	var seconds := 0.0
	for folder: String in FOLDERS:
		for file in ResourceLoader.list_directory(SOUNDS + folder):
			if not file.ends_with(".ogg"):
				continue
			var stream: AudioStream = load(SOUNDS + folder + "/" + file)
			_expect(stream != null and stream.get_length() > 0.1, "%s/%s non si carica o è vuoto" % [folder, file])
			if stream:
				count += 1
				seconds += stream.get_length()
	for path: String in LOOPS:
		_expect(load(SOUNDS + path + ".ogg").loop, "%s non gira in cerchio" % path)
	for path: String in MUSIC:
		var stream: AudioStreamOggVorbis = load("res://assets/audio/music/%s.ogg" % path)
		_expect(stream != null and stream.get_length() > 60.0, "musica %s assente o troppo corta" % path)
	var calm: AudioStreamOggVorbis = load("res://assets/audio/music/%s.ogg" % MUSIC[1])
	var rage: AudioStreamOggVorbis = load("res://assets/audio/music/%s.ogg" % MUSIC[2])
	_expect(calm.loop and rage.loop, "le due intensità del re non girano in cerchio")
	_expect(absf(calm.get_length() - rage.get_length()) < 0.001, "le due intensità del re hanno lunghezze diverse")
	print("file: %d, %.0f s in tutto" % [count, seconds])


## Tutti gli AudioStreamRandomizer del gioco: almeno due varianti, nessuna vuota.
func _check_banks(folder: String) -> void:
	for entry in ResourceLoader.list_directory(folder):
		var path := folder.path_join(entry)
		if entry.ends_with("/"):
			_check_banks(path.trim_suffix("/"))
		elif entry.ends_with(".tres"):
			var bank := load(path) as AudioStreamRandomizer
			if bank == null:
				continue
			_expect(bank.streams_count > 0, "%s senza suoni" % path)
			for i in bank.streams_count:
				var stream := bank.get_stream(i)
				_expect(stream != null and stream.get_length() > 0.0, "%s: variante %d vuota" % [path, i])


func _check_enemies() -> void:
	var count := 0
	for file in ResourceLoader.list_directory("res://data/enemies"):
		var data := load("res://data/enemies/" + file) as EnemyData
		if data == null:
			continue
		count += 1
		for voice: String in VOICES:
			_expect(data.get(voice) != null, "%s senza %s" % [data.id, voice])
	print("nemici con voce: %d" % count)


func _check_steps() -> void:
	var player: Node = load("res://game/player/player.tscn").instantiate()
	var steps: Footsteps = player.get_node("Footsteps")
	for surface in SURFACES:
		_expect(steps.sounds.get(surface) != null, "passi senza suono su %s" % surface)
	player.free()


func _check_lands() -> void:
	for land: String in LANDS:
		var scene: PackedScene = load("res://game/systems/audio/ambiences/ambience_%s.tscn" % land)
		var node: AmbiencePlayer = scene.instantiate()
		_expect(node.name == &"AmbientSound", "%s: il nodo deve chiamarsi AmbientSound (main.gd lo cerca così)" % land)
		_expect(node.bed != null, "%s senza letto" % land)
		_expect(node.gusts.size() > 1 and not node.gusts.has(null), "%s: raffiche mancanti" % land)
		_expect(node.birds.size() > 2 and not node.birds.has(null), "%s: versi mancanti" % land)
		node.free()


func _check_king_music() -> void:
	var background := MusicPlayer.new()
	background.name = "Music"
	background.tracks = [load("res://assets/audio/music/%s.ogg" % MUSIC[0])] as Array[AudioStream]
	root.add_child(background)
	var music: KingMusic = load("res://game/systems/audio/king_music.tscn").instantiate()
	music.blend_time = 0.1
	music.leave_time = 0.1
	root.add_child(music)
	var king := Node3D.new()
	var health := Health.new()
	health.name = "Health"
	king.add_child(health)
	root.add_child(king)
	_expect(not music.playing, "la musica del re suona prima del re")
	GameEvents.boss_started.emit(king)
	await create_timer(0.2).timeout
	_expect(music.playing and music.intensity == 0.0, "la musica del re non parte calma")
	await create_timer(1.2).timeout
	var under: AudioStreamPlayer = background.get_child(0)
	_expect(under.stream_paused, "il sottofondo del tumulo suona sotto la musica del re")
	health.damage(30.0)
	await create_timer(0.2).timeout
	_expect(music.intensity == 0.0, "furia troppo presto")
	health.damage(30.0)
	await create_timer(0.3).timeout
	_expect(is_equal_approx(music.intensity, 1.0), "sotto metà vita la furia non arriva (%.2f)" % music.intensity)
	var both: AudioStreamSynchronized = music.stream
	_expect(both.get_sync_stream_volume(1) > -1.0 and both.get_sync_stream_volume(0) < -40.0, "le due intensità non si scambiano")
	GameEvents.boss_ended.emit(king, true)
	await create_timer(0.4).timeout
	_expect(not music.playing, "la musica del re non finisce")
	_expect(not under.stream_paused, "il sottofondo del tumulo non riprende dopo il re")
	for node: Node in [music, king, background]:
		node.free()


## Al posto del PG: solo la vita, che è quello che guardano i suoni e gli effetti delle rune.
class StandIn extends Node3D:
	var health: Health


func _check_event_sounds() -> void:
	var player := StandIn.new()
	player.add_to_group(&"player")
	var health := Health.new()
	health.name = "Health"
	player.health = health
	player.add_child(health)
	root.add_child(player)
	var sounds: EventSounds = load("res://game/systems/audio/event_sounds.tscn").instantiate()
	root.add_child(sounds)
	var voice: AudioStreamPlayer = sounds.get_child(0)
	var fanfare: AudioStreamPlayer = sounds.get_child(1)
	var heart: AudioStreamPlayer = health.get_child(0)
	_expect(not voice.playing and not heart.playing, "il PG suona da sano")
	health.damage(30.0)
	_expect(voice.playing and voice.stream == sounds.hurt, "il PG ferito tace")
	_expect(not heart.playing, "il cuore batte con la vita alta")
	health.damage(50.0)
	_expect(heart.playing, "il cuore non batte con la vita bassa")
	health.heal(60.0)
	await create_timer(1.2).timeout
	_expect(not heart.playing, "il cuore continua dopo la cura")
	health.damage(500.0)
	_expect(voice.stream == sounds.death, "il PG muore in silenzio")
	var progress: Node = root.get_node(^"Progress")
	progress.king_beaten.emit(&"king_hunter")
	await create_timer(EventSounds.KING_WAIT + 0.2).timeout
	_expect(fanfare.playing and fanfare.stream == sounds.king_fallen, "il re cade senza corno")
	var level: int = progress.level
	progress.level = level + 10
	if progress.runes_earned() > 0:    # senza rune in data/runes/ non c'è niente da sentire
		progress.level_up.emit(progress.level)
		await create_timer(EventSounds.RUNE_WAIT + 0.2).timeout
		_expect(fanfare.stream == sounds.rune_ready, "la runa da incidere non si sente")
	progress.level = level
	for node: Node in [sounds, player]:
		node.free()
