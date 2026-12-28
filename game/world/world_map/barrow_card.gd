class_name BarrowCard
extends VBoxContainer
## Parte della modale di un luogo che riguarda i tumuli (docs/dungeon.md → «Sulla mappa»): sigilli, cosa succede chiudendo il
## gioco dentro e, a re caduto, i bracieri delle prove. Dice anche cosa scrivere sul pulsante.

signal deeper_requested

var _place: PlaceData

@onready var _seals: Label = %SealsText
@onready var _note: Label = %SealsNote
@onready var _trials: VBoxContainer = %Trials
@onready var _braziers: GridContainer = %Braziers
@onready var _rules: Label = %TrialRules
@onready var _deeper: Button = %Deeper


func _ready() -> void:
	_deeper.pressed.connect(deeper_requested.emit)
	for id in BarrowTrials.ALL:
		var button := Button.new()
		button.theme_type_variation = &"ChoiceButton"
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(150, 64)
		button.text = BarrowTrials.ALL[id][0]
		button.icon = preload("res://assets/third_party/game_icons/campfire.svg")
		button.expand_icon = true
		button.add_theme_constant_override(&"icon_max_width", 30)
		button.toggled.connect(func(on: bool) -> void:
			button.set_pressed_no_signal(BarrowTrials.toggle(id, on))
			_show_rules())
		_braziers.add_child(button)


## Sigilli che servono adesso e quanti ce ne sono, col focolare se manca anche quello: «Sigilli 1/3 · Focolare 5/6»; o «Porta aperta».
static func state(place: PlaceData) -> String:
	if BarrowLog.is_open(place):
		return "Porta aperta"
	var text := "Sigilli %d/%d" % [Progress.seals_counted(place), Progress.seals_needed(place)]
	return text + " · Focolare %d/%d" % [Hearth.level, place.hearth_needed] if Progress.hearth_missing(place) else text


static func ready_to_open(place: PlaceData) -> bool:
	return BarrowLog.is_open(place) or Progress.can_open(place)


func show_place(place: PlaceData, enter: Button) -> void:
	visible = place.kind == PlaceData.Kind.BARROW
	enter.text = "Entra"
	enter.disabled = false
	BarrowTrials.lit.clear()
	if not visible:
		return
	_place = place
	var beaten := Progress.has_beaten(place.king)
	var open := BarrowLog.is_open(place)
	var can := ready_to_open(place)
	enter.text = "Entra" if open else "Apri ed entra" if can else "Porta chiusa"
	enter.disabled = not can
	_seals.text = ("Il re è caduto · " if beaten else "") + state(place)
	_seals.add_theme_color_override(&"font_color", PlaceData.power_color(1, 1) if can else Color("f1ede4"))
	_note.text = "La porta resta aperta finché il re è in piedi. Chi chiude il gioco là sotto si ritrova qui davanti, con lo zaino com'era." if can \
			else " ".join(SealBearer.needs(place))
	_trials.visible = beaten and can
	for button: Button in _braziers.get_children():
		button.set_pressed_no_signal(false)
	_show_rules()
	_deeper.visible = place.king == Progress.KINGS[-1] and beaten
	_deeper.text = "Scendi oltre la sala del re" + (" · piano %d" % BarrowLog.depth_record if BarrowLog.depth_record else "")


func _show_rules() -> void:
	var lines: Array[String] = []
	for id in BarrowTrials.lit:
		lines.append(BarrowTrials.ALL[id][1])
	var needed: int = Progress.trials_for_next(_place.king)     # con tanti bracieri il re cede un'altra delle sue forze
	var odds := BarrowLog.unique_odds(_place.id, lines.size())
	_rules.text = "Fino a tre bracieri: ognuno una regola in più, più argento e più vicino il pezzo del re." if lines.is_empty() \
			else "%s.\nArgento +%d%% · pezzo del re %s" % [". ".join(lines), roundi((BarrowTrials.silver_factor() - 1.0) * 100.0),
			"sicuro" if odds == BarrowLog.PITY else "%d volte su %d" % [odds, BarrowLog.PITY]]
	if needed > 0:
		_rules.text += " · un'altra forza del re" if lines.size() >= needed else "\nCon %s il re ti lascia un'altra forza." % ["due", "tre"][needed - 2]
