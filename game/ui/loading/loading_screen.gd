class_name LoadingScreen
extends CanvasLayer
## Schermata di caricamento all'ingresso in una mappa. Sotto, coperto, riscalda gli shader (docs/optimization.md →
## «Riscaldamento degli shader»): Godot prepara la pipeline di un materiale la prima volta che lo disegna, e sul
## telefono quel primo colpo su un albero costava un fotogramma da 120 ms e ~2 s a metà FPS. Qui colpisce copie
## temporanee di ogni albero e roccia della mappa (un colpo normale e un colpo finale: particelle, caduta, ceppo,
## rottura) davanti alla camera, più gli effetti dello scontro (`_warm_fight`), a volume
## zero, finché Godot non smette di preparare pipeline.
## La barra segue le due attese vere (pipeline fino al 60 %, gioco fluido fino al 100 %); sopra girano i consigli.

const LEVEL_UP: PackedScene = preload("res://game/systems/progress/level_up_fx.tscn")
const QUIET_MS := 1000   ## nessuna pipeline nuova per tanto = finito (la preparazione vera continua in sottofondo)
const QUIET_AGAIN_MS := 250   ## lo stesso dove si è già stati in questa sessione: di solito sono già tutte pronte
const MAX_MS := 4000
## Poi si aspetta che il gioco giri fluido: Godot finisce di preparare le pipeline in sottofondo e intanto la GPU va
## lenta (sul telefono ~3 s a 45–55 ms per fotogramma). Fluido = FAST_FRAMES fotogrammi di fila sotto FAST_MS.
const FAST_MS := 40.0
const FAST_FRAMES := 15
const MAX_FAST_MS := 8000
const MOUNTED := 0.3     ## quanta barra tocca a chi monta la mappa con la schermata già su (`raise`)

## Consigli durante il caricamento: testo → livello da cui si vede (non si parla di quello che non c'è ancora). Solo cose vere.
const TIPS := {
	"Tieni premuto Attacco per colpire di continuo il bersaglio agganciato.": 1,
	"Quando a terra si accende un segno sta arrivando un colpo: togliti di lì.": 1,
	"Rami e sassi a terra si raccolgono a mano: danno Legno e Pietra.": 1,
	"Cammina nella nebbia ai bordi: si apre la mappa del mondo.": 1,
	"Se cadi, il sacco con le tue cose resta dov'eri: torna a riprenderlo.": 1,
	"Vestiti e arma in mano restano con te anche quando cadi.": 1,
	"La vita non torna da sola: mangia o medicati, e parti con qualche scorta.": 1,
	"Bacche e fibre fanno un unguento anche lontano da casa.": 1,
	"Tieni premuto un oggetto per leggere a cosa serve e dove si trova, anche sulla mappa del mondo.": 1,
	"Tieni premuto uno slot rapido per scegliere cosa ci sta.": 1,
	"Nella base quello che tagli non ricresce: scegli bene cosa abbattere.": 1,
	"Smantellando un pezzo della base riprendi tutto quello che è costato.": 1,
	"In Costruzione tocca un muro o un pavimento che hai già: Potenzia lo migliora, Tutti migliora anche gli altri.": 2,
	"Far crescere il focolare apre stazioni nuove.": 2,
	"Le stazioni lavorano anche a gioco chiuso: lasciale cariche prima di uscire.": 3,
	"I funghi crescono solo ai piedi degli alberi: i porcini fanno una zuppa, i cappelli rossi un infuso.": 3,
	"Quando piove i funghi spuntano a frotte: buon giorno per il bosco.": 3,
	"Un attrezzo consumato si rompe: tienine uno di scorta.": 2,
	"Ogni colpo che prendi consuma un vestito: chi schiva li salva.": 2,
	"Col banco delle riparazioni la roba consumata torna nuova: costa meno che rifarla.": 5,
	"Non tutti quelli che incontri ce l'hanno con te: qualcuno sa dov'è un baule ancora chiuso.": 3,
	"Un albero o un giacimento troppo duro chiede un attrezzo migliore.": 3,
	"La Forza consigliata di un luogo non chiude niente: rossa vuol dire «pensaci».": 3,
	"Il filo attorno alla minimappa dice fra quanto arriva il branco: esci prima, o preparati.": 4,
	"Il branco teme il fuoco: riaccendi un vecchio falò e avrai due minuti in più.": 4,
	"Nessuno colpisce sempre a tempo: schiva quando vedi il lampo rosso, non quando parte il gesto.": 2,
	"Un nemico schivato si ferma lì. Un re continua: aspetta che abbia finito.": 5,
	"Davanti a un re curati subito dopo un suo colpo: se è libero ti viene addosso.": 5,
	"Tre sigilli aprono un tumulo la prima volta, dopo ne basta uno.": 4,
	"Nel baule «Deposita uguali» mette via solo quello che c'è già.": 4,
	"Le rune si rincidono al focolare quando vuoi, senza spendere niente.": 5,
}
const TIP_SECONDS := 4.0

