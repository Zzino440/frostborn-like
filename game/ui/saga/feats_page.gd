class_name FeatsPage
extends VBoxContainer
## Linguetta «Imprese» della Saga: le imprese cominciate, dalla più vicina al prossimo gradino, le finite in fondo. Quelle mai
## cominciate non si elencano: si scoprono facendole (Feats). Chi ha preso un gradino dall'ultima volta sta davanti a tutte, e le
## borchie nuove si piantano una dopo l'altra, a colpi di martello.

const COLUMNS := 2
const FIRST := 0.45                              ## secondi prima della prima borchia
const GAP := 0.3                                 ## fra una e l'altra; se sono tante si stringe
const MOST := 2.4                                ## tutte entro questo tempo
const STUDS: Array[AudioStream] = [preload("res://assets/third_party/freesound/story/story_stud_bronze.ogg"),
		preload("res://assets/third_party/freesound/story/story_stud_silver.ogg"),
		preload("res://assets/third_party/freesound/story/story_stud_gold.ogg")]

var _new := {}                                   ## impresa → borchie già piantate: le altre si piantano adesso. Resta finché la pagina
                                                 ## è aperta, così chi sta davanti non cambia posto
var _drawn: Array = []                           ## com'erano le schede: se non cambia niente non si rifanno, e i colpi vanno avanti
var _hammer := AudioStreamPlayer.new()
var _work: Tween
var _title := Label.new()
var _steps := Label.new()
var _grid := GridContainer.new()
var _note := Label.new()


func _ready() -> void:
	add_theme_constant_override(&"separation", 12)
	_hammer.bus = &"SFX"
	_hammer.max_polyphony = 3
	add_child(_hammer)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_stop()
			_new = {}
			_drawn = [])
	var head := HBoxContainer.new()
	add_child(head)
	_title.theme_type_variation = &"TitleLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_steps.theme_type_variation = &"SectionLabel"
	head.add_child(_steps)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 14)
	scroll.add_child(list)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", 12)
	_grid.add_theme_constant_override(&"v_separation", 12)
	list.add_child(_grid)
	_note.theme_type_variation = &"DimLabel"
	list.add_child(_note)


func refresh() -> void:
	var feats: Feats = Saga.feats
	_title.text = "Le imprese di %s" % (Progress.epithet() if Progress.level >= 3 or Progress.chosen_name != "" else "chi non ha ancora un nome")
	var taken := feats.total()
	_steps.text = "" if taken == 0 else "Un gradino" if taken == 1 else "%d gradini" % taken
	var left := feats.hidden()
	_note.visible = left > 0
	_note.text = "Un'altra si scopre facendola." if left == 1 else "Altre %d si scoprono facendole." % left
	_new.merge(feats.fresh)
	var list := feats.listed()
	var shown := list.filter(func(feat: FeatData) -> bool: return _new.has(feat.id))
	shown.append_array(list.filter(func(feat: FeatData) -> bool: return not _new.has(feat.id)))
	var now := shown.map(func(feat: FeatData) -> Array: return [feat.id, feats.count(feat), feats.steps(feat)])
	if now == _drawn:
		return
	_drawn = now
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var waiting: Array[FeatCard] = []            # una volta per borchia da piantare
	for feat: FeatData in shown:
		var card := FeatCard.new(feat, _new.get(feat.id, feats.steps(feat)))
		_grid.add_child(card)
		for i in feats.steps(feat) - card.studs.shown:
			waiting.append(card)
	_hammer_in(waiting)


func _hammer_in(cards: Array[FeatCard]) -> void:
	_stop()
	if cards.is_empty():
		return
	_work = create_tween()
	_work.tween_interval(FIRST)
	for card in cards:
		_work.tween_callback(_strike.bind(card))
		_work.tween_interval(minf(GAP, MOST / cards.size()))


func _stop() -> void:
	if _work:
		_work.kill()
		_work = null


func _strike(card: FeatCard) -> void:
	var metal := card.studs.shown
	_new[card.id] += 1
	card.strike()
	await get_tree().create_timer(FeatCard.Studs.FALL).timeout
	_hammer.stream = STUDS[metal]
	_hammer.play()
	Haptics.buzz(18 + 8 * metal)
