extends Node
## Salvataggio dei progressi (autoload SaveGame): un file JSON per partita, quella aperta è `path`. La prima è `character.json`, le
## altre `character_2.json`, `character_3.json`… accanto (`games`, `open`, `start_another`); si riparte dall'ultima giocata.
## Si salvano zaino, vestiti, oggetto in mano, posizione (x, z), la parte `base` data da chi possiede la base e,
## per le mappe persistenti (la base), lo stato di alberi, rocce e raccoglibili (`world`, dato da GameMap).
## JSON e non .tres: il file è dell'utente e caricare una risorsa può eseguire codice. Gli oggetti si caricano
## solo da path sotto res://data/.
## Formato v2:
##   { version: 2, player: { inventory: [[path, quantità] | null, …], inventory_size: caselle (facoltativo), worn: {slot: path}, held: path | null,
##     health: vita, pos: [x, z], place: path del PlaceData }, base: {…},
##     world: { <id mappa>: { "x,z": "cut" | "gone" | "<colpi rimasti>", enemies: { "x,z": {…} | "gone" } } }, parts: { <id>: {…} } }
## Una casella di un attrezzo, un'arma o un vestito usati ha un terzo valore, l'usura: [path, 1, usura] (Inventory.Slot.wear);
## `held_wear` è quella dell'arma in mano, `worn_wear` ({slot: usura}) quella dei vestiti addosso. `world`, `parts`, `health` e usura
## sono facoltativi (file vecchi senza: mondo intatto, sistemi da zero, vita piena, oggetti nuovi), per questo aggiungerli non cambia
## il formato. Il v2 è lo stesso del v1 con l'usura di oggetti che durano meno (_convert).
## Un sistema nuovo (livelli, stagioni, saga…) salva il suo stato con `register_part`, senza toccare questo file.
## Il salvataggio non si perde mai: `version` è quella del formato, non del gioco (cambia solo se cambia il formato,
## e i file vecchi si convertono in _convert: quello di prima resta in `character.v1.json`); a ogni scrittura il file precedente resta in `.bak` e una volta al giorno una
## copia va in `.day.bak`: se il file manca o non si legge si prova il primo, poi il secondo; un file illeggibile, o con oggetti
## che il gioco non conosce più, viene tenuto a parte prima di essere sovrascritto; un file di una versione più nuova del gioco
## non si sovrascrive.

const VERSION := 2
const BAGS := "res://data/items/bags/"
const DELAY := 2.0   ## secondi dopo il primo cambiamento: una scrittura per raffica
const MIN_HEALTH := 0.2   ## si riparte almeno con questa quota della vita massima: chiudere quasi morti non condanna
const COPIES: Array[String] = ["", ".bak", ".day.bak"]   ## il file e le sue copie, nell'ordine in cui si provano
const SCRIPT_PATH := "user://script/character.json"   ## foto e strumenti (`--script` con la finestra): la partita copiata qui

var path := "user://save/character.json"
## In headless (prove, controlli) non si salva: uno script di prova lo riaccende cambiando anche `path`.
var enabled := DisplayServer.get_name() != "headless"
var day_copy_age := 24.0 * 60.0 * 60.0   ## secondi prima di rifare la copia del giorno (le prove lo accorciano)

## Falso fuori dalla base (zona, mappa del mondo): la posizione non si salva e al riavvio si riparte dallo spawn della mappa.
var save_position := true
## PlaceData della mappa in cui si gioca (la lasciata, sulla mappa del mondo): al riavvio si rientra lì (main).
var place := ""

var _player: Node
var _loaded := {}
var _source := ""         ## file da cui viene `_loaded`: di solito `path`, altrimenti una delle copie
var _base_save: Callable   ## chi possiede la base: restituisce il dizionario da salvare
var _map_saves: Dictionary[StringName, Callable] = {}   ## id mappa → funzione che dà il suo stato
var _parts: Dictionary[StringName, Array] = {}   ## id della parte → [provide, receive] (register_part)
var _skipped := false      ## apply ha saltato oggetti sconosciuti
var _locked := false       ## file di una versione più nuova del gioco: non si scrive
var _timer := Timer.new()


