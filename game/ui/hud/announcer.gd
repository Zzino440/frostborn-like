extends Control
## Annuncio grande in alto al centro (GameEvents.announced): nuovo livello, stagione, capitolo della saga, luogo scoperto.
## Uno alla volta, gli altri in coda; aspetta che finisca il caricamento e che i pannelli siano chiusi. Non prende tocchi.
## Sta in alto, sopra la testa del PG (che è al centro), subito sotto le notifiche e la barra del re o del fuoco se ci sono.

const HOLD := 2.2
const FADE := 0.35
const TOP := 96.0                       ## con al massimo una notifica
const GAP := 10.0

var _queue: Array[Array] = []           ## [titolo, testo]
var _showing := false


@onready var _above: Array[Control] = [get_node_or_null(^"../ItemToasts"), get_node_or_null(^"../Play/BossBar"),
		get_node_or_null(^"../Play/RaidBar")]


func _ready() -> void:
	GameEvents.announced.connect(func(title: String, text: String) -> void:
		_queue.append([title, text])
		_next.call_deferred())
	if _above[0]:
		_above[0].resized.connect(_make_room)


## Una riga di storia aspetta che sia finito (StoryStage.whisper): due voci insieme non si leggono.
func is_busy() -> bool:
	return _showing or not _queue.is_empty()


func _make_room() -> void:
	position.y = _above.reduce(func(top: float, other: Control) -> float:
		return maxf(top, other.position.y + other.size.y + GAP) if other and other.visible else top, TOP)


func _next() -> void:
	if _showing or _queue.is_empty() or not is_inside_tree():
		return
	_showing = true
	while get_viewport().disable_3d or _loading():   # sotto un pannello o la schermata di caricamento non si leggerebbe
		await get_tree().create_timer(0.2).timeout
	var words: Array = _queue.pop_front()
	%Title.text = words[0]
	%Text.text = words[1]
	%Text.visible = words[1] != ""
	_make_room()
	pivot_offset = size * 0.5
	scale = Vector2(0.94, 0.94)
	var tween := create_tween()
	tween.set_parallel().tween_property(self, ^"modulate:a", 1.0, FADE)
	tween.tween_property(self, ^"scale", Vector2.ONE, FADE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(HOLD)
	tween.chain().tween_property(self, ^"modulate:a", 0.0, FADE)
	await tween.finished
	_showing = false
	_next()


func _loading() -> bool:
	var screen := get_tree().current_scene.get_node_or_null(^"LoadingScreen") as CanvasLayer if get_tree().current_scene else null
	return screen != null and screen.visible
