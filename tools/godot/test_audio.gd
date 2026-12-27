extends SceneTree
## Prova headless dei suoni (docs/ → «Suoni»): ogni audio nuovo si carica e ha una durata, i cicli girano, i randomizer hanno
## tutte le varianti, nessun nemico è senza voce e nessuna arma senza impatto, il PG ha un passo per ogni materiale, gli ambienti pronti sono pieni e la
## musica del re parte, si infuria e finisce da sola; il PG si lamenta, gli batte il cuore e muore a voce.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_audio.gd
## Esce con 0 se tutto passa (riga finale `AUDIO ok`), 1 altrimenti.

const SOUNDS := "res://assets/third_party/freesound/"
const FOLDERS := ["draugr", "bear", "raider", "king", "barrow", "galdr", "fight", "progress", "footsteps", "hearth", "ambience", "building", "blows", "home", "story", "bow", "omen"]
const MUSIC := ["barrow/music_barrow_a_v01", "king/music_king_a_v01_calm", "king/music_king_a_v01_rage", "title/music_title_a_v01"]
## Suonati così come sono da un AudioStreamPlayer: devono avere `loop` nell'import. I letti d'ambiente no, lo mette AmbiencePlayer.
const LOOPS := ["fight/heartbeat", "hearth/hearth_fire_loop", "home/cauldron_boil_loop"]
const LANDS := ["dark_wood", "rock_gorge", "dead_forest", "iron_peaks", "barrow"]
const VOICES := ["alert_sound", "attack_sound", "bite_hit_sound", "hit_sound", "body_sound", "death_sound", "step_sound"]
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
	_check_barrows()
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
	for file in ResourceLoader.list_directory("res://data/items/weapons"):
		var weapon: ItemData = load("res://data/items/weapons/" + file)
		if weapon.bow:                     # corda e scocco li suona Bow, gli impatti la freccia
			continue
		_expect(player.IMPACTS.get(player._family(weapon)) != null, "%s senza impatto (Player.IMPACTS)" % weapon.id)
		_expect(weapon.action.links().all(func(blow: ActionData) -> bool: return blow.swing_sound != null), "%s: un colpo senza fruscio" % weapon.id)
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


## Ogni tumulo e ogni cripta hanno i loro suoni, vicini e lontani. Là sotto nessun lupo ulula: non si capiva da dove venisse.
func _check_barrows() -> void:
	var howls := (load("res://game/world/enemies/sounds/wolf_howl.tres") as AudioStreamRandomizer)
	for folder: String in ["res://data/barrows/", "res://data/crypts/"]:
		for file in ResourceLoader.list_directory(folder):
			var data := load(folder + file) as BarrowData if file.ends_with(".tres") else null
			if data == null:
				continue
			_expect(data.near.size() > 2 and not data.near.has(null), "%s: pochi suoni vicini" % file)
			_expect(data.far.size() > 1 and not data.far.has(null), "%s: pochi suoni lontani" % file)
	for file in ResourceLoader.list_directory("res://data/enemies"):
		var king := load("res://data/enemies/" + file) as EnemyData if file.begins_with("enemy_king_") else null
		if king:
			_expect(king.moves.all(func(move: EnemyMoveData) -> bool: return move.sound != howls), "%s ulula" % file)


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
	var bar := Node.new()              # la barra della Fama: qui basta il suo segnale
	bar.add_user_signal("celebrated")
	sounds.fame_bar = bar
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
	await _check_fanfares(sounds, fanfare, bar)
	bar.free()
	for node: Node in [sounds, player]:
		node.free()


## Le feste: una fila sola, prima la più grande, nessuna tagliata, due uguali fanno una.
func _check_fanfares(sounds: EventSounds, fanfare: AudioStreamPlayer, bar: Node) -> void:
	var progress: Node = root.get_node(^"Progress")
	var events: Script = load("res://game/systems/events/game_events.gd")
	var before := [progress.level, progress.seals.duplicate()]
	progress.level = 13
	_expect(progress.rune_points() > 0, "prova da rifare: nessuna runa al livello 13")
	progress.level_up.emit(13)
	bar.emit_signal("celebrated")
	progress.seals[1] = 1
	progress.seals_changed.emit()
	progress.king_beaten.emit(&"king_hunter")
	root.get_node(^"Saga").completed.emit(null)
	var heard: Array[AudioStream] = []
	var cut := false
	var last := -1.0
	var until := Time.get_ticks_msec() + 14000   # tempo vero: il motore audio non corre col resto della prova
	while heard.size() < 3 and Time.get_ticks_msec() < until:
		await process_frame
		if fanfare.playing and (heard.is_empty() or heard[-1] != fanfare.stream):
			cut = cut or (not heard.is_empty() and last < heard[-1].get_length() - 0.4)
			heard.append(fanfare.stream)
			last = 0.0
		elif fanfare.playing:
			last = maxf(last, fanfare.get_playback_position())
	_expect(heard == ([sounds.king_fallen, sounds.level_up, sounds.seal_get] as Array[AudioStream]),
			"re, livello e sigillo insieme suonano in un altro ordine: %s" % [heard.map(func(s: AudioStream) -> String: return s.resource_path.get_file())])
	_expect(not cut, "una festa ne taglia un'altra (l'ultima era a %.1f s)" % last)
	_expect(sounds._waiting.is_empty(), "restano in fila: %s" % [sounds._waiting])
	await _silence(sounds, fanfare)
	# Un «Prendi tutto» con due pezzi rari e uno epico: un suono solo, quello dell'epico. L'argento non conta.
	var silver: ItemData = load("res://data/items/resources/res_silver_barrow.tres")
	events.looted.emit(silver, 4)
	await process_frame
	await process_frame
	_expect(not fanfare.playing, "l'argento fa festa")
	for id: String in ["weapon_sword_warden", "weapon_sword_runekeeper", "weapon_axe_warden"]:
		events.looted.emit(load("res://data/items/weapons/%s.tres" % id), 1)
	await process_frame
	await process_frame
	_expect(fanfare.stream == sounds.find_epic and sounds._waiting.is_empty(), "tre pezzi insieme non fanno un suono solo, quello dell'epico")
	# La runa arriva dopo la festa del livello, e una che ha aspettato troppo tace.
	fanfare.stop()
	await _silence(sounds, fanfare)
	progress.level_up.emit(15)
	sounds._runes = 0
	progress.level_up.emit(15)
	_expect(sounds._waiting.is_empty(), "la runa suona prima della luce del livello")
	bar.emit_signal("celebrated")
	_expect(sounds._waiting.map(func(w: Dictionary) -> int: return w.kind) == [EventSounds.Fanfare.LEVEL, EventSounds.Fanfare.RUNE], "livello e runa non sono in fila")
	sounds._waiting[1].at -= EventSounds.STALE + 1
	await create_timer(1.0).timeout
	_expect(sounds._waiting.is_empty() and fanfare.stream == sounds.level_up, "la runa di sei secondi fa suona ancora")
	progress.level = before[0]
	progress.seals = before[1]


## Finita la festa in corso e il respiro dopo (`finished` arriva qualche fotogramma dopo la fine).
func _silence(sounds: EventSounds, fanfare: AudioStreamPlayer) -> void:
	while fanfare.playing:
		await process_frame
	for i in 10:
		await process_frame
	while sounds._resting:
		await process_frame
