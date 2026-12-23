class_name SongStone
extends StaticBody3D
## Pietra del canto: si legge una volta e insegna il suo urlo (docs/progression.md → «Urli»). Una per terra, in una piccola
## radura con due guardie, finché non l'hai letta (`register`); una in fondo a ogni tumulo, messa da chi lo costruisce con
## `galdr` già scelto. Da leggere: rune accese che respirano. Leggendola si accendono di colpo, i due versi salgono dalla
## pietra e arriva il nome dell'urlo; intanto ci si muove. Già letta: resta lì, spenta.

const SCENE := "res://game/systems/galdr/song_stone.tscn"
const FIRST_VISIT := 0.5               ## alla prima visita della terra può non esserci; dalla seconda c'è sempre
const GUARDS := 2                      ## alla prima visita una sola: chi arriva ha ancora la lancia di legno
const GUARD_AT := 2.4                  ## metri dalla pietra
const WAITING := 1.6                   ## luce delle rune da leggere, 0–4
const LIT := 4.0
const BREATH := 1.6                    ## secondi di mezzo respiro mentre aspetta
const VERSE_TIME := 5.2                ## secondi dei versi a mezz'aria
const VERSE_FONT := preload("res://assets/fonts/barlow/BarlowCondensed-SemiBold.ttf")
const VERSE_PIXEL := 0.0011
const LEARNED_SOUND := preload("res://assets/third_party/freesound/galdr/song_learn.ogg")

@export var galdr: GaldrData           ## vuoto = l'urlo della terra in cui sta (GaldrData.place)

static var _registered := false

var _guards := GUARDS
var _look: ShaderMaterial              ## copia sua: comandato per istanza, nelle mappe piene il renderer Compatibility la lascerebbe spenta
var _breath: Tween

@onready var _use: Interactable = $Loot
@onready var _stone: MeshInstance3D = $Model/Stone
@onready var _light: OmniLight3D = $Light


## Una volta sola: da qui in poi ogni terra che ha un urlo non ancora letto mette la sua pietra.
static func register() -> void:
	if not _registered:
		_registered = true
		ZoneRules.add(_lay)            # una funzione col nome: una lambda statica corromperebbe la memoria chiudendo il gioco


static func _lay(props: ZoneProps, place: PlaceData) -> void:
	var progress := (Engine.get_main_loop() as SceneTree).root.get_node(^"Progress")
	var song := _song_of(place.id)
	if song and not progress.knows(song.id) and (progress.firsts.has("place:" + place.id) or randf() < FIRST_VISIT):
		props.landmarks = props.landmarks + ([load(SCENE)] as Array[PackedScene])


static func _song_of(place: StringName) -> GaldrData:
	for song: GaldrData in (Engine.get_main_loop() as SceneTree).root.get_node(^"Progress").all_songs():
		if song.place == place:
			return song
	return null


func _ready() -> void:
	if not galdr:
		var place := get_tree().current_scene.get(&"place") as PlaceData
		galdr = _song_of(place.id) if place else null
		if place and not get_node(^"/root/Progress").firsts.has("place:" + place.id):
			_guards = 1
		_post_guards.call_deferred()
	_stone.layers = 2                  # la sua luce bagna il prato e non la pietra (light_cull_mask): le rune restano leggibili
	_look = _stone.get_active_material(0).duplicate()
	_stone.material_override = _look
	_use.used.connect(_on_used)
	_refresh()


func _known() -> bool:
	return galdr == null or get_node(^"/root/Progress").knows(galdr.id)


func _refresh() -> void:
	var waiting := not _known()
	_use.active = waiting
	_glow(WAITING if waiting else 0.0)
	_light.visible = waiting
	if waiting:
		_breath = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_breath.tween_method(_glow, WAITING, WAITING * 0.5, BREATH)
		_breath.tween_method(_glow, WAITING * 0.5, WAITING, BREATH)


