extends ScreenPanel
## Eroe (docs/progression.md): a sinistra il PG dal vivo, com'è chiamato, il livello, la Fama, cosa porta il livello dopo e
## quanto è forte; a destra le linguette Rune, Urli e Forze dei re. Tasto K, o il pulsante con l'elmo.
## Il pallino sul pulsante dell'HUD conta le scelte che aspettano (rune da incidere, forza di un re).

const NAMES_SHOWN := 2                 ## ricette del livello dopo scritte per nome; di più si contano

var _hud_dot := AttentionDot.new(4.0)
var _dots: Dictionary[Button, AttentionDot] = {}   ## pulsante di una linguetta → il suo pallino
var _stats: Dictionary[String, Label] = {}

@onready var _runes_button: Button = %RunesButton
@onready var _gifts_button: Button = %GiftsButton
@onready var _tabs: Dictionary[Button, Control] = {_runes_button: %Runes, %SongsButton: %Songs, _gifts_button: %Gifts}


func _ready() -> void:
	super()
	for button in _tabs:
		button.pressed.connect(_show_tab.bind(button))
		_dots[button] = AttentionDot.new(8.0)
		button.add_child(_dots[button])
	for title: String in ["Vita", "Difesa", "Riduzione", "Danno"]:
		_stats[title] = _pill(title)
	%Runes.rune_carved.connect(%Preview.glow)
	%Gifts.choose_pressed.connect(func() -> void: owner.open_panel(&"GiftPanel"))
	_show_tab(_runes_button)


func _bound() -> void:
	%Preview.bind(_player)
	%Runes.bind(_player)
	owner.get_node(^"%Hero").add_child(_hud_dot)
	Progress.changed.connect(_update_dots)
	Progress.changed.connect(refresh)
	Progress.seals_changed.connect(refresh)
	Progress.fame_gained.connect(refresh.unbind(2))
	_player.stats.changed.connect(refresh)
	_player.held_changed.connect(refresh.unbind(1))
	_player.equipment.changed.connect(refresh)
	_update_dots()


## Aprendolo si trova davanti quello che aspetta una scelta.
func _on_visibility_changed() -> void:
	if visible and not _was_visible:
		%Runes.reset()
		if Progress.rune_points() > 0:
			_show_tab(_runes_button)
		elif Progress.king_waiting() != &"":
			_show_tab(_gifts_button)
	super()


func _show_tab(picked: Button) -> void:
	for button in _tabs:
		_tabs[button].visible = button == picked
		button.theme_type_variation = &"SlotSelected" if button == picked else &"IconButton"
	refresh()


func _update_dots() -> void:
	var runes: int = Progress.rune_points()
	var gifts := 1 if Progress.king_waiting() != &"" else 0
	_dots[_runes_button].count = runes
	_dots[_gifts_button].count = gifts
	_hud_dot.count = runes + gifts


func _refresh() -> void:
	%Preview.sync()
	%Epithet.text = Progress.epithet()
	var way: WayData = Progress.way()
	%Way.visible = way != null
	%Way.text = way.title if way else ""
	%Level.text = "Livello %d" % Progress.level
	%Points.text = "%d / %d" % [Progress.fame, Progress.cost()]
	%Fame.max_value = Progress.cost()
	%Fame.value = Progress.fame
	%Next.text = _next_text()
	%Power.text = str(_player.power())
	_stats["Vita"].text = str(roundi(_player.health.max_health))
	_stats["Difesa"].text = str(roundi(_player.health.defense))
	_stats["Riduzione"].text = "%d%%" % roundi(minf(_player.health.damage_reduction, Health.MAX_REDUCTION) * 100.0)
	_stats["Danno"].text = _damage()
	for button in _tabs:
		if _tabs[button].visible:
			_tabs[button].refresh()


## «Al livello 8: Spada di ferro, una runa e +3 di vita»: la promessa del livello dopo.
func _next_text() -> String:
	var next: int = Progress.level + 1
	var gains: Array[String] = []
	var recipes := RecipeBook.opened_at(next)
	if recipes.size() > NAMES_SHOWN:
		gains.append("%d ricette nuove" % recipes.size())
	else:
		for recipe in recipes:
			gains.append(recipe.result.display_name)
	if Progress.next_rune_level() == next and Progress.carved.size() + Progress.rune_points() < Progress.runes().size():
		gains.append("una runa")
	if next <= Progress.GROWING:
		gains.append("+%d di vita" % roundi(Progress.LEVEL_HEALTH))
	if gains.is_empty():
		return "Oltre il livello %d resta solo la fama" % Progress.level
	var last: String = gains.pop_back()
	return "Al livello %d: %s" % [next, last if gains.is_empty() else "%s e %s" % [", ".join(gains), last]]


## Quanto toglie un colpo adesso, con rune e doni; a mani vuote niente.
func _damage() -> String:
	var weapon: ItemData = _player.held
	if not weapon or not weapon.attack:
		return "—"
	return str(roundi(weapon.attack.damage * _player.stats.factor(StatModifier.Stat.WEAPON_DAMAGE)))


func _pill(title: String) -> Label:
	var pill := PanelContainer.new()
	pill.theme_type_variation = &"Pill"
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	pill.add_child(row)
	var name_label := Label.new()
	name_label.text = title
	name_label.theme_type_variation = &"DimLabel"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value := Label.new()
	value.theme_type_variation = &"NameLabel"
	row.add_child(value)
	%Stats.add_child(pill)
	return value
