class_name BarrowSide
extends Node3D
## Cameretta di lato (docs/dungeon.md → «Le camerette»): una porta chiusa sul muro est o ovest e dietro qualcosa che non si sa. Aprirla è
## una scelta: la strada avanti non passa mai di qui. La monta `BarrowRoom` dalla pianta, la riempie `Barrow` con `fill`; i suoi nemici
## contano per la stanza solo da quando la porta si apre.

signal found                           ## porta aperta: la minimappa la aggiunge

enum Kind { TREASURE, AMBUSH, BOTH, SHRINE, BONES }

const ODDS: Dictionary[Kind, int] = {Kind.TREASURE: 28, Kind.AMBUSH: 20, Kind.BOTH: 27, Kind.SHRINE: 8, Kind.BONES: 17}
const WORN := 0.25                     ## quante volte il segno è illeggibile
const HEAL := 0.3                      ## quota della vita massima ridata dalla mano sulla lastra, una volta sola
const GRACE := 0.9                     ## secondi fra la porta aperta e il primo che si muove
const HAND := preload("res://assets/environment/barrow/barrow_door_sign_hand_v01.png")
const HAND_ICON := preload("res://assets/ui/icons/ui_take.tres")
const SCROLL := preload("res://assets/ui/icons/ui_saga.tres")
## Quello che ha inciso chi è rimasto chiuso qui: come combatte chi sta in fondo (docs/dungeon.md → «I re»).
const CLUES: Dictionary[StringName, String] = {
	&"place_barrow_hunter": "«Quando punta i piedi corre dritto. Mettigli una colonna davanti.»",
	&"place_barrow_smith": "«Il cerchio viene prima del martello. Esci dal cerchio.»",
	&"place_barrow_frost": "«Chi si ferma, gela. Non fermarti mai.»",
	&"place_barrow_nameless": "«Combatteva come me. Colpo per colpo.»",
}

var kind := Kind.BONES
var door := BarrowDoor.new()
var room: BarrowRoom
var heart := Vector3.ZERO              ## la casella `&` (stanza)
var middle := Vector3.ZERO             ## il centro di tutte le sue caselle (stanza)
var cover: MeshInstance3D              ## tetto nero finché è chiusa
var foes: Array[Node3D] = []
var bounty := {}                       ## oggetto → quantità del suo baule (tolti dagli altri bauli: `Barrow._set_aside`)
var clue := ""                         ## quello che ci si legge dove in fondo non c'è un re (CLUES): lo dice `Crypt`

var _asleep: Array = []                ## (nodo, gruppo) tolti dal gioco finché è chiusa
var _fires: Array[int] = []            ## punti luce della stanza che si accendono con lei
var _powers: Array[float] = []
var _clue := ""
var _player: Node3D


static func draw_kind(rng: RandomNumberGenerator) -> Kind:
	var total := 0
	for k in ODDS:
		total += ODDS[k]
	var roll := rng.randi_range(1, total)
	for k in ODDS:
		roll -= ODDS[k]
		if roll <= 0:
			return k
	return Kind.BONES


## Un posto nella cameretta: `from` = metri dal centro, via dalla porta e verso nord.
func nook(from: Vector2) -> Vector3:
	return middle + Vector3(signf(middle.x - door.position.x) * from.x, 0.0, -from.y)


func has_foes() -> bool:
	return kind in [Kind.AMBUSH, Kind.BOTH]


func has_bounty() -> bool:
	return kind in [Kind.TREASURE, Kind.BOTH]


## Dopo che `Barrow` ha messo dentro nemici e baule (figli di questo nodo): il resto, il segno, e si chiude.
func close_up(rng: RandomNumberGenerator, place: StringName) -> void:
	match kind:
		Kind.SHRINE:
			_shrine()
		Kind.BONES:
			_remains(rng)
			_clue = CLUES.get(place, clue)
	var truths: Array[StringName] = []
	if has_foes():
		truths.append(&"dead")
	if has_bounty():
		truths.append(&"hoard")
	if kind == Kind.SHRINE:
		truths.append(&"hand")
	var said: StringName = &"worn" if truths.is_empty() or rng.randf() < WORN else truths[rng.randi_range(0, truths.size() - 1)]
	door.on_floor = true
	door.tell(said, 0.0 if has_foes() and not has_bounty() else 0.32)
	door.unbar(true)
	door.opening.connect(_on_opening)
	door.opened.connect(_on_opened)
	_asleep = BarrowRoom.put_away(self)
	process_mode = Node.PROCESS_MODE_DISABLED
	visible = false


