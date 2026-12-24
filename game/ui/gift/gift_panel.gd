extends ScreenPanel
## La forza di un re abbattuto (docs/dungeon.md → «Prove»): un riquadro per ogni forza che ha ancora, se ne tocca uno e si
## conferma col pulsante sotto; resta per sempre. Si apre da solo poco dopo la caduta del re, quando intorno è tornata la calma;
## chiuso senza scegliere, la scelta aspetta nella schermata Eroe → «Forze dei re».

const DELAY := 3.0                     ## secondi dalla caduta del re
const LOOK_EVERY := 0.5
const FIRST := "È caduto, e quello che lo teneva in piedi adesso cerca te. Scegline una: per averne un'altra dovrà cadere di nuovo, coi bracieri accesi."
const MORE := "È caduto di nuovo, col tumulo contro di te. Un'altra delle sue forze è tua."
const NEAR := 16.0                     ## metri entro cui un nemico che ha visto il PG fa aspettare

var _offered: Array[GiftData] = []
var _cards: Array[GiftCard] = []
var _picked: GiftData
var _look := Timer.new()
var _since := 0.0


func _ready() -> void:
	super()
	_look.wait_time = LOOK_EVERY
	_look.timeout.connect(_open_when_calm)
	add_child(_look)
	%Take.pressed.connect(_take)


func _bound() -> void:
	Progress.gift_earned.connect(func(_king_id: StringName) -> void:
		_since = 0.0
		_look.start())


func _open_when_calm() -> void:
	if Progress.king_waiting() == &"":   # già scelta dalla schermata Eroe, o partita nuova
		_look.stop()
		return
	_since += LOOK_EVERY
	if _since >= DELAY and _world_in_view() and _player.health.is_alive() and not _enemies_near():
		_look.stop()
		owner.open_panel(name)


func _world_in_view() -> bool:
	var loading := get_tree().current_scene.get_node_or_null(^"LoadingScreen") as CanvasLayer
	return owner.visible and not get_viewport().disable_3d and not (loading and loading.visible)


func _enemies_near() -> bool:
	for body: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP):
		var health := Health.of(body)
		if health and health.is_alive() and body.has_method(&"unaware") and not body.unaware() \
				and body.global_position.distance_to(_player.global_position) < NEAR:
			return true
	return false


func _refresh() -> void:
	var king: StringName = Progress.king_waiting()
	if king == &"":
		hide()
		return
	var offered: Array[GiftData] = Progress.gifts_of(king).filter(func(gift: GiftData) -> bool: return not Progress.has_gift(gift.id))
	if offered != _offered:
		_offered = offered
		_picked = offered[0] if offered.size() == 1 else null
		_build()
	%Title.text = "La forza di %s" % (load("res://data/enemies/%s.tres" % king) as EnemyData).display_name
	%Note.text = FIRST if Progress.gifts_from(king).is_empty() else MORE
	for card in _cards:
		card.show_picked(card.gift == _picked)
	%Take.disabled = _picked == null
	%Take.text = "Prendi: %s" % _picked.title if _picked else "Scegline una"


func _build() -> void:
	for card in _cards:
		card.queue_free()
	_cards.clear()
	for gift in _offered:
		var card := GiftCard.new(gift)
		card.pressed.connect(func() -> void:
			_picked = gift
			refresh())
		%Cards.add_child(card)
		_cards.append(card)


func _take() -> void:
	var gift := _picked
	Progress.take_gift(gift)
	_picked = null
	%TakeSound.play()
	Haptics.buzz(40)
	GameEvents.announced.emit(gift.title, gift.text)
	if Progress.king_waiting() == &"":
		hide()
	else:
		refresh()
