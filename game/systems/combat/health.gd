class_name Health
extends Node
## Vita di qualunque cosa si possa colpire (manichino, mostri, più avanti il PG): basta un figlio `Health`
## sul corpo con la collisione. Melee lo trova con `Health.of(collider)`. Chi lo possiede reagisce ai segnali.

signal damaged(amount: float, from: Vector3)  ## from = posizione di chi colpisce
signal died
signal avoided                                ## un colpo è arrivato e non ha fatto niente (`invulnerable`)
signal health_changed(health: float, max_health: float)  ## dopo ogni colpo o reset (barra della vita)

const MAX_REDUCTION := 0.75            ## la riduzione danni non supera il 75%, qualunque cosa si indossi
const MAX_FROST := 0.5                 ## il gelo non prende più di metà della vita massima: da solo non uccide mai

@export var max_health := 100.0
## Protezione di chi lo possiede (per il PG: dall'equipaggiamento). 0 = colpo pieno.
## Danno subito = max(1, (colpo − defense) × (1 − min(damage_reduction, MAX_REDUCTION))).
@export var defense := 0.0
@export var damage_reduction := 0.0
## Nome sopra la barra quando è il bersaglio (vuoto = non si aggancia: il PG). Chi ha un nome sta nel gruppo
## `targets`, dove il tocco sullo schermo lo cerca (Targeting).
@export var display_name := ""
@export var bar_height := 2.2          ## metri sopra la base del corpo dove sta la barra della vita
## Non fa male a nessuno (manichino): si aggancia da solo soltanto con un'arma in mano e senza nemici veri a tiro. Col tocco sempre.
@export var harmless := false

var health := max_health
var invulnerable := false              ## nessun danno (scudo d'ingresso del PG nelle zone, schivata)
var attacker: Node3D                   ## chi ha dato l'ultimo colpo, se si sa
var guard := Callable()                ## func(amount: float) -> float: quanto del colpo passa dopo la protezione (rune, galdr)
var last_stand := Callable()           ## func() -> bool: vero = il colpo mortale lascia in piedi con un punto di vita (Perthro)
## Gelo dei luoghi freddi (docs/progression.md → «Le terre»): frazione della vita massima, dal fondo della barra, che non si può usare finché
## non ci si scalda. Toglie la vita che ci sta sopra ma non uccide.
var frost := 0.0:
	set(value):
		value = clampf(value, 0.0, MAX_FROST)
		if is_equal_approx(value, frost):
			return
		frost = value
		if is_alive():
			health = clampf(health, 0.0, limit())
		health_changed.emit(health, max_health)


func _ready() -> void:
	health = max_health
	if display_name != "":
		get_parent().add_to_group(Targeting.GROUP)


func is_alive() -> bool:
	return health > 0.0


## `from` = da dove arriva il colpo, `by` = chi l'ha dato (per rispondergli: runa Hagalaz).
func damage(amount: float, from := Vector3.ZERO, by: Node3D = null) -> void:
	if not is_alive() or amount <= 0.0:
		return
	if invulnerable:
		avoided.emit()
		return
	attacker = by
	amount = maxf(1.0, (amount - defense) * (1.0 - minf(damage_reduction, MAX_REDUCTION)))
	if guard.is_valid():
		amount = maxf(1.0, guard.call(amount))
	if amount >= health and last_stand.is_valid() and last_stand.call():
		amount = health - 1.0
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, from)
	health_changed.emit(health, max_health)
	if health == 0.0:
		died.emit()


## Cura (cibo, unguenti, rune): non oltre il massimo (meno il gelo), niente da morto.
func heal(amount: float) -> void:
	if not is_alive() or amount <= 0.0 or health >= limit():
		return
	health = minf(health + amount, limit())
	health_changed.emit(health, max_health)


## Fin dove la vita può risalire adesso: il massimo meno la parte gelata.
func limit() -> float:
	return max_health * (1.0 - frost)


## Cambia la vita massima. La vita resta com'è, tagliata al limite nuovo: togliere e rimettere un vestito non cura.
## `add_gained` = i punti in più arrivano pieni: solo per ciò che cresce per sempre (un livello).
func set_max(value: float, add_gained := false) -> void:
	value = maxf(value, 1.0)
	if is_equal_approx(value, max_health):
		return
	var gained := maxf(value - max_health, 0.0) if add_gained else 0.0
	max_health = value
	if is_alive():
		health = clampf(health + gained, 1.0, limit())
	health_changed.emit(health, max_health)


func reset() -> void:
	frost = 0.0
	health = max_health
	health_changed.emit(health, max_health)


## Il componente Health di un nodo colpibile (null = non si può danneggiare).
static func of(node: Node) -> Health:
	return node.get_node_or_null(^"Health") as Health if node else null