static var _fought := false            ## effetti di scontro uguali per tutti già preparati in questa sessione
static var _been := {}                 ## mappe già coperte in questa sessione (scena → true)
static var carried := 0.0              ## a che punto era la barra del titolo: qui continua, non riparte da zero

var _from := 0.0
var _sfx := AudioServer.get_bus_index(&"SFX")
var _tip_left := 0.0

@onready var _bar: ProgressBar = %Bar
@onready var _tip: Label = %Tip


func _process(delta: float) -> void:
	_tip_left -= delta
	if _tip_left <= 0.0:
		_tip_left = TIP_SECONDS
		var known := TIPS.keys().filter(func(tip: String) -> bool: return TIPS[tip] <= Progress.level and tip != _tip.text)
		_tip.text = known.pick_random()


## Quella del gioco; null in una prova senza la scena principale.
static func of(node: Node) -> LoadingScreen:
	var scene := node.get_tree().current_scene
	return scene.get_node_or_null(^"LoadingScreen") as LoadingScreen if scene else null


## Su subito, prima di montare una mappa: montarla ferma il gioco, e il fermo deve trovare questa schermata, non l'ultima immagine.
## La mappa di `where`, se non è già in memoria, si carica qui un pezzo a fotogramma, così la barra cammina (niente fili:
## docs/optimization.md → «Avvio fermo sulla barra»). Poi chi chiama usa `cover`, che la toglie.
func raise(where: PlaceData = null) -> void:
	_bar.value = 0.0
	_tip_left = 0.0
	carried = MOUNTED
	show()
	for n in 2:                            # il tempo che si veda davvero
		await get_tree().process_frame
	if where == null or ResourceLoader.has_cached(where.map_path):
		return
	var parts := ResourceLoader.get_dependencies(where.map_path)
	var held: Array[Resource] = []
	for part in parts:
		held.append(load(part.get_slice("::", 2)))
		_bar.value = MOUNTED * held.size() / parts.size()
		await get_tree().process_frame
	held.append(where.map_scene)           # coi pezzi pronti; da qui la tiene il luogo


## Copre lo schermo, riscalda con gli oggetti raccoglibili di `map` davanti a `player` e si toglie.
func cover(map: GameMap, player: Node3D) -> void:
	if not visible:
		_tip_left = 0.0
	show()
	_from = carried
	carried = 0.0
	_bar.value = _from
	Settings.set_hurry(true)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(_sfx, true)
	GroundMarks.muted = true
	var holder := Node3D.new()
	map.add_child(holder)
	var foes := map.find_children("*", "Enemy", true, false)   # da subito: in una partita nuova i lupi se ne vanno fra un attimo (FirstWolves)
	var hud := get_tree().current_scene.get_node_or_null(^"Hud")
	if hud:
		await hud.warm_up()   # pannelli e vestiti dello zaino: la loro grafica si prepara qui, non al primo tocco. Prima di tutto: aperti spengono il 3D
	await map.show_ahead()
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
			copy.hits = 1 if last else maxi(copy.hits, 2)   # nella base l'originale può essere già a metà
			copy.hit(player.global_position)
	_warm_fight(map, player, holder, foes)
	var no_gpu := DisplayServer.get_name() == "headless"   # prove: niente shader da scaldare, bastano i fotogrammi per assestarsi
	var start := Time.get_ticks_msec()
	var party := LEVEL_UP.instantiate() as Node3D   # la luce del livello nuovo: deve accendersi senza scatti già la prima volta
	holder.add_child(party)
	party.global_position = player.global_position
	await get_tree().process_frame         # almeno un fotogramma anche nelle prove senza GPU
	var quiet_since := start
	var quiet_ms := QUIET_AGAIN_MS if _been.has(map.scene_file_path) else QUIET_MS
	_been[map.scene_file_path] = true
	var count := _pipelines()
	while not no_gpu and Time.get_ticks_msec() - quiet_since < quiet_ms and Time.get_ticks_msec() - start < MAX_MS:
		await get_tree().process_frame
		if _pipelines() != count:
			count = _pipelines()
			quiet_since = Time.get_ticks_msec()
		_progress(0.6 * maxf(_fraction(start, MAX_MS), _fraction(quiet_since, quiet_ms)))
	if is_instance_valid(holder):          # mappa cambiata a metà caricamento: se n'è già andato con lei
		holder.queue_free()
	start = Time.get_ticks_msec()
	var fast := 0
	while fast < FAST_FRAMES and Time.get_ticks_msec() - start < MAX_FAST_MS:
		await get_tree().process_frame
		fast = fast + 1 if no_gpu or get_process_delta_time() * 1000.0 < FAST_MS else 0
		_progress(0.6 + 0.4 * maxf(float(fast) / FAST_FRAMES, _fraction(start, MAX_FAST_MS)))
	_progress(1.0)
	await get_tree().process_frame
	AudioServer.set_bus_mute(_sfx, false)
	GroundMarks.muted = false
	Settings.set_hurry(false)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	hide()


