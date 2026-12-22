class_name BitingCold
extends Node
## Il freddo che morde (nodo `Cold` delle terre fredde: Picchi di ferro, un poco la Foresta morta; docs/world.md → «Il gelo»).
## Coi minuti una parte della vita gela (Health.frost): non uccide, ma non torna finché non ci si scalda. Lo tengono fuori i
## vestiti caldi (StatModifier.WARMTH), lo sciolgono un fuoco acceso (gruppo FIRES) e i cibi caldi (ItemData.thaw).
## Quanto morde lo dice il luogo (PlaceData.cold → Seasons.frost_at). Lasciando la terra il gelo se ne va.

const FIRES := &"warm_fires"           ## fuochi accesi di una zona: accanto ci si scalda
const FIRE_REACH := 3.5                ## metri dal fuoco
const FIRE_THAW := 0.05                ## frazione della vita che si scioglie in un secondo accanto al fuoco
const WARM_ENOUGH := 50.0              ## punti di calore che tengono fuori tutto il gelo dove `cold` è 1 (in proporzione altrove)
const TICK := 0.5
const WARN_AT := 0.25                  ## gelo oltre il quale arriva l'avviso, una volta a visita
const ICON := preload("res://assets/third_party/game_icons/thermometer_cold.svg")

var _player: Node3D
var _bite := 0.0                       ## frazione della vita gelata in un secondo, senza vestiti caldi
var _cold := 0.0
var _in := TICK
var _warned := false


func _ready() -> void:
	var props := get_parent().get_node(^"Props") as ZoneProps
	if props.place:                    # null nelle prove che caricano la zona da sola
		_cold = props.place.cold
		_bite = Seasons.frost_at(props.place)
	_player = get_tree().get_first_node_in_group(&"player") as Node3D
	set_process(_player != null and _bite > 0.0)


func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.health.frost = 0.0


func _process(delta: float) -> void:
	_in -= delta
	if _in > 0.0:
		return
	_in += TICK
	var health: Health = _player.health
	if not health.is_alive() or health.invulnerable:
		return
	if _by_fire():
		health.frost -= FIRE_THAW * TICK
		return
	health.frost += _bite * (1.0 - warmth()) * TICK
	if health.frost > 0.0 and Progress.first("cold"):
		GameEvents.announced.emit("Il freddo morde", "La vita gelata torna solo accanto a un fuoco o con un cibo caldo")
	if health.frost >= WARN_AT and not _warned:
		_warned = true
		GameEvents.notice.emit(ICON, "Stai gelando", "Cerca un fuoco, o vestiti più pesanti")


## Quanto gelo tengono fuori i vestiti di adesso, 0–1.
func warmth() -> float:
	return clampf(_player.stats.value(StatModifier.Stat.WARMTH) / (WARM_ENOUGH * _cold), 0.0, 1.0)


func _by_fire() -> bool:
	for fire: Node3D in get_tree().get_nodes_in_group(FIRES):
		if fire.global_position.distance_squared_to(_player.global_position) < FIRE_REACH * FIRE_REACH:
			return true
	return false