func _glow(value: float) -> void:
	_look.set_shader_parameter(&"glow_base", value)


## I nemici della zona ai lati della pietra, un passo avanti.
func _post_guards() -> void:
	var props := get_parent().get_parent() as ZoneProps
	if not props or props.enemies.is_empty() or _known():
		return
	for i in _guards:
		var guard: Node3D = props.enemies[0].instantiate()
		var side := -1.0 if i == 0 else 1.0
		guard.position = global_transform * Vector3(side * GUARD_AT * 0.85, 0.0, GUARD_AT * 0.55)
		guard.rotation.y = global_rotation.y + side * 0.5
		var group := props.get_node_or_null(^"Enemies")
		(group if group else props).add_child(guard)
		if guard.data.id == ZoneProps.LONER:   # gli orsi stanno soli: di guardia ce n'è uno
			return


func _on_used(player: Node3D) -> void:
	var progress := get_node(^"/root/Progress")
	progress.learn(galdr.id)
	_use.active = false
	_breath.kill()
	_play_sound(LEARNED_SOUND)
	Haptics.tap(0.5)
	var tween := create_tween()
	tween.tween_method(_glow, WAITING, LIT, 0.35).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_light, ^"light_energy", 5.0, 0.35)
	tween.tween_method(_glow, LIT, 1.4, 1.2)
	tween.parallel().tween_property(_light, ^"light_energy", 1.6, 1.2)
	tween.tween_interval(VERSE_TIME - 1.6)
	tween.tween_method(_glow, 1.4, 0.0, 2.0)
	tween.parallel().tween_property(_light, ^"light_energy", 0.0, 2.0)
	Burst.spawn(get_parent(), global_position + Vector3.UP, {count = 26, color = Color(0.56, 0.84, 0.95, 0.9), size = 0.13, speed = 1.6,
			seconds = 1.6, fall = 0.9, radius = 0.6, lift = 1.0, drag = 0.6, glow = true})
	var lines := galdr.verse.split("\n", false)
	var verse: Tween
	for i in lines.size():
		verse = _verse(lines[i], i, lines.size())
	await verse.finished                   # svaniscono insieme: l'annuncio compare dove stavano loro
	var ready_now: bool = galdr.id in progress.slots
	GameEvents.announced.emit("Urlo: " + galdr.title,
			"Pronto accanto all'Attacco" if ready_now else "Mettilo sul pulsante al focolare, dal pannello Eroe")


## La scritta a mezz'aria dei versi e delle parole gridate (GaldrCaster), sempre leggibile; nasce trasparente.
static func glowing(text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = VERSE_FONT
	label.font_size = 40
	label.outline_size = 14
	label.pixel_size = VERSE_PIXEL
	label.fixed_size = true
	label.no_depth_test = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.86, 0.96, 1.0, 0.0)
	label.outline_modulate = Color(0.04, 0.09, 0.13, 0.0)
	return label


## Un verso: compare sopra la pietra, sale piano e svanisce; il secondo arriva dopo il primo.
func _verse(text: String, index: int, count: int) -> Tween:
	var label := glowing(text)
	add_child(label)
	label.position.y = 2.75 + (count - 1 - index) * 0.62
	var tween := create_tween()
	tween.tween_interval(0.3 + index * 0.9)
	tween.tween_property(label, ^"modulate:a", 1.0, 0.6)
	tween.parallel().tween_property(label, ^"outline_modulate:a", 0.9, 0.6)
	tween.parallel().tween_property(label, ^"position:y", 0.3, VERSE_TIME - index * 0.9).as_relative()
	tween.tween_property(label, ^"modulate:a", 0.0, 0.8)
	tween.parallel().tween_property(label, ^"outline_modulate:a", 0.0, 0.8)
	tween.tween_callback(label.queue_free)
	return tween


func _play_sound(stream: AudioStream) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.unit_size = 8.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
