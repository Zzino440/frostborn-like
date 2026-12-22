class_name GardenLook
extends Node3D
## Le piante dell'orto (docs/gameplay.md → «La casa che lavora»): una per solco, dal germoglio alla pianta piena secondo
## Garden.grown. Si vedono le bacche solo quando ce n'è almeno una da raccogliere. Il conto è di Garden: qui si guarda e basta,
## quando cambia qualcosa e ogni TICK s, perché fra un pezzo e l'altro la pianta cresce ancora.

const TICK := 10.0
const SPOT := 0.37                 ## distanza dei solchi dal centro (tools/blender/make_homestead.py)
const SOIL := 0.155                ## cima del cumulo
const SPROUT := 0.2                ## grandezza del germoglio
const THIN := 0.3                  ## una pianta più stretta di così (m) si mette a ciuffo di CLUMP
const CLUMP := 5
const BUSH_SIZE := 1.22            ## quanto si vede più grande di PlantData.full_scale: alla camera del gioco (12,5 m) si deve contare
const CLUMP_SIZE := 1.5
const GROW := 0.6                  ## secondi del cambio di grandezza
const FRUIT := "berr"              ## nel nome della mesh: i frutti

@onready var _garden: Garden = get_parent()

var _shown: Array[PlantData] = [null, null, null, null]
var _spots: Array[Node3D] = [null, null, null, null]


func _ready() -> void:
	if _garden.collision_layer == 0:   # il fantasma della Costruzione: solo cornice e terra
		return
	_garden.changed.connect(_show)
	var tick := Timer.new()
	tick.wait_time = TICK
	tick.autostart = true
	tick.timeout.connect(_show)
	add_child(tick)
	_show()


func _show() -> void:
	for i in Garden.PLOTS:
		var plant := _garden.plants[i]
		if plant != _shown[i]:
			_shown[i] = plant
			if _spots[i]:
				_spots[i].queue_free()
			_spots[i] = _planted(i, plant) if plant else null
		if not plant:
			continue
		for fruit in _spots[i].find_children("*%s*" % FRUIT, "MeshInstance3D", true, false):
			fruit.visible = _garden.output.inventory.slots[i].quantity > 0
		var size := Vector3.ONE * lerpf(SPROUT, plant.full_scale * (CLUMP_SIZE if _is_thin(plant, _spots[i].get_child(0)) else BUSH_SIZE), _garden.grown(i))
		if not _spots[i].scale.is_equal_approx(size):
			create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_spots[i], ^"scale", size, GROW)


## La pianta in mezzo al suo cumulo, girata ogni volta in un modo diverso ma sempre lo stesso per quel solco.
func _planted(i: int, plant: PlantData) -> Node3D:
	var spot := Node3D.new()
	spot.position = Vector3(SPOT if i % 2 else -SPOT, SOIL, SPOT if i > 1 else -SPOT)
	spot.scale = Vector3.ONE * SPROUT * 0.5
	add_child(spot)
	var one := plant.model.instantiate() as Node3D
	var many := CLUMP if _is_thin(plant, one) else 1
	for k in many:
		var piece := one if k == 0 else plant.model.instantiate() as Node3D
		var turn := i * 1.9 + k * TAU / many
		piece.rotation.y = turn * 1.7
		if many > 1:
			piece.position = Vector3(cos(turn), 0.0, sin(turn)) * 0.13
			piece.scale = Vector3.ONE * (1.0 - 0.07 * k)
		spot.add_child(piece)
	return spot


func _is_thin(plant: PlantData, one: Node) -> bool:
	var mesh := one.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	return mesh.mesh.get_aabb().size.x * plant.full_scale < THIN
