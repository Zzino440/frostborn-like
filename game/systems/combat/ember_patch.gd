class_name EmberPatch
extends Node3D
## Le braci che il terzo colpo di un'arma lascia a terra (AttackData.embers, il martello di Ketill: docs/combat.md → «Schianti»):
## a ogni TICK bruciano i nemici che ci stanno sopra. Il PG non si fa male. Niente cerchio: quello vuol dire pericolo (Telegraph).

const RADIUS := 1.7                    ## come le braci di Ketill
const TICK := 0.8                      ## secondi fra una bruciatura e l'altra: ognuna ha il suo numero e il suo lamento
const TICKS := 3                       ## si spengono prima del terzo colpo dopo: non si sommano mai
const SOUND := preload("res://game/world/enemies/sounds/fire_burst.tres")

var _burn := Callable()


## `burn.call(foe: Health)` a ogni bruciatura, per ognuno.
static func light(player: Node3D, at: Vector3, burn: Callable) -> EmberPatch:
	var me := EmberPatch.new()
	me._burn = burn
	me.position = (player.get_parent() as Node3D).to_local(at)
	player.get_parent().add_child(me)
	var fire := Blaze.new()
	fire.position = me.position
	player.get_parent().add_child(fire)
	fire.spread(Vector3.BACK, RADIUS, 360.0, 0.2, me)
	player.sound_at(SOUND, at, -8.0)
	return me


func _ready() -> void:
	for i in TICKS:
		await get_tree().create_timer(TICK, false, true).timeout
		if not is_inside_tree():
			return
		for body: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP):
			var foe := Health.of(body)
			if foe and foe.is_alive() and not Targeting.is_stranger(foe) and Melee.gap(body, global_position) <= RADIUS:
				_burn.call(foe)
	queue_free()