func _ready() -> void:
	if enabled:
		var all := games()
		if not all.is_empty():
			path = all[0].path
	if enabled and "--script" in OS.get_cmdline_args():
		_use_copy()
	_timer.one_shot = true
	_timer.wait_time = DELAY
	_timer.timeout.connect(save)
	add_child(_timer)
	# L'ora delle stazioni di lavoro sta in una classe, non in un autoload: non può registrarsi da sola.
	register_part(&"clock", CraftingStation.save_clock, CraftingStation.load_clock)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save()


## Uno strumento lanciato con la finestra carica la partita vera per mostrarla, ma scrive su una copia: una foto dell'HUD
## riscriveva il personaggio di chi gioca (2026-12-24).
func _use_copy() -> void:
	DirAccess.make_dir_recursive_absolute(SCRIPT_PATH.get_base_dir())
	for copy in COPIES:
		DirAccess.remove_absolute(SCRIPT_PATH + copy)
	if has_save():
		DirAccess.copy_absolute(_first_copy(), SCRIPT_PATH)
	path = SCRIPT_PATH


func has_save() -> bool:
	return _first_copy() != ""


## Il file, o la prima delle copie che c'è ("" = niente).
func _first_copy() -> String:
	for copy in COPIES:
		if FileAccess.file_exists(path + copy):
			return path + copy
	return ""


## Le partite che si leggono, dall'ultima giocata: {path, level, name, days, at (ora dell'ultima scrittura), newer}.
## Le copie tenute a parte (character.<data>.json, character.v1.json) non sono partite.
func games() -> Array[Dictionary]:
	var files := {}
	for file in DirAccess.get_files_at(path.get_base_dir()):
		if file.begins_with("character") and file.get_slice(".", 1) == "json":
			files[path.get_base_dir().path_join(file.get_slice(".", 0) + ".json")] = true
	var out: Array[Dictionary] = []
	for file: String in files:
		for copy in COPIES:
			var data = _read(file + copy)
			if data == null:
				continue
			var parts: Dictionary = data.get("parts", {})
			var progress: Dictionary = parts.get("progress", {})
			out.append({"path": file, "level": maxi(int(progress.get("level", 1)), 1), "name": str(progress.get("name", "")),
					"days": int(parts.get("seasons", {}).get("days", 0)), "at": FileAccess.get_modified_time(file + copy), "newer": data.version > VERSION})
			break
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at > b.at)
	return out


## Passa a un'altra partita (dal titolo, senza PG in gioco): la legge e ogni sistema riceve il suo stato.
func open(file: String) -> Dictionary:
	path = file
	save_position = true
	place = ""
	return load_data()


## Partita nuova in un file suo: quelle che ci sono restano come sono.
func start_another() -> void:
	var dir := path.get_base_dir()
	path = dir.path_join("character.json")
	var number := 1
	while has_save():
		number += 1
		path = dir.path_join("character_%d.json" % number)
	wipe()


## Legge il file ({} = non c'è o non si legge), dà a ogni parte registrata il suo stato e tiene i dati per register_base.
func load_data() -> Dictionary:
	_load_file()
	_deliver_parts()
	return _loaded


