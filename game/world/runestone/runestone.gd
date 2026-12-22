class_name Runestone
extends StaticBody3D
## Pietra runica di Ásta (docs/progression.md → «La storia»): le rune respirano finché non la si legge, poi un lampo e
## restano appena accese. Nelle terre ce n'è una non letta a uscita (Saga la mette fra i luoghi della zona, ZoneRules);
## `stone` vuota = quella che la Saga ha scelto adesso.
## La pietra di casa (`stone` con `place` = la base) fa anche da trespolo: quando i corvi hanno portato una richiesta nuova
## uno ci sta posato sopra, e usandola si aprono le richieste. Al posto delle rune ha una fascia raschiata: a storia finita
## lì c'è il nome che il giocatore si è scelto, dall'alto in basso.

const CROW := preload("res://game/world/crow/crow.tscn")
const PERCH_TOP := Vector3(0.05, 1.82, -0.24)    ## cima della lastra
const NAME_HEIGHT := 0.98                        ## quanta fascia prende il nome, in metri
const GLOW_NEW := 1.15
const GLOW_READ := 0.22
const GLOW_FLASH := 3.6
const NAME_READ := &"name_on_stone"              ## in Saga.told: il nome inciso è già stato letto

@export var stone: StoneData

var _raven: Crow

@onready var _use: Interactable = $Loot
@onready var _carved: Label3D = $Scrape/Carved
@onready var _slab: MeshInstance3D = $Model.find_child("Stone") as MeshInstance3D


func _ready() -> void:
	if not stone:
		stone = Saga.stone_here()
	_use.used.connect(_on_used)
	_glow(GLOW_NEW if _is_new() else GLOW_READ)
	if _is_home():
		$Scrape.show()
		Saga.ravens.changed.connect(_refresh_raven)
		Saga.changed.connect(_refresh)
		_refresh_raven()
	_refresh()


func _is_home() -> bool:
	return stone != null and stone.place == Saga.HOME


func _is_new() -> bool:
	return stone != null and (not stone.id in Saga.stones or (_is_home() and Saga.hero_name != "" and not NAME_READ in Saga.told))


func _refresh() -> void:
	_use.active = _is_new() or (_is_home() and Saga.ravens.is_open())
	if _is_home() and _is_new():
		_glow(GLOW_NEW)
	if _is_home() and Saga.hero_name != "" and _carved.text == "":
		_carve(Saga.hero_name)


## Il nome scelto, una lettera sotto l'altra come le rune: più è lungo, più è piccolo.
func _carve(chosen: String) -> void:
	var letters := chosen.to_upper().replace(" ", "")
	var step := minf(NAME_HEIGHT / maxi(letters.length(), 5), 0.16)
	_carved.text = "\n".join(letters.split(""))
	_carved.font_size = roundi(step * 1.12 / _carved.pixel_size)
	_carved.line_spacing = step / _carved.pixel_size - _carved.font.get_height(_carved.font_size)


func _glow(value: float) -> void:
	_slab.set_instance_shader_parameter(&"glow", value)


func _on_used(_player: Node3D) -> void:
	if _is_new():
		if _is_home() and Saga.hero_name != "":
			Saga.told.append(NAME_READ)
			SaveGame.save_soon()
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
		_raven.stays = true
		_raven.ready.connect(_perch)
		get_parent().add_child.call_deferred(_raven)
	if _raven:
		_raven.flee_dist = 0.0 if waiting else INF
		if waiting and _raven.is_inside_tree() and _raven.state != Crow.State.PERCHED:
			_perch()
	_refresh()


## In cima, girato verso chi arriva.
func _perch() -> void:
	_raven.perch_at(to_global(PERCH_TOP), global_rotation.y + PI)
