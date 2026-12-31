class_name CryptVault
extends BarrowRoom
## L'ultima stanza di una cripta: la bara di un morto che ha ancora il suo nome (due bare, se sono gemelli). Chi si avvicina lo sveglia;
## caduto lui, il suo corredo sale dal pavimento, la porta in fondo si può aprire e la scala riporta alla luce.
## Ogni corpo ha la sua (`Crypt.VAULTS`): entrando si capisce di chi è prima che si alzi.
## Nella pianta `R` è una bara che si apre, `W` una casella col muro a cui è appeso qualcosa (`on_walls`); il resto come in ogni stanza dei tumuli.

signal fell

const WAKE := 7.2                      ## metri dalla bara a cui comincia

@export_multiline var plan_pair := ""  ## la stessa stanza per due
@export var on_walls: Array[StringName] = []   ## i pezzi appesi ai muri delle caselle `W`, uno dopo l'altro
@export var dressing: Dictionary[StringName, float] = {}       ## i pesi dell'arredo della terra che qui cambiano (BarrowData.dressing): 0 = in questa tomba non ci sta

var dead := CryptDead.new()
var loot := {}                         ## oggetto → quantità del suo baule
var worn := {}                         ## e quanto è già consumato quello che si consuma (RuinChest.fill)

var _coffins: Array[BarrowCoffin] = []
var door := BarrowDoor.new()           ## verso la luce: sbarrata finché chi ci sta non è caduto
var _started := false


## Prima di `build`: chi ci sta decide quante bare ci sono.
func prepare(who: CryptDeadData, data: CryptData, might: float) -> void:
	if who.attitude == CryptDeadData.Attitude.TWINS and plan_pair:
		plan = plan_pair
	add_child(dead)
	dead.setup(who, data, might)
	dead.fell.connect(_on_fell)


func build(seed_value: int, mirrored := false) -> void:
	var land := BarrowKit.look.dressing
	BarrowKit.look.dressing = land.merged(dressing, true)
	super(seed_value, mirrored)
	BarrowKit.look.dressing = land
	add_child(door)
	door.position = at(exit_cell) + Vector3(0.0, 0.0, 1.0)
	door.tell(&"hand", 0.55)
	door.opening.connect(unveil)
	_coffins.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.x < b.position.x)
	for i in mini(_coffins.size(), dead.bodies.size()):      # senza `prepare` la stanza si monta vuota (prove)
		if i == 0 and dead.bodies[i] is Bound:
			_coffins[i].scale.x = -1.0         # uno è lo specchio dell'altro: i coperchi cadono in fuori, in mezzo c'è la catena
		_coffins[i].lay(dead.bodies[i])


## Finché lui è in piedi (o dorme) la grata dietro si chiude.
func keeps_shut() -> bool:
	return dead.is_up()


func _furnish(cell: Vector2i) -> void:
	if cells[cell] != "R":
		super(cell)
		return
	_coffins.append(BarrowCoffin.place(self, at(cell)))


## Dove c'è appeso qualcosa il muro è liscio: massi e pietre sporgenti ci passerebbero attraverso.
func _wall(cell: Vector2i, side: Vector2i) -> void:
	if cells[cell] != "W" or side == SOUTH or cells[cell + side] != "#":
		super(cell, side)
		return
	add_wall(_bare(cell, side, "W"), _span(cell, side), cell, side)
	add_wall(on_walls[spot("W").find(cell) % on_walls.size()], wall_at(cell, side), cell, side)


func _physics_process(_delta: float) -> void:
	if _started:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player and Health.of(player).is_alive() and _coffins.any(func(c: BarrowCoffin) -> bool:
			return BarrowTrap.flat(player.global_position, c.global_position) < WAKE):
		_started = true
		GameEvents.announced.emit(dead.who.title, dead.who.line)
		for i in _coffins.size():
			_open(i)
			await _wait(0.9)


func _open(i: int) -> void:
	_coffins[i].kindled.connect(gasp)
	await _coffins[i].stir()
	await _coffins[i].open()
	dead.start(i)


func _on_fell() -> void:
	fell.emit()
	await _wait(1.4)
	var lamp := BarrowKit.lamp(6.0)        # quelle che seguono il PG non arrivano fin lì
	add_child(lamp)
	var where := Vector3(0.0, 0.0, _coffins[0].position.z + 2.4)
	lamp.position = where + Vector3(0.0, 2.6, 1.0)
	create_tween().tween_property(lamp, ^"light_energy", 2.0, 1.5)
	var chest := CHEST.instantiate()
	BarrowKit.dress_chest(chest)
	_raise(chest, where, 0.0)
	chest.fill(loot, worn)
	await _wait(1.0)
	door.unbar()
