extends Button
## Icona del Magazzino accanto a Crafting e Zaino: c'è solo a casa e con almeno un baule (docs/ui.md → «Magazzino»). Con lo zaino
## quasi pieno il pallino dice quante caselle si libererebbero depositando. Tasto M.

const EVERY := 0.4                      ## s fra uno sguardo e l'altro: il PG entra ed esce dal recinto camminando
const FEW := 3                          ## caselle libere da cui si accende il pallino

var _player: Node
var _dot := AttentionDot.new(4.0)
var _timer := Timer.new()


func _ready() -> void:
	add_child(_dot)
	pressed.connect(func() -> void:
		var panel: Control = owner.get_node(^"%StorehousePanel")
		if panel.visible:                   # il tasto chiude anche
			panel.hide()
		else:
			owner.open_panel(panel.name))
	var key := InputEventKey.new()
	key.keycode = KEY_M
	shortcut = Shortcut.new()
	shortcut.events = [key]
	shortcut_in_tooltip = false
	_timer.wait_time = EVERY
	_timer.timeout.connect(_look)
	add_child(_timer)


func bind(player: Node) -> void:
	_player = player
	player.inventory.changed.connect(_look)
	_timer.start()
	_look()


func _look() -> void:
	visible = not _player.dead and not Supplies.chests(_player).is_empty()
	var free := 0
	var goes := 0
	for slot: Inventory.Slot in _player.inventory.slots if visible else []:
		free += int(slot.is_empty())
		goes += int(Supplies.is_supply(slot.item))
	_dot.count = goes if free <= FEW else 0
