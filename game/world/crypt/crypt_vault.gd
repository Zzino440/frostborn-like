class_name CryptVault
extends BarrowRoom
## L'ultima stanza di una cripta: la bara di un morto che ha ancora il suo nome (due bare, se sono gemelli). Chi si avvicina lo sveglia;
## caduto lui, il suo corredo sale dal pavimento, la porta in fondo si può aprire e la scala riporta alla luce.
## Nella pianta `R` è una bara che si apre; il resto come in ogni stanza dei tumuli.

signal fell

const WAKE := 7.2                      ## metri dalla bara a cui comincia

@export_multiline var plan_pair := ""  ## la stessa stanza per due

var dead := CryptDead.new()
var loot := {}                         ## oggetto → quantità del suo baule

var _lids: Array[MeshInstance3D] = []
var _coffins: Array[Vector3] = []
var door := BarrowDoor.new()           ## verso la luce: sbarrata finché chi ci sta non è caduto
var _started := false


## Prima di `build`: chi ci sta decide quante bare ci sono.
func prepare(who: CryptDeadData, data: CryptData, might: float) -> void:
	if who.attitude == CryptDeadData.Attitude.TWINS:
		plan = plan_pair
	add_child(dead)
	dead.setup(who, data, might)
	dead.fell.connect(_on_fell)


func build(seed_value: int, mirrored := false) -> void:
	super(seed_value, mirrored)
	add_child(door)
	door.position = at(exit_cell) + Vector3(0.0, 0.0, 1.0)
	door.tell(&"hand", 0.55)
	door.opening.connect(unveil)
	_coffins.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	_lids.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.x < b.position.x)


## Finché lui è in piedi (o dorme) la grata dietro si chiude.
func keeps_shut() -> bool:
	return dead.is_up()


func _furnish(cell: Vector2i) -> void:
	if cells[cell] != "R":
		super(cell)
		return
	var c := at(cell)
	add_piece("sarcophagus", c)
	for side in [-1.0, 1.0]:           # aperta si aggira: due sponde basse lasciano uscire chi ci sta
		_block(c + Vector3(0.66 * side, 0.0, 0.0), Vector3(0.24, 1.6, 2.6))
	var lid := BarrowKit.piece("lid")
	lid.layers = 2
	add_child(lid)
	lid.position = c + Vector3.UP * 0.85
	_lids.append(lid)
	_coffins.append(c)


func _physics_process(_delta: float) -> void:
	if _started:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player and Health.of(player).is_alive() and _coffins.any(func(c: Vector3) -> bool:
			return BarrowTrap.flat(player.global_position, to_global(c)) < WAKE):
		_started = true
		GameEvents.announced.emit(dead.who.title, dead.who.line)
		for i in _coffins.size():
			_open(i)
			await _wait(0.9)


func _open(i: int) -> void:
	await open_coffin(_lids[i], _coffins[i])
	await _wait(0.2)
	await climb_out(dead.bodies[i], _coffins[i])
	dead.start(i)


func _on_fell() -> void:
	fell.emit()
	await _wait(1.4)
	var lamp := BarrowKit.lamp(6.0)        # quelle che seguono il PG non arrivano fin lì
	add_child(lamp)
	var where := Vector3(0.0, 0.0, _coffins[0].z + 2.4)
	lamp.position = where + Vector3(0.0, 2.6, 1.0)
	create_tween().tween_property(lamp, ^"light_energy", 2.0, 1.5)
	var chest := CHEST.instantiate()
	BarrowKit.dress_chest(chest)
	_raise(chest, where, 0.0)
	chest.fill(loot)
	await _wait(1.0)
	door.unbar()
