extends StaticBody3D
## Vecchio fuoco spento (docs/world.md → «Imprevisti»): si riaccende con un po' di legna. Acceso scioglie il gelo
## (BitingCold), tiene lontano il branco per un po' (Hunt) e a chi ci si ferma accanto dà «Riposato» per qualche minuto, meno
## del focolare di casa. In una terra che è sua (Notches) il PG lo trova già acceso (`lit`, find_fire_lit.tscn).

const WOOD := preload("res://data/items/resources/res_wood_base.tres")
const ICON := preload("res://assets/third_party/game_icons/campfire.svg")
const COST := 2
const NEAR := 3.0                      ## metri dal fuoco
const SIT := 3.0                       ## secondi fermi accanto prima di sentirsi riposati
const RESTED := &"rested"              ## lo stesso effetto del focolare: si rinnova, non si somma
const MINUTES := 4
const HEALING := 0.5
const GLOW := 1.2                      ## luce del fuoco: sulla neve basta poca
const KEEPS_OFF := 120.0               ## secondi in più prima che arrivi il branco

@export var lit := false

var _player: Node3D
var _still := 0.0

@onready var _fire: Node3D = $Fire
@onready var _flame: Fire = $Fire/Flame
@onready var _use: Interactable = $Loot


func _ready() -> void:
	if lit:
		_use.active = false
		_player = get_tree().get_first_node_in_group(&"player")
		set_process(_player != null)
		return
	_fire.remove_from_group(BitingCold.FIRES)
	_flame.burn(0.0)
	_fire.get_node(^"Light").visible = false
	_use.used.connect(_on_used)
	set_process(false)


func _on_used(player: Node3D) -> void:
	var missing: int = COST - player.inventory.get_item_count(WOOD)
	if missing > 0:
		GameEvents.notice.emit(WOOD.icon, "Serve della legna", "%d pezzi per riaccenderlo" % COST)
		return
	player.inventory.remove_item(WOOD, COST)
	_use.active = false
	_player = player
	_fire.add_to_group(BitingCold.FIRES)
	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_method(_flame.burn, 0.05, 1.0, 0.7)
	var light: Light3D = _fire.get_node(^"Light")
	light.visible = true
	light.light_energy = 0.0
	rise.tween_property(light, ^"light_energy", GLOW, 0.7)
	set_process(true)
	var hunt := get_tree().get_first_node_in_group(Hunt.GROUP) as Hunt
	if hunt:
		hunt.hold_off(KEEPS_OFF)
		GameEvents.notice.emit(ICON, "Il fuoco arde", "Il branco ne ha paura: %d minuti in più" % roundi(KEEPS_OFF / 60.0))


func _process(delta: float) -> void:
	var near: bool = _player.global_position.distance_to(global_position) < NEAR and _player.velocity.length_squared() < 0.1
	_still = _still + delta if near else 0.0
	if _still < SIT:
		return
	set_process(false)   # una volta sola: è un fuoco di passaggio
	for buff in _player.stats.buffs():
		if buff.id == RESTED and buff.time_left > MINUTES * 60.0:
			return
	_player.stats.add_buff(RESTED, "Riposato", ICON, [StatModifier.make(StatModifier.Stat.HEALING, HEALING)] as Array[StatModifier], MINUTES * 60.0)
	GameEvents.notice.emit(ICON, "Riposato", "%s per %d minuti" % [StatModifier.describe(StatModifier.Stat.HEALING, HEALING), MINUTES])
