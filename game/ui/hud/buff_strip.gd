extends HBoxContainer
## Effetti attivi sotto la vita (cibo, galdr, rune): icona tonda con l'anello che si consuma e il tempo che resta, al massimo
## MOST. Si rifà quando un effetto parte o finisce, i tempi si aggiornano quattro volte al secondo.

const MOST := 6
const TICK := 0.25

var _stats: PlayerStats
var _chips: Array[BuffChip] = []


func _ready() -> void:
	add_theme_constant_override(&"separation", 8)
	for i in MOST:
		var chip := BuffChip.new()
		chip.hide()
		add_child(chip)
		_chips.append(chip)
	var tick := Timer.new()
	tick.wait_time = TICK
	tick.autostart = true
	tick.timeout.connect(func() -> void:
		for chip in _chips:
			chip.tick())
	add_child(tick)


func bind(player: Node) -> void:
	_stats = player.stats
	_stats.buffs_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var buffs := _stats.buffs()
	for i in MOST:
		_chips[i].put(buffs[i] if i < buffs.size() else null)