## Il file; se manca o non si legge, la scrittura precedente e poi la copia del giorno.
func _load_file() -> Dictionary:
	_loaded = {}
	_locked = false
	if not enabled or not has_save():
		return _loaded
	var data = null
	for copy in COPIES:
		_source = path + copy
		data = _read(_source)
		if data != null:
			break
		push_warning("Salvataggio mancante o illeggibile: %s" % _source)
	if (data == null or _source != path) and FileAccess.file_exists(path):
		_keep_copy(path, true)   # illeggibile: via da lì, o alla prossima scrittura finirebbe sopra il `.bak` buono
	if data == null:
		return _loaded
	if data.version > VERSION:
		push_error("Salvataggio di una versione più nuova del gioco: non si legge e non si sovrascrive")
		_locked = true
		return _loaded
	if data.version < VERSION:
		var before := "%s.v%d.json" % [path.get_basename(), int(data.version)]
		if not FileAccess.file_exists(before):
			DirAccess.copy_absolute(_source, before)
		_convert(data)
	_loaded = data
	return _loaded


## Dal formato del file a VERSION, un passo per versione.
## 1 → 2 (2026-12-28): armi, attrezzi e vestiti durano meno, al peggio il 40% di prima (docs/balance.md → «Quanto durano le cose»).
## L'usura scende allo stesso modo per tutti: niente si trova rotto o logoro da un giorno all'altro.
func _convert(data: Dictionary) -> void:
	if data.version < 2:
		_scale_wear(data, 0.4)
	data.version = VERSION


## L'usura sta nelle caselle ([path, 1, usura]: zaino, bauli, sacchi…), in `held_wear` e nei valori di `worn_wear`.
func _scale_wear(state: Variant, by: float) -> void:
	if state is Array:
		if state.size() == 3 and state[0] is String and state[0].begins_with("res://data/items/"):
			state[2] = float(state[2]) * by
			return
		for part: Variant in state:
			_scale_wear(part, by)
	elif state is Dictionary:
		for key: Variant in state:
			if key == "held_wear":
				state[key] = float(state[key]) * by
			elif key == "worn_wear" and state[key] is Dictionary:
				for slot: Variant in state[key]:
					state[key][slot] = float(state[key][slot]) * by
			else:
				_scale_wear(state[key], by)


## C'è una partita già cominciata, magari di prima che un sistema esistesse: chi si registra da zero può partire «da veterano».
func has_progress() -> bool:
	return not _loaded.is_empty()


## Un sistema salva il suo stato in `parts.<id>`: `provide()` → dizionario (solo tipi JSON), `receive(state)` lo riceve subito
## e di nuovo a ogni lettura del file; {} = partita nuova, si riparte da zero. Gli autoload si registrano nel loro _ready.
func register_part(id: StringName, provide: Callable, receive: Callable) -> void:
	_parts[id] = [provide, receive]
	receive.call(_part(id))


## Un nodo di una scena che si toglie: il suo stato resta quello preso con remember().
func unregister_part(id: StringName) -> void:
	_parts.erase(id)


func _part(id: StringName) -> Dictionary:
	var all: Variant = _loaded.get("parts")
	var state: Variant = all.get(String(id)) if all is Dictionary else null
	return state if state is Dictionary else {}


func _deliver_parts() -> void:
	for id in _parts:
		if _parts[id][1].is_valid():
			_parts[id][1].call(_part(id))


