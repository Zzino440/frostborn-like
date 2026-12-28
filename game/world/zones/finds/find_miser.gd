extends StaticBody3D
## Un draugr solo accanto alla sua tomba aperta: più duro degli altri, si è portato via l'argento del re (docs/world.md →
## «Imprevisti»). Lo mette ZoneProps al posto di uno dei nemici di oggi (`guest`).

const SILVER := preload("res://data/items/resources/res_silver_barrow.tres")
const TOUGHER := 1.7                   ## vita e Fama rispetto agli altri
const SCENES := {                      ## per PlaceData.Difficulty
	PlaceData.Difficulty.EASY: "res://game/world/enemies/draugr.tscn",
	PlaceData.Difficulty.MEDIUM: "res://game/world/enemies/draugr_axe.tscn",
	PlaceData.Difficulty.HARD: "res://game/world/enemies/draugr_frost.tscn",
}


func guest(place: PlaceData) -> Node3D:
	var ring := place.difficulty if place else PlaceData.Difficulty.EASY
	var enemy: Node3D = load(SCENES[ring]).instantiate()
	var data: Resource = enemy.data.duplicate()
	data.display_name = "Draugr avaro"
	data.max_health = roundf(data.max_health * TOUGHER)
	data.fame = roundi(data.fame * TOUGHER)
	data.drops = data.drops.duplicate()
	data.drops[SILVER] = data.drops.get(SILVER, 0) + maxi(ring - 1, 1) + randi_range(0, 1)
	enemy.data = data
	return enemy
