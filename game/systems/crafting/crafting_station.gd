class_name CraftingStation
extends StaticBody3D
## Stazione di lavoro della base (banco, fucina: docs/gameplay.md → «Stazioni e metallo»). È un pezzo del recinto
## (BuildPieceData.Kind.STATION) e sta nel gruppo dei contenitori: il PG la apre col pulsante contestuale come un
## baule, e l'HUD apre il Crafting con le sole ricette di `station` (RecipeData.station).
## Ricette `queued` (fusioni): si pagano subito e vanno in coda; lavorano da sole a tempo assoluto (ora d'inizio salvata),
## anche con la base non caricata, e il risultato finisce nell'uscita (un LootContainer da `output_size` caselle).
## Nessun _process: i pezzi pronti si contano quando si guarda (`update`) e con un Timer da 1 s finché c'è coda.

signal changed
signal produced   ## uno o più pezzi della coda sono passati nell'uscita (suono «pronto» della fucina)

## Solo per le prove: secondi aggiunti all'orologio (avanzare il tempo senza aspettare).
static var clock_offset := 0.0

@export var station := &""              ## id delle ricette che fa (RecipeData.station)
@export var title := ""                 ## titolo del pannello Crafting
@export var queue_size := 0             ## fusioni in coda al massimo (0 = niente coda)
@export var output_size := 0            ## caselle d'uscita (0 = niente uscita)
@export var work_sound: AudioStream     ## lavoro durante la barra del Crafting (null = coltello del pannello)
@export var work_beat := Vector2.ZERO   ## pausa a caso tra due colpi di `work_sound` (s); zero = quella del pannello

var queue: Array[RecipeData] = []
var started_at := 0.0                   ## ora (unix, s) d'inizio della prima fusione in coda
var output: LootContainer
var _timer := Timer.new()


static func now() -> float:
	return Time.get_unix_time_from_system() + clock_offset


func _init() -> void:
	output = LootContainer.new()
	output.keep = true
	add_child(output)
	_timer.wait_time = 1.0
	_timer.timeout.connect(update)
	add_child(_timer)


func _ready() -> void:
	output.inventory.size = output_size
	output.changed.connect(changed.emit)
	if collision_layer != 0:           # il fantasma della Costruzione ha layer 0: non si apre
		add_to_group(LootContainer.GROUP)
	update()


## Mette in coda la ricetta togliendo subito gli ingredienti dallo zaino. false = coda piena o mancano materiali.
func enqueue(recipe: RecipeData, inventory: Inventory) -> bool:
	if queue.size() >= queue_size:
		return false
	for item in recipe.ingredients:
		if not inventory.has_item(item, recipe.ingredients[item]):
			return false
	for item in recipe.ingredients:
		inventory.remove_item(item, recipe.ingredients[item])
	if queue.is_empty():
		started_at = now()
	queue.append(recipe)
	_changed()
	return true


## Sposta nell'uscita le fusioni finite. Con l'uscita piena la coda aspetta: il pezzo pronto resta in testa.
func update() -> void:
	var moved := false
	var t := now()
	while not queue.is_empty():
		var head := queue[0]
		var done_at := started_at + head.craft_time
		if t < done_at or not output.inventory.can_add(head.result, head.result_quantity):
			break
		output.inventory.add_item(head.result, head.result_quantity)
		queue.pop_front()
		started_at = done_at   # la prossima parte quando è finita questa
		moved = true
	if not queue.is_empty() and t > started_at + queue[0].craft_time:
		started_at = t - queue[0].craft_time   # uscita piena: la testa resta pronta, la coda dietro non corre avanti
	if is_inside_tree():
		if queue.is_empty():
			_timer.stop()
		elif _timer.is_stopped():
			_timer.start()
	if moved:
		produced.emit()
		_changed()


## Avanzamento della fusione in testa (0–1); 0 senza coda.
func progress() -> float:
	if queue.is_empty():
		return 0.0
	return clampf((now() - started_at) / queue[0].craft_time, 0.0, 1.0)


func is_idle() -> bool:
	return queue.is_empty() and output.is_empty()


## Stato per il salvataggio (in `base.pieces[].data`): coda per percorso, ora d'inizio, uscita.
func to_save() -> Dictionary:
	return {"queue": queue.map(func(r: RecipeData) -> String: return r.resource_path),
			"started_at": started_at, "items": output.to_save()}


func load_saved(data: Dictionary) -> void:
	queue.clear()
	for p in data.get("queue", []):
		var path := str(p).simplify_path()
		var recipe := load(path) as RecipeData if path.begins_with("res://data/") and ResourceLoader.exists(path) else null
		if recipe:
			queue.append(recipe)
	started_at = float(data.get("started_at", now()))
	if data.get("items") is Array:
		output.load_saved(data["items"])
	update()


func _changed() -> void:
	changed.emit()
