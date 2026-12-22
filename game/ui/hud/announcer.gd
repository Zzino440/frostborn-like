extends Control
## Annuncio grande in alto al centro (GameEvents.announced): nuovo livello, stagione, capitolo della saga, luogo scoperto.
## Uno alla volta, gli altri in coda; aspetta che finisca il caricamento e che i pannelli siano chiusi. Non prende tocchi.

const HOLD := 2.2
const FADE := 0.35

var _queue: Array[Array] = []           ## [titolo, testo]
var _showing := false


func _ready() -> void:
	GameEvents.announced.connect(func(title: String, text: String) -> void:
		_queue.append([title, text])
		_next.call_deferred())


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
