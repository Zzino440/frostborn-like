class_name Health
extends Node
## Vita di qualunque cosa si possa colpire (manichino, mostri, più avanti il PG): basta un figlio `Health`
## sul corpo con la collisione. Melee lo trova con `Health.of(collider)`. Chi lo possiede reagisce ai segnali.

signal damaged(amount: float, from: Vector3)  ## from = posizione di chi colpisce
signal died

@export var max_health := 100.0

var health := max_health


func _ready() -> void:
	health = max_health


func is_alive() -> bool:
	return health > 0.0


func damage(amount: float, from := Vector3.ZERO) -> void:
	if not is_alive() or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, from)
	if health == 0.0:
		died.emit()


func reset() -> void:
	health = max_health


## Il componente Health di un nodo colpibile (null = non si può danneggiare).
static func of(node: Node) -> Health:
	return node.get_node_or_null(^"Health") as Health if node else null
