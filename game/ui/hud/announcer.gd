extends Control
## Annuncio grande in alto al centro (GameEvents.announced; con le caselle di quello che si apre, `announced_with`): nuovo livello, stagione, capitolo della saga, luogo scoperto.
## Uno alla volta, gli altri in coda; aspetta che finisca il caricamento e che i pannelli siano chiusi. Resta il tempo di
## leggerlo e poi si ritrova nel Diario della Saga (MessageLog). Non prende tocchi.
## Sta in alto, sopra la testa del PG (che è al centro), subito sotto le notifiche e la barra del re o del fuoco se ci sono.

const LOOK_ICONS := 1.2                 ## secondi in più per guardare le caselle
const ICONS := 5                        ## caselle al massimo
const ICON_PX := 56.0
const POP_EVERY := 0.08                 ## fra una casella e la dopo
const FADE := 0.35
const WRITING := 0.55                   ## il titolo si accende una lettera alla volta, i due filetti si aprono con lui
const TOP := 96.0                       ## con al massimo una notifica
const GAP := 10.0
const SIDE := 372.0                     ## a sinistra ci sono la vita e la saga: il testo non ci arriva

var _queue: Array[Array] = []           ## [titolo, testo, caselle]
var _showing := false


@onready var _toasts: ItemToasts = get_node_or_null(^"../ItemToasts")
@onready var _above: Array[Control] = [get_node_or_null(^"../Play/BossBar"), get_node_or_null(^"../Play/RaidBar"),
		get_node_or_null(^"../Play/Homecoming")]


func _ready() -> void:
	GameEvents.announced.connect(_add.bind([]))
	GameEvents.announced_with.connect(_add)
	if _toasts:
		_toasts.stacked.connect(_make_room)
	for other in _above:   # una barra che arriva a scritta già fuori la sposta
		if other:
			other.visibility_changed.connect(_make_room)


func _add(title: String, text: String, icons: Array) -> void:
	_queue.append([title, text, icons])
	_next.call_deferred()
	var first: Variant = icons[0] if icons else null
	MessageLog.add(first.icon if first is ItemData else first, title, text)


## Una riga di storia aspetta che sia finito (StoryStage.whisper): due voci insieme non si leggono.
func is_busy() -> bool:
	return _showing or not _queue.is_empty()


func _make_room() -> void:
	position.y = _above.reduce(func(top: float, other: Control) -> float:
		return maxf(top, other.position.y + other.size.y + GAP) if other and other.visible else top,
			maxf(TOP, _toasts.bottom() + GAP) if _toasts else TOP)


func _next() -> void:
	if _showing or _queue.is_empty() or not is_inside_tree():
		return
	_showing = true
	while get_viewport().disable_3d or _loading():   # sotto un pannello o la schermata di caricamento non si leggerebbe
		await get_tree().create_timer(0.2).timeout
	var words: Array = _queue.pop_front()
	%Title.write(words[0], WRITING)
	%Text.text = _in_lines(words[1])
	%Text.visible = words[1] != ""
	_show_icons(words[2])
	_make_room()
	pivot_offset = size * 0.5
	scale = Vector2(0.94, 0.94)
	var tween := create_tween()
	tween.set_parallel().tween_property(self, ^"modulate:a", 1.0, FADE)
	tween.tween_property(self, ^"scale", Vector2.ONE, FADE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(%Text, ^"modulate:a", 1.0, FADE).from(0.0).set_delay(FADE)
	for line: TextureRect in [%LineLeft, %LineRight]:
		line.pivot_offset.x = line.custom_minimum_size.x if line == %LineLeft else 0.0
		tween.tween_property(line, ^"scale:x", 1.0, WRITING + 0.25).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(ItemToasts.reading(words[0] + words[1]) + (LOOK_ICONS if words[2] else 0.0))
	tween.chain().tween_property(self, ^"modulate:a", 0.0, FADE)
	await tween.finished
	_showing = false
	_next()


## La fila di caselle: saltano fuori una dopo l'altra. La fascia si allunga quanto serve.
func _show_icons(icons: Array) -> void:
	for old in %Icons.get_children():
		%Icons.remove_child(old)
		old.queue_free()
	%Icons.visible = not icons.is_empty()
	$Lines.add_theme_constant_override(&"separation", 8 if icons else 0)
	for i in mini(icons.size(), ICONS):
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.pivot_offset = Vector2(ICON_PX, ICON_PX) * 0.5
		%Icons.add_child(slot)
		slot.show_item(icons[i] as ItemData, 1, false)
		if icons[i] is Texture2D:
			slot.icon = icons[i]
		slot.scale = Vector2.ZERO
		var pop := slot.create_tween()
		pop.tween_interval(FADE * 0.6 + POP_EVERY * i)
		pop.tween_property(slot, ^"scale", Vector2.ONE, 0.26).from(Vector2.ZERO).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	size.y = maxf(100.0, $Lines.get_combined_minimum_size().y + 20.0)


## Schermo stretto: un testo che arriverebbe sopra la saga va a capo su un « · », quello più vicino a metà.
func _in_lines(text: String) -> String:
	var font: Font = %Text.get_theme_font(&"font")
	var font_size: int = %Text.get_theme_font_size(&"font_size")
	var width := func(line: String) -> float: return font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if width.call(text) <= get_viewport_rect().size.x - SIDE * 2.0:
		return text
	var parts := text.split(" · ")
	var best := text
	for i in range(1, parts.size()):
		var lines: Array[String] = [" · ".join(parts.slice(0, i)), " · ".join(parts.slice(i))]
		if best == text or lines.map(width).max() < Array(best.split("\n")).map(width).max():
			best = "\n".join(lines)
	return best


func _loading() -> bool:
	var screen := get_tree().current_scene.get_node_or_null(^"LoadingScreen") as CanvasLayer if get_tree().current_scene else null
	return screen != null and screen.visible
