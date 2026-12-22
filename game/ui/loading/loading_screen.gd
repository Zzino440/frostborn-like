class_name LoadingScreen
extends CanvasLayer
## Schermata di caricamento all'ingresso in una mappa. Sotto, coperto, riscalda gli shader (docs/optimization.md →
## «Riscaldamento degli shader»): Godot prepara la pipeline di un materiale la prima volta che lo disegna, e sul
## telefono quel primo colpo su un albero costava un fotogramma da 120 ms e ~2 s a metà FPS. Qui colpisce copie
## temporanee di ogni albero e roccia della mappa (un colpo normale e un colpo finale: particelle, caduta, ceppo,
## rottura) davanti alla camera, a volume zero, finché Godot non smette di preparare pipeline.
## La barra segue le due attese vere (pipeline fino al 60 %, gioco fluido fino al 100 %); sopra girano i consigli.

const LEVEL_UP: PackedScene = preload("res://game/systems/progress/level_up_fx.tscn")
const QUIET_MS := 1000   ## nessuna pipeline nuova per tanto = finito (la preparazione vera continua in sottofondo)
const MAX_MS := 4000
## Poi si aspetta che il gioco giri fluido: Godot finisce di preparare le pipeline in sottofondo e intanto la GPU va
## lenta (sul telefono ~3 s a 45–55 ms per fotogramma). Fluido = FAST_FRAMES fotogrammi di fila sotto FAST_MS.
const FAST_MS := 40.0
const FAST_FRAMES := 15
const MAX_FAST_MS := 8000

## Consigli durante il caricamento: solo cose che nel gioco ci sono già.
const TIPS: Array[String] = [
	"Tieni premuto Attacco per colpire di continuo il bersaglio agganciato.",
	"L'ascia abbatte gli alberi, il piccone spacca rocce e giacimenti.",
	"Rami e sassi a terra si raccolgono a mano: danno Legno e Pietra.",
	"Con Legno e Pietra, nel Crafting si creano attrezzi e armi.",
	"Nella base quello che tagli non ricresce: scegli bene cosa abbattere.",
	"Entra nella nebbia ai bordi della mappa per aprire la mappa del mondo.",
	"I vestiti proteggono: ogni capo indossato riduce i danni subiti.",
	"Con Costruisci si posano pavimenti e muri nel recinto della base.",
]
const TIP_SECONDS := 4.0

var _sfx := AudioServer.get_bus_index(&"SFX")
var _tip_left := 0.0

@onready var _bar: ProgressBar = %Bar
@onready var _tip: Label = %Tip


func _process(delta: float) -> void:
	_tip_left -= delta
	if _tip_left <= 0.0:
		_tip_left = TIP_SECONDS
		var next := _tip.text
		while next == _tip.text:
			next = TIPS.pick_random()
		_tip.text = next


## Copre lo schermo, riscalda con gli oggetti raccoglibili di `map` davanti a `player` e si toglie.
func cover(map: GameMap, player: Node3D) -> void:
	show()
	_bar.value = 0.0
	_tip_left = 0.0
	player.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(_sfx, true)
	var holder := Node3D.new()
	map.add_child(holder)
	var seen := {}
	var offset := 0
	for node: ResourceNode in map.find_children("*", "ResourceNode", true, false):
		if not node.tool or seen.has(node.scene_file_path):
			continue
		seen[node.scene_file_path] = true
		for last in [false, true]:
			# copia con i parametri della mappa (peso del vento) ma senza segnali: non deve toccare lo stato salvato
			var copy := node.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION) as ResourceNode
			holder.add_child(copy)
			copy.global_position = player.global_position + Vector3(1.5 * offset - 3.0, 0.0, 2.0)
			offset += 1
			if last:
				copy.hits = 1
			copy.hit(player.global_position)
	var hud := get_tree().current_scene.get_node_or_null(^"Hud")
	if hud:
		await hud.warm_up()   # pannelli e vestiti dello zaino: la loro grafica si prepara qui, non al primo tocco
	var start := Time.get_ticks_msec()
	var party := LEVEL_UP.instantiate() as Node3D   # la luce del livello nuovo: deve accendersi senza scatti già la prima volta
	holder.add_child(party)
	party.global_position = player.global_position
	var quiet_since := start
	var count := _pipelines()
	while Time.get_ticks_msec() - quiet_since < QUIET_MS and Time.get_ticks_msec() - start < MAX_MS:
		await get_tree().process_frame
		if _pipelines() != count:
			count = _pipelines()
			quiet_since = Time.get_ticks_msec()
		_progress(0.6 * maxf(_fraction(start, MAX_MS), _fraction(quiet_since, QUIET_MS)))
	holder.queue_free()
	start = Time.get_ticks_msec()
	var fast := 0
	while fast < FAST_FRAMES and Time.get_ticks_msec() - start < MAX_FAST_MS:
		await get_tree().process_frame
		fast = fast + 1 if get_process_delta_time() * 1000.0 < FAST_MS else 0
		_progress(0.6 + 0.4 * maxf(float(fast) / FAST_FRAMES, _fraction(start, MAX_FAST_MS)))
	_progress(1.0)
	await get_tree().process_frame
	AudioServer.set_bus_mute(_sfx, false)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	hide()


## La barra non torna mai indietro (una pipeline nuova azzera l'attesa, non l'avanzamento).
func _progress(value: float) -> void:
	_bar.value = maxf(_bar.value, value)


static func _fraction(since: int, total: int) -> float:
	return clampf(float(Time.get_ticks_msec() - since) / total, 0.0, 1.0)


static func _pipelines() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) \
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION) \
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)