## Mette nel personaggio zaino, vestiti e oggetto in mano letti da load_data. La vita la mette apply_health, la posizione
## la applica main dopo aver caricato la mappa. Niente suoni né notifiche.
func apply(player: Node, data: Dictionary) -> void:
	_skipped = false
	var saved: Dictionary = data.get("player", {})
	var inventory: Inventory = player.inventory
	var cells: Array = saved.get("inventory", [])
	inventory.grow_to(int(saved.get("inventory_size", 0)))   # coi vestiti, sotto, le caselle tornano quelle dello zaino sulla schiena
	for i in mini(cells.size(), inventory.slots.size()):
		var slot: Inventory.Slot = inventory.slots[i]
		var cell = cells[i]
		var item: ItemData = _item(cell[0]) if cell is Array and cell.size() >= 2 else null
		slot.item = item
		slot.quantity = clampi(int(cell[1]), 1, item.max_stack) if item else 0
		slot.wear = float(cell[2]) if item and cell.size() > 2 else 0.0
	inventory.changed.emit()
	var worn := {}
	var worn_wear := {}
	for key in saved.get("worn", {}):
		var item := _item(saved.worn[key])
		if item and item.can_wear():
			worn[item.slot] = item
			worn_wear[item.slot] = float(saved.get("worn_wear", {}).get(key, 0.0))   # file vecchi senza: come nuovi
	if not worn.has(ItemData.Slot.BACK) and inventory.slots.size() > player.room_with(null):
		worn[ItemData.Slot.BACK] = _bag_for(inventory.slots.size())
	var held := _item(saved.get("held"))
	player.restore(worn, held if held and held.can_hold() else null, float(saved.get("held_wear", 0.0)), worn_wear)
	for item_path in in_chests():
		_item(item_path)   # i bauli li legge la base, saltando quello che non conosce: qui si guarda solo se serve la copia
	if _skipped:
		_keep_copy(_source)   # gli oggetti saltati sparirebbero alla prossima scrittura: il file com'era resta a parte


## File di quando uno zaino si «usava» e le caselle restavano per sempre: lo zaino che le dava, o quello che ci va più vicino.
func _bag_for(count: int) -> ItemData:
	var best: ItemData
	for file in ResourceLoader.list_directory(BAGS):
		var bag := load(BAGS + file) as ItemData
		if bag and (best == null or absi(bag.bag_size - count) < absi(best.bag_size - count)):
			best = bag
	return best


## La vita salvata, mai sotto MIN_HEALTH della massima (file vecchi senza: piena). A parte e non in `apply`: prima vestiti,
## livello e rune devono aver detto quanto è la massima.
func apply_health(player: Node, data: Dictionary) -> void:
	var health: Health = player.health
	health.health = clampf(float(data.get("player", {}).get("health", INF)), health.max_health * MIN_HEALTH, health.limit())
	health.health_changed.emit(health.health, health.max_health)


## Da qui in poi salva da solo quando cambiano zaino, vestiti o oggetto in mano.
func track(player: Node) -> void:
	_player = player
	player.inventory.changed.connect(_schedule)
	player.equipment.changed.connect(_schedule)
	player.held_changed.connect(_schedule.unbind(1))


## Chi possiede la base si registra con due funzioni: `provide()` → dizionario da salvare (pezzi
## {piece, cell, edge, data}), `receive(base)` riceve subito quello salvato ({} se non c'è).
func register_base(provide: Callable, receive: Callable) -> void:
	_base_save = provide
	receive.call(_loaded.get("base", {}))


## Una mappa persistente si registra come la base: `provide()` → stato da salvare, `receive(state)` riceve quello salvato.
func register_map(id: StringName, provide: Callable, receive: Callable) -> void:
	_map_saves[id] = provide
	receive.call(_loaded.get("world", {}).get(String(id), {}))


## Mappa tolta dalla scena: il suo stato resta quello preso con remember().
func unregister_map(id: StringName) -> void:
	_map_saves.erase(id)


## Prende lo stato attuale (zaino, base, mappe) senza scrivere il file: prima di togliere una mappa, così rientrando
## la mappa ricaricata lo ritrova anche se il file non si scrive (headless, versione bloccata).
func remember() -> void:
	if _player:
		_loaded = _data()


func save() -> void:
	if not enabled or _locked or not _player:
		return
	_timer.stop()
	var data := _data()
	var text := JSON.stringify(data, "\t")
	# File temporaneo intero e poi solo rinomine (una copia chiederebbe altro spazio): un'interruzione a metà o il disco pieno
	# non rovinano i salvataggi precedenti, e in ogni momento il file o il suo `.bak` c'è.
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if not _write_tmp(text):
		return
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	var err := DirAccess.rename_absolute(path + ".tmp", path)
	if err != OK:
		push_error("Salvataggio non rinominato: %s" % error_string(err))
	_loaded = data   # chi si registra di nuovo (mappa ricaricata) riceve lo stato attuale
	var day_copy := path + ".day.bak"
	if absf(Time.get_unix_time_from_system() - FileAccess.get_modified_time(day_copy)) >= day_copy_age and _write_tmp(text):
		DirAccess.rename_absolute(path + ".tmp", day_copy)


