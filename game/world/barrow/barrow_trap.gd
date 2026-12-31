class_name BarrowTrap
extends Node3D
## Base delle trappole dei tumuli (docs/dungeon.md → «Trappole»): si vedono sempre prima, tolgono un sesto della vita e fanno male
## anche ai nemici (portarceli sopra è una buona idea). Difesa e vestiti non contano: è una quota della vita, non un colpo.

const SHARE := 0.17                    ## quota della vita massima tolta al PG
const FOE_SHARES: Array[float] = [0.45, 0.2, 0.05, 0.05]       ## e a un nemico, per grado (EnemyData.Rank): tre passaggi un comune, cinque un forte, un re quasi niente

const HEARD := 9.0                     ## metri dal PG oltre i quali una trappola non si sente

var room: BarrowRoom
var player: Node3D


static func hurt(body: Node3D, from: Vector3, share := SHARE) -> void:
	var health := Health.of(body)
	if health == null or not health.is_alive():
		return
	if not body.is_in_group(&"player"):
		share = _foe_share(body)
	health.damage(health.defense + health.max_health * share / (1.0 - minf(health.damage_reduction, Health.MAX_REDUCTION)), from)


static func _foe_share(body: Node3D) -> float:
	var data: EnemyData = body.get(&"data")
	return FOE_SHARES[data.rank if data else EnemyData.Rank.COMMON]


## Chi può farsi male adesso: il PG e i nemici svegli. `test.call(corpo) -> bool` dice chi è dentro.
func strike(test: Callable, from: Vector3) -> void:
	if player and test.call(player):
		hurt(player, from)
	strike_foes(test, from)


## Solo i nemici: quelli della stanza e quelli venuti da un'altra dietro al PG.
func strike_foes(test: Callable, from: Vector3) -> void:
	for enemy: Node3D in get_tree().get_nodes_in_group(Targeting.GROUP):
		if test.call(enemy):
			hurt(enemy, from)


## Quanti dB togliere al suono di una trappola in `at`; -INF = non farla suonare. La distanza è dal PG: Godot ascolta dalla camera,
## a 12,5 m da lui, e da lì una trappola accanto e una in fondo al corridoio hanno quasi lo stesso volume.
func hush(at: Vector3) -> float:
	var away := flat(player.global_position, at) if player else INF
	return -16.0 * away / HEARD if away < HEARD else -INF


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
