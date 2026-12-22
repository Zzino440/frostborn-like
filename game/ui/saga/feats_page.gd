class_name FeatsPage
extends VBoxContainer
## Linguetta «Imprese» della Saga: le imprese cominciate, dalla più vicina al prossimo gradino, le finite in fondo. Quelle mai
## cominciate non si elencano: si scoprono facendole (Feats).

const COLUMNS := 2

var _title := Label.new()
var _steps := Label.new()
var _grid := GridContainer.new()
var _note := Label.new()


func _ready() -> void:
	add_theme_constant_override(&"separation", 12)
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
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for feat in feats.listed():
		_grid.add_child(FeatCard.new(feat))
	var left := feats.hidden()
	_note.visible = left > 0
	_note.text = "Un'altra si scopre facendola." if left == 1 else "Altre %d si scoprono facendole." % left
