class_name BarrowFire
extends BarrowTrap
## Fila di sfiati nel pavimento: si arrossano, poi buttano fiamme, poi tacciono. Il tempo per passare c'è sempre.

const QUIET := 1.9
const WARN := 0.9
const BURN := 1.2
const HALF := 0.85                     ## mezza larghezza dello sfiato (m)

var vents: Array[Vector3] = []         ## centri nel mondo
var offset := 0.0                      ## secondi di anticipo: due file non bruciano insieme

var _flames: Array[MeshInstance3D] = []
var _hot: Array[MeshInstance3D] = []
var _light := -1                       ## indice del punto luce nella stanza
var _time := 0.0
var _burnt := false
var _roar := AudioStreamPlayer3D.new()


func _ready() -> void:
	_time = offset
	for vent in vents:
		for i in 4:
			var flame := BarrowKit.flame(Vector2(0.95, 1.7), true)
			add_child(flame)
			flame.global_position = vent + Vector3(randf_range(-0.5, 0.5), 0.0, -0.45 + 0.3 * i)
			_flames.append(flame)
		var hot := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.9, 1.9)
		hot.mesh = plane
		hot.material_override = _hot_material()
		hot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hot)
		hot.global_position = vent + Vector3.UP * 0.05
		_hot.append(hot)
	room.add_torch(room.to_local(vents[vents.size() / 2]) + Vector3.UP * 0.5, 0.0, Vector2(0.1, 0.1))
	_light = room.powers.size() - 1
	_roar.stream = BarrowKit.FIRE_LOOP
	_roar.bus = &"SFX"
	_roar.unit_size = 7.0
	add_child(_roar)
	_roar.global_position = vents[vents.size() / 2]


func _physics_process(delta: float) -> void:
	_time += delta
	var t := fmod(_time, QUIET + WARN + BURN)
	var heat := clampf((t - QUIET) / WARN, 0.0, 1.0)
	var burn := 0.0
	if t > QUIET + WARN:
		var left := QUIET + WARN + BURN - t
		burn = minf(minf((t - QUIET - WARN) / 0.12, left / 0.25), 1.0)
	for flame in _flames:
		flame.visible = burn > 0.01
		flame.set_instance_shader_parameter(&"intensity", burn * 1.3)
	for hot in _hot:
		hot.set_instance_shader_parameter(&"intensity", maxf(heat, burn) * 1.2)
	room.powers[_light] = burn * 3.2 + heat * 0.5
	if burn > 0.4 and not _burnt:
		_burnt = true
		_roar.pitch_scale = 1.5
		_roar.play(randf() * 3.0)
		strike(_inside, global_position)
	elif burn > 0.4 and player and _inside(player) and fmod(t, 0.6) < delta:
		hurt(player, global_position)   # chi ci resta dentro continua a bruciare
	elif burn == 0.0 and _burnt:
		_burnt = false
		_roar.stop()


func _inside(body: Node3D) -> bool:
	for vent in vents:
		if absf(body.global_position.x - vent.x) < HALF + 0.2 and absf(body.global_position.z - vent.z) < HALF:
			return true
	return false


static var _material: ShaderMaterial


static func _hot_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://game/systems/crafting/forge_glow.gdshader")
	return _material
