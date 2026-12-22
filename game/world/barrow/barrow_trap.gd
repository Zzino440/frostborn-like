class_name BarrowTrap
extends Node3D
## Base delle trappole dei tumuli (docs/dungeon.md → «Trappole»): si vedono sempre prima, tolgono un sesto della vita e fanno male
## anche ai nemici (portarceli sopra è una buona idea). Difesa e vestiti non contano: è una quota della vita, non un colpo.

const SHARE := 0.17                    ## quota della vita massima tolta al PG
const ENEMY_SHARE := 0.45              ## quota tolta a un nemico (i re la sentono appena)

var room: BarrowRoom
var player: Node3D


static func hurt(body: Node3D, from: Vector3, share := SHARE) -> void:
	var health := Health.of(body)
	if health == null or not health.is_alive():
		return
	if not body.is_in_group(&"player"):
		share = ENEMY_SHARE
	health.damage(health.defense + health.max_health * share / (1.0 - minf(health.damage_reduction, Health.MAX_REDUCTION)), from)


## Chi può farsi male adesso: il PG e i nemici della stanza, vivi. `test.call(corpo) -> bool` dice chi è dentro.
func strike(test: Callable, from: Vector3) -> void:
	if player and test.call(player):
		hurt(player, from)
	for enemy in room.enemies:
		if is_instance_valid(enemy) and Health.of(enemy).is_alive() and test.call(enemy):
			hurt(enemy, from)


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
