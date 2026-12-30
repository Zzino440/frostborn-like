class_name Staff
extends Node3D
## Il bastone del mago in mano: il modello, la brace in cima che si scalda colpo dopo colpo e il dardo che ne parte. Lo crea
## CharacterModel per ogni arma con `ItemData.staff`; il Player chiede `charge` quando il gesto parte, `cast` quando il fuoco parte.
## Quanto è calda la brace è la catena (`BattleRunes.streak`): al terzo colpo scoppia (docs/combat.md → «Il Veggente»).

const BOLT := "res://game/systems/combat/firebolt.gd"   ## caricato al lancio, come la freccia (Bow.PROJECTILE)
const WARM := Color(1.0, 0.66, 0.38)   ## la luce: più arancione di così il terreno diventa rosso
const HEAT := [0.06, 0.34, 0.66]       ## quanto resta accesa con la catena all'inizio, dopo un colpo, dopo due
const FULL := 1.0                      ## …al lancio, e a quello forte
const FULL_GOLD := 1.7
const COOLS := Vector2(3.2, 0.5)       ## al secondo: quanto in fretta si calma dopo il lancio, e poi quanto piano si raffredda
const GLOW := Vector2(1.6, 7.0)        ## emissione della brace, da fredda a piena
const FLAME := Vector2(0.34, 0.46)     ## metri, a forza 1
const TIP_FLAME := Vector2(0.13, 0.20)
const LIGHT := 1.5
const LIGHT_REACH := 4.5
const SPARK_EVERY := 0.05              ## secondi fra uno sbuffo di faville e l'altro mentre il colpo forte si carica

var data: StaffData
var ember: Node3D                      ## la brace: da qui parte il fuoco e qui passa la scia

var _model: Node3D
var _glow: BaseMaterial3D              ## il materiale con la brace, suo e di nessun altro bastone
var _flame := Fire.new()
var _tips: Array[Fire] = []            ## i fuochi in punta ai palchi (punti `Tip*` del modello): si accendono quando sta per partire il colpo forte
var _light := OmniLight3D.new()
var _runes: Node                       ## le sue BattleRunes, di chi lo tiene; null fuori dal gioco (viewer, icone)
var _level := 0.0
var _left := 0.0                       ## secondi al lancio (0 = non si carica)
var _span := 1.0
var _from := 0.0
var _peak := FULL
var _spark := 0.0


static func make(item: ItemData) -> Staff:
	var staff := Staff.new()
	staff.data = item.staff
	staff._model = item.held_scene.instantiate()
	staff.add_child(staff._model)
	var grip := staff._model.get_node(^"Grip").duplicate()   # figlio diretto: lì lo cercano la mano e la scia
	grip.name = &"Grip"
	staff.add_child(grip)
	staff.ember = Node3D.new()
	staff.ember.name = &"Tip"
	staff.ember.transform = (staff._model.get_node(^"Ember") as Node3D).transform
	staff.add_child(staff.ember)
	return staff


func _ready() -> void:
	var holder := get_parent()
	while holder and not holder.is_in_group(&"player"):
		holder = holder.get_parent()
	_runes = holder.runes if holder else null
	_flame.wide = false
	_flame.size = FLAME
	_flame.halo = 0.5
	_flame.sparks = 2
	_flame.top_level = true                # sta dritta anche col bastone inclinato
	add_child(_flame)
	for point: Node3D in _model.find_children("Tip*", "Node3D", true, false):
		var tip := Fire.new()
		tip.wide = false
		tip.size = TIP_FLAME
		tip.halo = 0.4
		tip.sparks = 1
		tip.top_level = true
		add_child(tip)
		tip.set_meta(&"point", point)
		_tips.append(tip)
	_light.light_color = WARM
	_light.omni_range = LIGHT_REACH
	_light.shadow_enabled = false
	ember.add_child(_light)
	_level = _rest()
	_show_heat()


## Il gesto è partito: fra `seconds` parte il fuoco. `golden` = il colpo forte, divampa.
func charge(seconds: float, golden := false) -> void:
	_from = _level
	_span = maxf(seconds, 0.05)
	_left = _span
	_peak = FULL_GOLD if golden else FULL


## Il colpo è annullato: la brace torna com'era.
func let_down() -> void:
	_left = 0.0


## Il fuoco parte dalla brace. Il dardo è ancora fermo: chi l'ha chiesto gli dice chi e che cosa fare, poi `launch`.
func cast(golden := false) -> Node3D:
	flare()
	var bolt: Node3D = load(BOLT).new()
	bolt.golden = golden
	bolt.steer = data.steer
	if golden:
		bolt.beast = data.stag
		bolt.flies = data.flies
		bolt.mark = data.mark
	_map().add_child(bolt)
	return bolt


## La vampata alla brace nell'istante in cui il fuoco parte.
func flare() -> void:
	_left = 0.0
	_level = _peak
	Burst.spawn(_map(), ember.global_position, {count = 8, color = Color(1.0, 0.72, 0.3), end = Color(0.9, 0.2, 0.05, 0.01), size = 0.1 * _peak,
			speed = 2.6 * _peak, seconds = 0.4, fall = -1.0, radius = 0.06, lift = 0.5, spread = 120.0, drag = 3.0, glow = true})


func _map() -> Node:
	return get_tree().get_first_node_in_group(&"player").get_parent()


func _rest() -> float:
	return HEAT[_runes.streak if _runes else 0]


func _process(delta: float) -> void:
	if _left > 0.0:
		_left = maxf(_left - delta, 0.0001)    # l'ultimo passo è di chi lancia
		var t := 1.0 - _left / _span
		_level = lerpf(_from, _peak, t * t)
		if _peak == FULL_GOLD:
			_gather(delta)
	else:
		_level = move_toward(_level, _rest(), delta * (COOLS.x if _level > FULL * 0.7 else COOLS.y))
	_show_heat()


## Le faville si raccolgono verso la brace: si vede che il colpo cresce.
func _gather(delta: float) -> void:
	_spark -= delta
	if _spark <= 0.0:
		_spark = SPARK_EVERY
		Burst.spawn(_map(), ember.global_position, {count = 3, color = Color(1.0, 0.62, 0.22), end = Color(1.0, 0.3, 0.06, 0.01), size = 0.07,
				speed = 0.4, seconds = 0.32, fall = 0.0, radius = 0.55, drag = 0.0, glow = true, pull = 11.0})


func _show_heat() -> void:
	if _glow == null:
		_glow = _own_ember()
	if _glow:
		_glow.emission_energy_multiplier = lerpf(GLOW.x, GLOW.y, _level)
	var fire := clampf(inverse_lerp(0.1, 1.0, _level), 0.0, 1.7)
	_flame.global_position = ember.global_position - Vector3.UP * 0.05
	_flame.burn(fire)
	for tip in _tips:
		tip.global_position = (tip.get_meta(&"point") as Node3D).global_position - Vector3.UP * 0.02
		tip.burn(clampf(inverse_lerp(0.5, 1.3, _level), 0.0, 1.0) if _peak == FULL_GOLD or (_runes and _runes.streak == 2) else 0.0)
	_light.visible = fire > 0.05
	_light.light_energy = LIGHT * fire


func _own_ember() -> BaseMaterial3D:
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material and material.emission_enabled:
				material = material.duplicate()
				mesh.set_surface_override_material(surface, material)
				return material
	return null