## Fuoco della cameretta: spento finché è chiusa, che la sua luce non passi i muri.
func add_fire(where: Vector3, power: float, size: Vector2, lift := 0.0) -> void:
	room.add_torch(where, 0.0, size, BarrowKit.torch, lift)
	_fires.append(room.powers.size() - 1)
	_powers.append(power)


func _on_opening() -> void:
	cover.queue_free()
	visible = true
	room.enemies.append_array(foes)        # da adesso contano
	found.emit()
	for k in _fires.size():
		await get_tree().create_timer(0.35, false).timeout
		room.light_flame(_fires[k], _powers[k])


func _on_opened() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	BarrowRoom.bring_back(_asleep)
	for foe in foes:
		foe.hold(GRACE)
		foe.wake(true)
	if not foes.is_empty():
		BarrowKit.sound(self, BarrowKit.WAKE, room.to_global(heart) + Vector3.UP, 1.0, 0.9)


## Una lastra con la mano incisa: chi ci posa la sua riprende fiato, una volta.
func _shrine() -> void:
	var stone := StaticBody3D.new()
	stone.set_meta(&"surface", &"stone")
	add_child(stone)
	stone.position = heart + Vector3(0.0, 0.0, -0.7)
	var model := BarrowKit.piece("stele")
	model.layers = 2
	stone.add_child(model)
	var mark := BarrowKit.carving(HAND, Vector2(0.72, 0.72))
	mark.position = Vector3(0.0, 1.16, 0.17)
	mark.set_instance_shader_parameter(&"light", 0.9)
	mark.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 0.9))
	mark.set_instance_shader_parameter(&"stays", 1.0)
	stone.add_child(mark)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.8, 0.5)
	shape.shape = box
	shape.position.y = 0.9
	stone.add_child(shape)
	var lamp := BarrowKit.piece("lamp_spike")
	lamp.layers = 2
	stone.add_child(lamp)
	lamp.position = Vector3(0.8, 0.0, 0.35)
	add_fire(stone.position + lamp.position + Vector3(0.008, 0.512, 0.058), 1.3, Vector2(0.14, 0.22))
	room.torches[-1] = stone.position + Vector3(0.8, 0.1775, 0.35)      # la luce da dov'era il fuoco per terra
	var use := Interactable.new()
	use.icon = HAND_ICON
	use.verb = "Posa la mano"
	use.push = true
	stone.add_child(use)
	use.used.connect(func(player: Node3D) -> void:
		use.active = false
		BarrowKit.glow(mark, 0.0, 2.5)
		BarrowKit.sound(self, BarrowKit.IGNITE, stone.global_position, -2.0, 0.6)
		var health := Health.of(player)
		var given := minf(health.max_health * HEAL, health.max_health - health.health)
		health.heal(given)
		DamageNumber.heal(self, player.global_position + Vector3.UP * 2.0, given))


## Ossa e basta, e nel buio qualche parola graffiata nel muro.
func _remains(rng: RandomNumberGenerator) -> void:
	for i in 2:
		var heap := MeshInstance3D.new()
		heap.mesh = BarrowKit.bones()
		heap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(heap)
		heap.position = heart + Vector3(rng.randf_range(-0.8, 0.8), 0.0, -0.6 + 1.1 * i)
		heap.rotation.y = rng.randf() * TAU
		heap.scale = Vector3.ONE * rng.randf_range(0.8, 1.0)


func _physics_process(_delta: float) -> void:
	if _clue == "":
		set_physics_process(false)
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player")
	elif BarrowTrap.flat(_player.global_position, room.to_global(heart)) < 1.7:
		GameEvents.notice.emit(SCROLL, "Graffiato nella pietra", _clue)
		_clue = ""
