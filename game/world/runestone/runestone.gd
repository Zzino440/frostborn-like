class_name Runestone
extends StaticBody3D
## Pietra runica di Ásta (docs/progression.md → «La storia»): le rune respirano finché non la si legge, poi un lampo e
## restano appena accese. Nelle terre ce n'è una non letta a uscita (Saga la mette fra i luoghi della zona, ZoneRules);
## `stone` vuota = quella che la Saga ha scelto adesso.
## La pietra di casa (`stone` con `place` = la base) fa anche da trespolo: quando i corvi hanno portato una richiesta nuova
## uno ci sta posato sopra, e usandola si aprono le richieste. A storia finita ci si legge il proprio nome.

const CROW := preload("res://game/world/crow/crow.tscn")
const PERCH_TOP := Vector3(0.0, 1.84, -0.03)     ## cima della lastra
const GLOW_NEW := 1.15
const GLOW_READ := 0.22
const GLOW_FLASH := 3.6

@export var stone: StoneData

var _raven: Crow
var _named_read := false                         ## il nome inciso è già stato letto da quando la mappa è caricata

@onready var _use: Interactable = $Loot
@onready var _slab: MeshInstance3D = $Model.find_child("Stone") as MeshInstance3D


func _ready() -> void:
	if not stone:
		stone = Saga.stone_here()
	_use.used.connect(_on_used)
	_glow(GLOW_NEW if _is_new() else GLOW_READ)
	if _is_home():
		Saga.ravens.changed.connect(_refresh_raven)
		Saga.changed.connect(_refresh)
		_refresh_raven()
	_refresh()


func _is_home() -> bool:
	return stone != null and stone.place == Saga.HOME


func _is_new() -> bool:
	return stone != null and (not stone.id in Saga.stones or (_is_home() and Saga.hero_name != "" and not _named_read))


func _refresh() -> void:
	_use.active = _is_new() or (_is_home() and Saga.ravens.is_open())
	if _is_home() and _is_new():
		_glow(GLOW_NEW)


func _glow(value: float) -> void:
	_slab.set_instance_shader_parameter(&"glow", value)


func _on_used(_player: Node3D) -> void:
	if _is_new():
		_named_read = Saga.hero_name != ""
		create_tween().tween_method(_glow, GLOW_FLASH, GLOW_READ, 2.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		Saga.read_stone(stone)
		Saga.stage.show_stone(stone)
	elif _is_home():
		get_tree().current_scene.get_node(^"Hud").open_panel(&"SagaPanel").show_tab(&"requests")
	_refresh()


## Il corvo sta sulla pietra finché le richieste nuove non sono state lette, poi vola via e gira sopra casa.
func _refresh_raven() -> void:
	var waiting: bool = Saga.ravens.is_open() and Saga.ravens.unseen
	if waiting and not _raven:
		_raven = CROW.instantiate()
		_raven.flee_dist = 0.0
		get_parent().add_child.call_deferred(_raven)
		_raven.ready.connect(func() -> void: _raven.perch_at(to_global(PERCH_TOP), global_rotation.y))
	elif waiting and _raven.is_inside_tree():
		_raven.flee_dist = 0.0
		_raven.perch_at(to_global(PERCH_TOP), global_rotation.y)
	elif _raven:
		_raven.flee_dist = INF
	_refresh()
