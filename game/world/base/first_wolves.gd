extends Node
## I primi lupi (docs/progression.md → «Tabella di marcia»): una partita nuova comincia in pace. I lupi della base restano
## lontani finché il PG non ha un'arma; alla prima si sente un ululato e vengono a cercarlo, prima uno e poi l'altro.
## Chi carica una partita e un'arma ce l'ha già li trova al loro posto, come sempre.

const HOWL := preload("res://game/world/enemies/sounds/wolf_howl.tres")
const ICON := preload("res://assets/third_party/game_icons/wolf_howl.svg")
const HOWL_AFTER := 5.0                ## dall'arma in mano all'ululato (s)
const RUN_AFTER := 3.0                 ## dall'ululato alla corsa del primo
const SECOND_AFTER := 45.0             ## l'altro arriva quando il primo cade, o dopo questi secondi
const YOUNG := 0.5                     ## i primi due sono giovani: vita e danni (il PG è ancora senza vestiti)
const BREATH := 20.0                   ## caduto il primo, si riprende fiato: al massimo questi secondi…
const BREATH_HEALTH := 0.7             ## …o finché la vita non torna a questa quota

@export var enemies: Node3D

var _away: Array[Enemy] = []
var _coming := false
var _player: Node
var _timer := Timer.new()              ## figlio di questo nodo: se si lascia la base mentre arrivano, l'attesa finisce con lei


func _ready() -> void:
	_timer.one_shot = true
	add_child(_timer)
	_send_away.call_deferred()         # dopo GameMap, che rimette i nemici come nel salvataggio


func _send_away() -> void:
	_player = get_tree().get_first_node_in_group(&"player")
	if not _player or _armed():
		return
	for enemy in enemies.get_children():
		if enemy is Enemy and enemy.state != Enemy.State.DEAD and not enemy.is_queued_for_deletion():
			_away.append(enemy)
			enemies.remove_child(enemy)
	if not _away.is_empty():
		_player.inventory.changed.connect(_look)


## Tornano al loro posto, tranquilli.
func bring_back() -> void:
	for enemy in _away:
		enemies.add_child(enemy)
	_away.clear()


func _armed() -> bool:
	var held: ItemData = _player.held
	return (held and held.kind == ItemData.Kind.WEAPON) or _player.inventory.slots.any(func(slot: Inventory.Slot) -> bool:
		return not slot.is_empty() and slot.item.kind == ItemData.Kind.WEAPON)


func _look() -> void:
	if _coming or _away.is_empty() or not is_instance_valid(enemies) or not _armed():   # coi cheat i nemici si rifanno
		return
	_coming = true
	_timer.start(HOWL_AFTER)
	await _timer.timeout
	_howl()
	GameEvents.notice.emit(ICON, "Un ululato", "I lupi ti hanno sentito e arrivano. Tieni l'arma pronta")
	_timer.start(RUN_AFTER)
	await _timer.timeout
	var pack := _away.duplicate()
	bring_back()
	pack = pack.filter(func(wolf: Variant) -> bool: return is_instance_valid(wolf))
	for wolf: Enemy in pack:
		wolf.be_worth(YOUNG)
		wolf.health.display_name = "Lupo giovane"
	for i in pack.size():
		if not is_instance_valid(pack[i]):     # abbattuto e sparito mentre si aspettava l'altro
			continue
		var wolf: Enemy = pack[i]
		wolf.hunt()
		if i == pack.size() - 1:
			return
		var waited := 0.0
		while waited < SECOND_AFTER and is_instance_valid(wolf) and wolf.state != Enemy.State.DEAD:
			_timer.start(0.5)
			await _timer.timeout
			waited += 0.5
		waited = 0.0
		while waited < BREATH and is_instance_valid(_player) and _player.health.health < _player.health.max_health * BREATH_HEALTH:
			_timer.start(0.5)
			await _timer.timeout
			waited += 0.5


func _howl() -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = HOWL
	voice.bus = &"SFX"
	voice.unit_size = 14.0
	voice.finished.connect(voice.queue_free)
	enemies.add_child(voice)
	voice.global_position = _away[0].home
	voice.play()


## Mappa chiusa coi lupi ancora lontani: non sono figli di nessuno.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for enemy in _away:
			if is_instance_valid(enemy):
				enemy.free()
