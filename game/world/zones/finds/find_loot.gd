extends "res://game/world/ruins/ruin_chest.gd"
## Roba da prendere in un imprevisto (viandante, carcassa, nascondiglio; docs/world.md → «Imprevisti»). Si riempie da
## sola: un giro della tabella dei bauli di questa terra (`from_land`) più le sue voci. Per il resto è un baule di rovina.

@export var from_land := true
@export var items: Array[ItemData] = []
@export var counts: Array[Vector2i] = []
@export var odds := PackedFloat32Array()
@export var bird: PackedScene          ## corvo che ci gira sopra e grida: si nota da lontano, e di notte ci arde un fuoco azzurro (null = niente)


func _ready() -> void:
	super()
	var props := get_parent().get_parent() as ZoneProps
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var loot := ZoneProps.roll(rng, props.chest_items, props.chest_counts, props.chest_odds) if from_land else {}
	loot.merge(ZoneProps.roll(rng, items, counts, odds))
	fill(loot)
	if bird:
		var crow := bird.instantiate() as Crow
		crow.circle_radius = Vector2(2.4, 3.2)
		crow.circle_height = Vector2(3.4, 4.2)
		crow.caw_pause = Vector2(3.0, 6.0)
		add_child(crow)
		crow.circle(global_position)
		var flame := GraveFire.new()
		flame.position.y = 0.3
		add_child(flame)
