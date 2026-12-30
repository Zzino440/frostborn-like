class_name BaseHearth
extends StaticBody3D
## Il focolare nel recinto (docs/progression.md → «Il focolare»): lo mette BasePlot sulla sua casella, si usa col pulsante
## contestuale e apre il pannello Focolare. L'aspetto segue il gradino (Hearth.level): 0 pietre fredde, 1 fuoco piccolo,
## 2 più alto, 3 letto di brace e scintille, 4 colonna di fumo, 5 pali e traversa, 6 pietre incise che si accendono, 7 cuore
## bianco e azzurro. Chi sta entro REST_RADIUS per REST_AFTER secondi si riposa (Hearth.rest).
## Una luce sola e senza ombre; da spento non gira niente.

const GROUP := &"hearth"
const REST_RADIUS := 4.0
const REST_AFTER := 3.0
const TICK := 0.5                          ## ogni quanto guarda se il PG è lì accanto (s)
const SWELL_TIME := 2.4                    ## quanto dura la fiammata quando sale di gradino
const FIRE := preload("res://assets/third_party/game_icons/campfire.svg")
const HAZE := preload("res://game/systems/hearth/hearth_haze.gdshader")
const EMBERS_SHADER := preload("res://game/systems/crafting/forge_embers.gdshader")
## Per gradino, da spento all'ultimo: grandezza delle fiamme, forza e raggio della luce, volume del crepitio.
const FLAME: PackedFloat32Array = [0.0, 0.6, 0.88, 1.15, 1.35, 1.42, 1.5, 1.65]
const LOGS: PackedFloat32Array = [1.0, 0.72, 0.88, 1.0, 1.18, 1.22, 1.25, 1.25]   ## la catasta cresce col fuoco
const ENERGY: PackedFloat32Array = [0.0, 1.0, 1.4, 1.8, 2.1, 2.3, 2.5, 3.0]
const RANGE: PackedFloat32Array = [1.0, 5.0, 5.8, 6.6, 7.5, 8.2, 9.0, 10.5]
const HAZE_SIZE := 1.1                      ## larghezza del chiarore nell'aria, in raggi della luce
const NIGHT_REACH := 1.1                    ## col buio la luce arriva più lontano: quanto, per ogni punto di `fire` sopra 1 (notte 1,4)
const NIGHT_FORCE := 2.6                    ## …e quanto è più forte
const LIGHT_HEIGHT := 1.7                   ## m da terra
const NIGHT_HEIGHT := 3.2                   ## …e quanto sale per punto di `fire`: da più in alto rischiara il prato, non solo le pareti
const HEAT: PackedFloat32Array = [0.0, 0.25, 0.35, 0.75, 0.8, 0.85, 0.9, 1.0]   ## legna che arde da dentro
const VOLUME: PackedFloat32Array = [-60.0, -10.0, -8.0, -6.5, -5.5, -5.0, -4.5, -3.0]
const GROW_TIME := 0.12                    ## in quanto le fiamme vanno verso la grandezza nuova: senza, scattano
const LAST := 7
const FLINCH_TIME := 0.45
const LOW_FLAME := 0.32                    ## quanto restano alte le fiamme quando il fuoco è quasi spento
const REST_STRENGTH := 0.5

@export var logs: MeshInstance3D
@export var embers: GeometryInstance3D
@export var fire: Fire
@export var core: Fire                     ## lingua bianca e azzurra dell'ultimo gradino
@export var flame_root: Node3D             ## le fiamme ci stanno sotto: si scala questo
@export var posts: Node3D                  ## due pali e la traversa
@export var pot: Node3D                    ## il paiolo del modello: qui non si vede, è una stazione a parte (build_cauldron)
@export var ground: Node3D                 ## terra battuta attorno al fuoco, sul prato
@export var slab: Node3D                   ## lastra di pietra che riempie la casella dentro un pavimento
@export var stones: Array[Node3D] = []     ## pietre incise attorno alla brace
@export var burst: GPUParticles3D          ## sciame di scintille, solo quando sale di gradino
@export var light: OmniLight3D
@export var fire_sound: AudioStreamPlayer3D
@export var swell_sound: AudioStreamPlayer3D

## ≥ 0: è quello del pannello (HearthModel), mostra questo gradino e per il gioco non c'è: niente pulsante, riposo e suoni.
var shown := -1:
	set(value):
		shown = value
		if is_node_ready():
			_sync()

## C'è il pavimento attorno (lo dice BasePlot): lastra di pietra al posto della terra battuta.
var paved := false:
	set(value):
		paved = value
		ground.visible = not paved
		slab.visible = paved

## Quanto ne resta durante un assalto, 0–1 (Raid): le fiamme si abbassano; sotto REST_STRENGTH non ci si riposa.
var strength := 1.0

var _stage := 0
var _time := 0.0
var _flinch := 0.0                         ## 1 appena colpito, cala a 0 in FLINCH_TIME
var _size := 0.0                           ## grandezza delle fiamme adesso, insegue quella del gradino (GROW_TIME)
var _swell := 0.0                          ## 1 appena salito, cala a 0 in SWELL_TIME
var _blaze := 0.0                          ## quanto la fiammata ingrandisce le fiamme adesso, insegue `_swell`
var _near := 0.0                           ## da quanto il PG è lì accanto (s)
var _player: Node3D
var _haze: MeshInstance3D                  ## il chiarore nell'aria attorno al fuoco, solo col buio (non nel pannello)
var _ambience: Node                        ## la sua `fire`: di notte e col brutto tempo il fuoco conta di più


