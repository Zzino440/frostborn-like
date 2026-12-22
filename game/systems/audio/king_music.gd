class_name KingMusic
extends AudioStreamPlayer
## Musica dello scontro col re (docs/dungeon.md): comincia da sola con `GameEvents.boss_started` e finisce con `boss_ended`.
## Dentro ci sono due intensità suonate insieme (AudioStreamSynchronized: 0 = calma, 1 = furia), stesso tempo e stessa
## lunghezza: si passa dall'una all'altra sfumando, senza perdere il passo. La furia sale quando al re resta `rage_below`
## della vita. La mappa del tumulo istanzia king_music.tscn e basta; mentre suona, il suo sottofondo (MusicPlayer) tace.

@export_range(0.0, 1.0) var rage_below := 0.5   ## frazione di vita del re sotto cui parte la furia
@export var blend_time := 1.6                   ## secondi per passare da un'intensità all'altra
@export var enter_time := 0.5
@export var leave_time := 4.0
@export var level_db := 8.0                     ## sopra il sottofondo; oltre, i colpi e l'avviso a terra non escono più dai tamburi

var intensity := 0.0:                           ## 0 = calma, 1 = furia (si può anche comandare da fuori, per fase)
	set(value):
		intensity = clampf(value, 0.0, 1.0)
		var both: AudioStreamSynchronized = stream
		both.set_sync_stream_volume(0, linear_to_db(maxf(cos(intensity * PI / 2.0), 0.001)))
		both.set_sync_stream_volume(1, linear_to_db(maxf(sin(intensity * PI / 2.0), 0.001)))

var _health: Health
var _blend: Tween
var _fade: Tween


func _ready() -> void:
	intensity = 0.0
	GameEvents.boss_started.connect(_on_boss_started)
	GameEvents.boss_ended.connect(_on_boss_ended)


## Porta l'intensità a `value` in `blend_time` secondi.
func blend_to(value: float) -> void:
	if _blend:
		_blend.kill()
	_blend = create_tween()
	_blend.tween_property(self, "intensity", value, blend_time)


func _on_boss_started(enemy: Node3D) -> void:
	var health: Health = enemy.get_node_or_null(^"Health")
	if _health != null and _health == health:
		return   # già in corso: l'inizio lo può annunciare sia il re sia la sala
	_watch(health)
	begin()


func _on_boss_ended(_enemy: Node3D, _won: bool) -> void:
	_watch(null)
	finish()


## Parte senza un re da guardare (assalto alla base): l'intensità la comanda chi la chiama, con `blend_to`.
func begin() -> void:
	if _blend:
		_blend.kill()
	intensity = 0.0
	_quiet_background(true)
	if not playing:
		volume_db = -30.0
		play()
	_fade_to(level_db, enter_time)


func finish() -> void:
	if not playing:
		return
	_fade_to(-50.0, leave_time)
	_fade.tween_callback(stop)
	_fade.tween_callback(_quiet_background.bind(false))


func _watch(health: Health) -> void:
	if is_instance_valid(_health) and _health.health_changed.is_connected(_on_health_changed):
		_health.health_changed.disconnect(_on_health_changed)
	_health = health
	if health:
		health.health_changed.connect(_on_health_changed)


func _on_health_changed(health: float, max_health: float) -> void:
	if health <= max_health * rage_below and intensity == 0.0 and not (_blend and _blend.is_running()):
		blend_to(1.0)


func _fade_to(db: float, time: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_method(preload("res://game/systems/audio/sound_keeper.gd").slide.bind(self, db), volume_db, db, time)


func _quiet_background(on: bool) -> void:
	for music: MusicPlayer in get_tree().root.find_children("*", "MusicPlayer", true, false):
		music.set_silenced(on, 1.0 if on else 5.0, &"king")