## Scrive `text` nel file temporaneo e lo rilegge: col disco pieno ne resta solo un pezzo, che si butta. false = non scritto.
func _write_tmp(text: String) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if not file:
		push_error("Salvataggio non scritto: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(tmp) == text:
		return true
	push_error("Salvataggio non scritto per intero (disco pieno?): restano quelli di prima")
	DirAccess.remove_absolute(tmp)
	return false


func _data() -> Dictionary:
	var cells := []
	for slot: Inventory.Slot in _player.inventory.slots:
		cells.append(slot.to_save())
	var worn := {}
	var worn_wear := {}
	for slot: int in _player.equipment.worn:
		worn[ItemData.Slot.find_key(slot)] = _player.equipment.worn[slot].resource_path
		worn_wear[ItemData.Slot.find_key(slot)] = snappedf(_player.equipment.wear[slot], 0.01)
	var pos: Vector3 = _player.global_position
	var health: Health = _player.health
	return {
		"version": VERSION,
		"player": {
			"inventory": cells,
			"inventory_size": _player.inventory.slots.size(),
			"worn": worn,
			"worn_wear": worn_wear,
			"held": _player.held.resource_path if _player.held else null,
			"held_wear": _player.held_wear,
			"health": snappedf(health.health + health.mending() if health.is_alive() else health.max_health, 0.01),   # con la cura in corso; da morto: rinasce con la vita piena
			"pos": [pos.x, pos.z] if save_position else [],
			"place": place,
		},
		"base": _base_save.call() if _base_save.is_valid() else _loaded.get("base", {}),   # nessuno la possiede ancora: resta quella letta
		"world": _world(),
		"parts": _part_states(),
	}


## Stato delle parti: quelle registrate dicono il loro, le altre (di un sistema non caricato) restano come lette.
func _part_states() -> Dictionary:
	var read: Variant = _loaded.get("parts")
	var out: Dictionary = read.duplicate() if read is Dictionary else {}
	for id in _parts:
		if _parts[id][0].is_valid():
			out[String(id)] = _parts[id][0].call()
	return out


## Stato delle mappe: quelle registrate dicono il loro, le altre restano come lette.
func _world() -> Dictionary:
	var out: Dictionary = _loaded.get("world", {}).duplicate()
	for id in _map_saves:
		if _map_saves[id].is_valid():
			out[String(id)] = _map_saves[id].call()
	return out


## Un pezzo con questo id è costruito nella base (anche con la base non caricata: si guarda lo stato ricordato).
## Sblocca le ricette del Crafting che chiedono una stazione (RecipeData.station).
func has_built(piece_id: String) -> bool:
	var base: Dictionary = _base_save.call() if _base_save.is_valid() else _loaded.get("base", {})
	return base.get("pieces", []).any(func(p: Variant) -> bool: return p is Dictionary and p.get("piece") == piece_id)


## Cosa c'è nei bauli della base, anche da fuori (si guarda lo stato ricordato): path dell'oggetto → quantità.
func in_chests() -> Dictionary:
	var out := {}
	var base: Dictionary = _base_save.call() if _base_save.is_valid() else _loaded.get("base", {})
	for piece: Variant in base.get("pieces", []):
		if not piece is Dictionary or not str(piece.get("piece")).begins_with("build_chest"):
			continue
		var data: Variant = piece.get("data")
		if not (data is Dictionary and data.get("items") is Array):
			continue
		for cell: Variant in data["items"]:
			if cell is Array and cell.size() >= 2 and cell[0] is String:
				out[cell[0]] = int(out.get(cell[0], 0)) + int(cell[1])
	return out


## Nel file letto quell'oggetto c'è, nello zaino, in mano o nei bauli (Progress: da dove riparte chi giocava prima dei livelli).
func had(item: ItemData) -> bool:
	var saved: Dictionary = _loaded.get("player", {})
	return saved.get("held") == item.resource_path or in_chests().has(item.resource_path) or saved.get("inventory", []).any(
			func(cell: Variant) -> bool: return cell is Array and not cell.is_empty() and cell[0] == item.resource_path)


## Il file c'è ma l'ha scritto una versione più nuova del gioco: non si può continuare da qui (schermata del titolo).
func is_newer() -> bool:
	return _locked


## Vestiti e arma in mano scritti nel file, senza bisogno del PG (Forza nella schermata del titolo).
func gear_of(data: Dictionary) -> Array[ItemData]:
	var saved: Dictionary = data.get("player", {})
	var out: Array[ItemData] = []
	for item_path: Variant in saved.get("worn", {}).values() + [saved.get("held")]:
		var item := _item(item_path)
		if item:
			out.append(item)
	return out


## Si torna al titolo: si scrive tutto e si lascia andare il PG, da qui nessuno salva più finché non si rientra in gioco.
func leave() -> void:
	save()
	_timer.stop()
	_player = null
	_base_save = Callable()
	_map_saves.clear()


## Riparte da zero subito (menu cheat): `wipe` e la scena principale si ricarica.
func new_game() -> void:
	wipe()
	get_tree().reload_current_scene()


## Da capo nello stesso file: com'era resta a parte con data e ora, le altre copie si tolgono (senza il file si ricomincerebbe da
## quelle) e ogni sistema torna da zero. Chi apre poi la scena principale non trova un file: zaino vuoto, base intatta, casetta.
func wipe() -> void:
	_timer.stop()
	if has_save():
		_keep_copy(_first_copy(), true)
	for copy: String in [".bak", ".day.bak"]:
		if FileAccess.file_exists(path + copy):
			DirAccess.remove_absolute(path + copy)
	_locked = false
	_player = null   # fino alla ricarica nulla si scrive (save esce senza PG)
	_loaded = {}
	_base_save = Callable()
	_map_saves.clear()
	save_position = true
	place = ""
	_deliver_parts()   # livelli, stagione, saga: da zero


## Salvataggio tra DELAY secondi (es. la base è cambiata): una scrittura per raffica.
func save_soon() -> void:
	_schedule()


## Dizionario del salvataggio, null se il file manca o non è un salvataggio.
func _read(file_path: String):
	var data = JSON.parse_string(FileAccess.get_file_as_string(file_path)) if FileAccess.file_exists(file_path) else null
	return data if data is Dictionary and (data.get("version") is float or data.get("version") is int) else null


## Copia di un file com'è ora accanto all'originale, con data e ora (character.20261214-153000.json); `move` = lo sposta lì.
func _keep_copy(file_path: String, move := false) -> void:
	var copy := path.get_basename() + Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-") \
			.insert(0, ".") + ".json"
	if move:
		DirAccess.rename_absolute(file_path, copy)
	else:
		DirAccess.copy_absolute(file_path, copy)
	push_warning("Copia del salvataggio tenuta in %s" % copy)


func _schedule() -> void:
	if _timer.is_stopped():
		_timer.start()


## Oggetto da un path del salvataggio: solo ItemData sotto res://data/, il resto è saltato con un avviso.
func _item(item_path) -> ItemData:
	if item_path == null:
		return null
	var p := str(item_path).simplify_path()
	var item: ItemData = null
	if p.begins_with("res://data/") and ResourceLoader.exists(p):
		item = load(p) as ItemData
	if not item:
		_skipped = true
		push_warning("Salvataggio: oggetto sconosciuto saltato: %s" % p)
	return item
