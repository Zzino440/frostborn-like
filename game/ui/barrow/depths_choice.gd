extends CanvasLayer
## Fra un piano e l'altro del tumulo senza fondo: tre aiuti fra cui scegliere, o l'uscita col bottino.

signal chosen(help: int)
signal left

var _player: Node3D

@onready var _cards: HBoxContainer = %Cards


func _ready() -> void:
	add_to_group(&"overlay")


## Tasto Indietro del telefono (main): qui si sceglie, scendere o uscire. Non fa niente.
func go_back() -> void:
	pass


func open(player: Node3D, depth: int, three: Array[int]) -> void:
	_player = player
	_player.frozen = true
	%Title.text = "Piano %d alle spalle" % depth
	%Record.text = "Il più giù che sei arrivato: %d" % BarrowLog.depth_record
	for i in 3:
		var help: Array = BarrowDepths.HELPS[three[i]]
		var card := _cards.get_child(i) as Button
		card.get_node(^"Box/Icon").texture = load(BarrowDepths.ICONS % help[1])
		card.get_node(^"Box/Name").text = help[0]
		var lines: Array[String] = []
		for stat: StatModifier.Stat in help[2]:
			lines.append(StatModifier.describe(stat, help[2][stat]))
		card.get_node(^"Box/Effect").text = "\n".join(lines)
		card.pressed.connect(_pick.bind(three[i]))
	%Leave.pressed.connect(func() -> void:
		_player.frozen = false
		left.emit()
		queue_free())


## Buio, si scende, e si riapre gli occhi sul piano nuovo.
func _pick(help: int) -> void:
	%Panel.hide()
	var tween := create_tween()
	tween.tween_property(%Dark, ^"color:a", 1.0, 0.35)
	tween.tween_callback(chosen.emit.bind(help))
	tween.tween_interval(0.25)
	tween.tween_callback(func() -> void: _player.frozen = false)
	tween.tween_property(%Dark, ^"color:a", 0.0, 0.6)
	tween.tween_callback(queue_free)


func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.frozen = false


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