## Il primo scontro: quello che di solito compare la prima volta a metà di un colpo si disegna qui, davanti alla camera e sotto la
## copertura. Tutto figlio di `holder` (se ne va con lui), senza segnali né danni. Una volta per sessione, tranne i nemici di questa
## mappa: effetti di colpo, e come si vedono colpiti e abbattuti, uno per tipo.
func _warm_fight(map: GameMap, player: Node3D, holder: Node3D, foes: Array[Node]) -> void:
	var at := player.global_position + Vector3(0.0, 0.0, 2.0)
	var effects := {}
	var kinds := {}
	for enemy: Variant in foes:
		if not is_instance_valid(enemy):
			continue
		_note_effects(enemy, effects)
		if enemy.health.is_alive() and not kinds.has(enemy.scene_file_path):
			kinds[enemy.scene_file_path] = true
			enemy.warm(holder, at)
	for scene in map.foes_to_come():
		var enemy := scene.instantiate() as Enemy   # mai nella scena: serve solo sapere che effetti ha
		_note_effects(enemy, effects)
		enemy.free()
	for effect: PackedScene in effects:
		var fx := effect.instantiate() as Node3D
		fx.position = at
		holder.add_child(fx)
		if fx is IceBurst:
			fx.spread(Vector3.BACK, 1.0, 360.0, 0.0)
	if map is Barrow:
		CoffinWake.warm(holder, at)
	for staff in _staves(player):          # la bestia del terzo colpo e il suo segno: a ogni caricamento, il bastone può essere nuovo
		FireStag.warm(holder, staff.stag, at)
		HornMark.burn(holder, staff.mark, at, Vector3.FORWARD, 1.0)
	if _fought:
		return
	_fought = true
	Telegraph.circle(holder, at, 1.0, 1.0)
	Telegraph.line(holder, at, Vector3.RIGHT, 2.0, 0.8, 1.0)
	Telegraph.cone(holder, at, Vector3.LEFT, 2.0, 70.0, 1.0)
	GroundCrack.split(holder, at, Vector3.BACK, 1.0)
	FireBlast.spawn(holder, at + Vector3.UP, at.y)
	for glow in [false, true]:
		Burst.spawn(holder, at, {count = 2, glow = glow})
	Flurry.puff(at, 2)
	Litter.toss(Litter.Kind.BLADE, at, 1, at.y)
	var fire := Fire.new()
	holder.add_child(fire)
	fire.global_position = at
	for strong in [false, true]:
		DamageNumber.strong = strong
		DamageNumber.spawn(holder, at, 10.0)
	DamageNumber.strong = false
	var body := Node3D.new()
	holder.add_child(body)
	body.global_position = at
	SweepRing.spawn(body, 1.5)
	HoldMark.put(body, 1.0, Color.WHITE)
	BlowSign.warm(body)
	HitSpark.spawn(holder, at, at + Vector3.BACK)
	for move in WeaponMoves.ALL:
		RuneFlash.spawn(holder, at, move.rune, 1.0)
	WeaponTrail.warm(holder, at)
	var song := GaldrEffect.new()
	holder.add_child(song)
	song.wave(at, 1.0).set_shader_parameter(&"front", 1.0)
	for scene: PackedScene in _weapons(player):
		var weapon := scene.instantiate() as Node3D
		holder.add_child(weapon)
		weapon.global_position = at + Vector3.UP


## Quello che un nemico fa comparire: le particelle quando lo si colpisce e quelle delle sue mosse.
func _note_effects(enemy: Enemy, effects: Dictionary) -> void:
	if enemy.hit_fx:
		effects[enemy.hit_fx] = true
	for move in enemy.data.moves + [enemy.data.death_move]:
		if move and move.fx:
			effects[move.fx] = true


## I bastoni con una bestia nel terzo colpo, in mano o nello zaino.
func _staves(player: Node3D) -> Array:
	return _carried(player).filter(func(item: ItemData) -> bool: return item and item.staff and item.staff.stag).map(func(item: ItemData) -> StaffData: return item.staff)


func _carried(player: Node3D) -> Array:
	return player.inventory.slots.map(func(slot: Inventory.Slot) -> ItemData: return slot.item) + [player.held]


## Modelli delle armi che ha con sé: in mano o nello zaino.
func _weapons(player: Node3D) -> Array:
	var found := {}
	for item: ItemData in _carried(player):
		if item and item.kind == ItemData.Kind.WEAPON and item.held_scene:
			found[item.held_scene] = true
	return found.keys()


## La barra mentre si carica la scena di gioco (titolo).
func follow(value: float) -> void:
	_bar.value = maxf(_bar.value, value)


## La barra non torna mai indietro (una pipeline nuova azzera l'attesa, non l'avanzamento).
func _progress(value: float) -> void:
	_bar.value = maxf(_bar.value, lerpf(_from, 1.0, value))


static func _fraction(since: int, total: int) -> float:
	return clampf(float(Time.get_ticks_msec() - since) / total, 0.0, 1.0)


static func _pipelines() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) \
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION) \
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)
