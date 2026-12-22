extends Node3D
## Fuoco della fucina (docs/gameplay.md → «Stazioni e metallo»): acceso finché la stazione genitore lavora (minerale e legna nelle caselle).
## Braci con crepe che si accendono (`forge_embers.gdshader`), bagliore nella bocca in cima (`forge_glow.gdshader`), lingue di
## fiamma in cima e nella bocca (`forge_flame.gdshader`), fumo, scintille e luce che tremola; si accende in `fade_in` s, si spegne in `fade_out` s.
## Suoni 3D: fuoco in loop che segue il calore, un soffio di mantice ogni 4–8 s con la fiamma che si ravviva, e «pronto»
## (tintinnio + sfrigolio) quando un lingotto passa nell'uscita (`CraftingStation.produced`, non al caricamento).
## Gira `_process` solo mentre è acceso o cambia stato.

const EMBERS_SHADER := preload("res://game/systems/crafting/forge_embers.gdshader")

@export var embers: MeshInstance3D
@export var flames: Array[MeshInstance3D] = []   ## lingue di fiamma (cima e bocca) e bagliore: tutte con `intensity`
@export var smoke: GPUParticles3D
@export var sparks: GPUParticles3D
@export var light: OmniLight3D
@export var fire_sound: AudioStreamPlayer3D   ## loop, volume col calore
@export var bellows_sound: AudioStreamPlayer3D
@export var ready_sound: AudioStreamPlayer3D
@export var bellows_every := Vector2(4.0, 8.0)  ## pausa a caso tra due soffi (s)
@export var fire_volume_db := -6.0
@export var fade_in := 1.0
@export var fade_out := 3.0
@export var light_energy := 1.6

var heat := 0.0      ## 0 spenta, 1 accesa
var _target := 0.0
var _time := 0.0
var _flare := 0.0     ## 1 al soffio del mantice, cala in ~0,8 s: fiamme e luce più forti
var _next_bellows := 0.0
var _listening := false   ## «pronto» suona solo dopo il primo _sync (non per le fusioni finite a base scarica)

@onready var _station: CraftingStation = get_parent()
@onready var _ambience: Node = get_tree().get_first_node_in_group(&"ambience")


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = EMBERS_SHADER
	mat.set_shader_parameter(&"albedo_tex", SnowSkin.albedo_of(embers.get_active_material(0)))
	embers.material_override = mat
	_station.changed.connect(_sync)
	_station.produced.connect(_on_produced)
	_sync.call_deferred()   # la base carica coda e uscita dopo aver aggiunto il pezzo
	_apply()


func is_lit() -> bool:
	return _target > 0.0


func _sync() -> void:
	_target = 1.0 if _station.is_working() else 0.0
	smoke.emitting = is_lit()
	sparks.emitting = is_lit()
	_listening = true
	set_process(true)


func _on_produced() -> void:
	if _listening:
		ready_sound.play()


func _process(delta: float) -> void:
	heat = move_toward(heat, _target, delta / (fade_in if _target > heat else fade_out))
	_time += delta
	_flare = maxf(0.0, _flare - delta * 1.25)
	if is_lit():
		_next_bellows -= delta
		if _next_bellows <= 0.0:
			if heat > 0.9:
				bellows_sound.play()
				_flare = 1.0
			_next_bellows = randf_range(bellows_every.x, bellows_every.y)
	_apply()
	if heat == 0.0 and _target == 0.0:
		fire_sound.stop()
		set_process(false)


func _apply() -> void:
	var flicker := 0.85 + 0.15 * sin(_time * 13.0) * sin(_time * 7.3 + 1.0)
	var boost := 1.0 + 0.6 * _flare * _flare
	embers.set_instance_shader_parameter(&"heat", minf(heat * (1.0 + 0.3 * _flare), 1.3))
	for f in flames:
		f.visible = heat > 0.01
		f.set_instance_shader_parameter(&"intensity", heat * heat * boost)   # le fiamme calano prima delle braci
	light.visible = heat > 0.01
	light.light_energy = light_energy * heat * flicker * boost * (_ambience.fire if _ambience else 1.0)
	if heat > 0.01 and not fire_sound.playing:
		fire_sound.play(randf() * fire_sound.stream.get_length())   # punto a caso: più fucine non suonano uguali
	fire_sound.volume_db = fire_volume_db + linear_to_db(maxf(heat, 0.001))
