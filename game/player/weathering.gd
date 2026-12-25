class_name Weathering
extends Node
## Quello che il PG si porta addosso (docs/world.md → «Segni addosso»): sotto la nevicata le spalle si imbiancano, camminando nella
## neve si imbiancano le gambe, dopo uno scontro restano fango e fuliggine. Una capriola o un colpo scrollano la neve, il fuoco la
## scioglie, a casa ci si ripulisce. Solo aspetto, non si salva. Disegna weathering.gdshader; il fiato è in Breath.

const SETTLE := 55.0                   ## secondi di bufera piena per avere le spalle bianche
const MELT := 140.0                    ## …e per tornare asciutto quando non nevica più
const FIRE_MELT := 5.0                 ## accanto a un fuoco
const FIRE_REACH := 3.5
const MOVING := 0.7                    ## in corsa ne resta addosso al massimo tanta
const WADE := 3.5                      ## secondi di cammino nella neve per averne fino al ginocchio
const LEGS_DRY := 14.0
const WASH := 20.0                     ## secondi a casa per ripulirsi, o sotto la pioggia
const SOAK := 14.0                     ## secondi di pioggia piena per essere fradici…
const DRY := 45.0                      ## …e per asciugarsi all'aria (accanto al fuoco come la neve)
const BLOW_DIRT := 0.035               ## sporco per ogni nemico colpito
const HURT_DIRT := 0.09                ## …per ogni colpo preso
const ROLL_DIRT := 0.08                ## …per ogni capriola sulla terra (nella neve ci si imbianca)
const SHAKEN := 0.3                    ## neve da cui una capriola o un colpo la fanno volare via
const TICK := 0.1
## BaseHearth.GROUP e BitingCold.FIRES, per nome: quelle classi leggono autoload che le prove non hanno ancora quando compilano il PG.
const HOME_FIRE := &"hearth"
const FIRES: Array[StringName] = [&"warm_fires", HOME_FIRE]
const SHADER := preload("res://game/player/weathering.gdshader")
const GRAIN := preload("res://assets/environment/ground/snow/ground_drift_v01.png")

static var _layers := {}               ## materiale → la sua passata

var snow := 0.0
var legs := 0.0
var dirt := 0.0
var wet := 0.0
var _in := 0.0

@onready var _body := owner as CharacterBody3D
@onready var _steps: Node = $"../Footsteps"


func _ready() -> void:
	$"../Health".damaged.connect(func(_amount: float, _from: Vector3) -> void: _knocked(HURT_DIRT, 0.35))
	owner.blow_done.connect(func(hits: int) -> void: dirt = minf(dirt + BLOW_DIRT * hits, 1.0))
	owner.dodged.connect(func(_wait: float) -> void: _knocked(0.0 if _steps.in_snow else ROLL_DIRT, 0.75))


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"worn", Vector4.ZERO)


func _process(delta: float) -> void:
	_in -= delta
	if _in > 0.0:
		return
	_in += TICK
	var speed := Vector2(_body.velocity.x, _body.velocity.z).length()
	var sky := get_tree().get_first_node_in_group(&"ambience")
	var falling: float = sky.get_node(^"Wind").snowfall if sky else 0.0
	var raining: float = sky.get_node(^"Wind").rainfall if sky else 0.0
	if _by_fire():
		snow = move_toward(snow, 0.0, TICK / FIRE_MELT)
		legs = move_toward(legs, 0.0, TICK / FIRE_MELT)
	elif falling > 0.05:
		snow = move_toward(snow, minf(falling * 1.4, 1.0) * (MOVING if speed > 1.0 else 1.0), TICK * falling / SETTLE)
	else:
		snow = move_toward(snow, 0.0, TICK / MELT)
	if _steps.in_snow and speed > 0.5:
		legs = move_toward(legs, 1.0, TICK / WADE)
	elif not _steps.in_snow:
		legs = move_toward(legs, 0.0, TICK / LEGS_DRY)
	wet = move_toward(wet, 1.0, TICK * raining / SOAK) if raining > 0.05 else move_toward(wet, 0.0, TICK / (FIRE_MELT if _by_fire() else DRY))
	if raining > 0.05 or get_tree().get_first_node_in_group(HOME_FIRE):
		dirt = move_toward(dirt, 0.0, TICK / WASH)
	RenderingServer.global_shader_parameter_set(&"worn", Vector4(snow, legs, dirt, wet))


## Un colpo preso o una capriola: ci si sporca, e la neve che si aveva addosso vola via (`share` quanta).
func _knocked(more_dirt: float, share: float) -> void:
	dirt = minf(dirt + more_dirt, 1.0)
	if snow > SHAKEN:
		Flurry.puff(_body.global_position + Vector3.UP * 1.25, roundi(26.0 * snow * share), {spread = Vector3(0.25, 0.3, 0.25), speed = 1.5, lift = 0.4,
				size = 0.2, life = 0.8, bits = 0.55})
	snow *= 1.0 - share
	if _steps.in_snow and more_dirt == 0.0:
		legs = 1.0


func _by_fire() -> bool:
	for group in FIRES:
		for fire: Node3D in get_tree().get_nodes_in_group(group):
			if fire.global_position.distance_squared_to(_body.global_position) < FIRE_REACH * FIRE_REACH:
				return true
	return false


## La seconda passata per un materiale del PG, una sola per materiale. Gli occhi non ne hanno.
static func layer(source: BaseMaterial3D) -> ShaderMaterial:
	if "eyes" in source.resource_name:
		return null
	if not _layers.has(source):
		var pass_two := ShaderMaterial.new()
		pass_two.shader = SHADER
		pass_two.set_shader_parameter(&"grain", GRAIN)
		if "skin" in source.resource_name:
			pass_two.set_shader_parameter(&"share", 0.25)
		if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			pass_two.set_shader_parameter(&"cut_tex", source.albedo_texture)
			pass_two.set_shader_parameter(&"cut", maxf(source.alpha_scissor_threshold, 0.1))
		_layers[source] = pass_two
	return _layers[source]
