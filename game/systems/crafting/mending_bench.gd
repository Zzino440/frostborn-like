extends CraftingPlace
## Banco delle riparazioni (docs/gameplay.md → «Usura e riparazione»): finché non c'è lui nella base non si ripara niente
## (Mending.unlocked). Toccato, apre lo Zaino, dove stanno «Ripara tutto» e il suo costo. Riparato qualcosa, la mola gira per
## qualche secondo e fa due scintille: aspetta che si chiuda il pannello, che spegne il 3D. Ferma, non costa niente.

const TURNS := 1.1                     ## giri al secondo a regime
const WORK := 3.4                      ## secondi di lavoro, rallentata finale compresa
const SPARKS_AT: Array[float] = [0.7, 1.6]   ## a tempo col suono (tools/audio/build_mending_sounds.py)
const RIM := Vector3(-0.09, 0.325, 0.0)   ## dove la lama toccherebbe la pietra, dall'asse

var _time := WORK                      ## da quando gira; WORK = ferma

@onready var _stone: Node3D = $Model/Grindstone
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	super()
	set_process(false)
	if collision_layer != 0:           # non il fantasma della Costruzione
		GameEvents.happened.connect(_on_happened)


func _on_happened(what: StringName, _of: StringName) -> void:
	if what == &"mended":
		_time = 0.0
		set_process(true)


func _process(delta: float) -> void:
	var hidden := get_viewport().disable_3d
	_sound.stream_paused = hidden      # aperto un pannello a metà, si fermano insieme (riletto da fermo risponde sempre falso)
	if hidden:
		return
	if _time == 0.0:
		_sound.play()
	var before := _time
	_time += delta
	_stone.rotation.z = wrapf(_stone.rotation.z + TAU * TURNS * delta * smoothstep(0.0, 0.4, _time) * (1.0 - smoothstep(WORK - 1.3, WORK, _time)), -PI, PI)
	for at in SPARKS_AT:
		if before < at and _time >= at:
			Burst.spawn(self, _stone.global_position + global_basis * RIM, {count = 14, color = Color(1.0, 0.68, 0.28, 0.95), size = 0.035, speed = 2.6,
					seconds = 0.5, fall = -5.0, drag = 0.8, radius = 0.02, spread = 24.0, glow = true, way = global_basis * Vector3(-1.0, 0.35, 0.25)})
	if _time >= WORK:
		set_process(false)


func _open(player: Node3D) -> void:
	get_tree().current_scene.get_node(^"Hud").open_panel(&"InventoryPanel")
	if Mending.due(player).is_empty():
		GameEvents.notice.emit(icon, "Tutto in ordine", "Niente da riparare, per ora")