func _ready() -> void:
	pot.hide()
	var burning := ShaderMaterial.new()   # la legna arde da dentro, e la neve non ci si posa
	burning.shader = EMBERS_SHADER
	burning.set_shader_parameter(&"albedo_tex", SnowSkin.albedo_of(logs.get_active_material(0)))
	logs.material_override = burning
	core.material_override = core.material_override.duplicate()
	core.material_override.render_priority = 2          # davanti all'arancio che ha attorno
	if shown >= 0:
		_sync()
		return
	add_to_group(GROUP)
	var use := Interactable.new()
	use.icon = FIRE
	add_child(use)
	use.used.connect(_on_used)
	Hearth.changed.connect(_sync)
	Hearth.raised.connect(_on_raised)
	var tick := Timer.new()
	tick.wait_time = TICK
	tick.autostart = true
	tick.timeout.connect(_on_tick)
	add_child(tick)
	_ambience = get_tree().get_first_node_in_group(&"ambience")
	_haze = MeshInstance3D.new()
	var air := QuadMesh.new()
	air.material = ShaderMaterial.new()
	air.material.shader = HAZE
	_haze.mesh = air
	_haze.position.y = 1.2
	_haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_haze)
	_sync()


func _on_used(_by: Node3D) -> void:
	var hud := get_tree().current_scene.get_node_or_null(^"Hud")
	if hud:
		hud.open_panel(&"HearthPanel")


func _on_raised(_level: int) -> void:
	flare()
	swell_sound.play()


## La fiammata di quando sale.
func flare() -> void:
	_swell = 1.0
	burst.restart()


## Un colpo durante l'assalto: ne resta `left`, le fiamme si piegano e volano scintille.
func take_blow(left: float) -> void:
	strength = left
	_flinch = 1.0
	burst.restart()


## Mostra il gradino di adesso.
func _sync() -> void:
	_stage = clampi(Hearth.level if shown < 0 else shown, 0, LAST)
	var lit := _stage > 0
	logs.visible = lit
	logs.scale = Vector3.ONE * LOGS[_stage]
	embers.visible = lit
	flame_root.visible = lit
	light.visible = lit
	posts.visible = _stage >= 5
	for stone in stones:
		stone.visible = _stage >= 6
		for mesh in stone.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).set_instance_shader_parameter(&"glow", 1.0 if _stage < 7 else 1.8)
	light.light_color = Color(1.0, 0.64, 0.36) if _stage >= 7 else Color(1.0, 0.64, 0.32)
	fire_sound.volume_db = VOLUME[_stage]
	if lit and shown < 0 and not fire_sound.playing:
		fire_sound.play(randf() * fire_sound.stream.get_length())
	elif not lit:
		fire_sound.stop()
	if _size <= 0.0 or not lit:              # appena nato o appena acceso: da qui in poi si cresce
		_size = FLAME[_stage]
	set_process(lit)
	_apply()


func _process(delta: float) -> void:
	_time += delta
	_swell = maxf(0.0, _swell - delta / SWELL_TIME)
	_flinch = maxf(0.0, _flinch - delta / FLINCH_TIME)
	var step := 1.0 - exp(-delta / GROW_TIME)
	_size = lerpf(_size, FLAME[_stage], step)
	_blaze = lerpf(_blaze, 0.9 * _swell * _swell, step)
	_apply()
	fire.keep_time(delta)
	core.keep_time(delta)


## Tremolio e fiammata: la luce segue le fiamme.
func _apply() -> void:
	var flicker := 0.87 + 0.13 * sin(_time * 12.0) * sin(_time * 7.1 + 1.0)
	var boost := (1.0 + _blaze) * lerpf(LOW_FLAME, 1.0, strength) * (1.0 - 0.55 * _flinch * absf(sin(_time * 34.0)))
	flame_root.scale = Vector3.ONE * _size * boost
	fire.burn(0.4 + 0.6 * boost, float(_stage >= 3), float(_stage >= 4))
	core.burn(0.4 + 0.6 * boost if _stage >= 7 else 0.0)
	logs.set_instance_shader_parameter(&"heat", minf(HEAT[_stage] * flicker * boost, 1.3))
	embers.set_instance_shader_parameter(&"intensity", (0.55 if _stage < 3 else 0.95) * flicker * boost)
	var dark: float = maxf(_ambience.fire - 1.0, 0.0) if _ambience else 0.0
	light.omni_range = RANGE[_stage] * (1.0 + NIGHT_REACH * dark)
	light.position.y = LIGHT_HEIGHT + NIGHT_HEIGHT * dark
	light.light_energy = ENERGY[_stage] * flicker * boost * boost * (1.0 + dark) * (1.0 + NIGHT_FORCE * dark)
	if _haze:
		_haze.visible = _stage > 0 and dark > 0.01
		_haze.scale = Vector3.ONE * RANGE[_stage] * HAZE_SIZE
		_haze.set_instance_shader_parameter(&"force", minf(dark * flicker * boost, 0.6))


func _on_tick() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
		return
	var near := _stage > 0 and strength >= REST_STRENGTH and _player.global_position.distance_squared_to(global_position) < REST_RADIUS * REST_RADIUS
	_near = _near + TICK if near else 0.0
	if _near >= REST_AFTER:
		Hearth.rest(_player)
