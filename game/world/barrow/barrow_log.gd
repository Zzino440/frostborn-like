class_name BarrowLog
## Quello che resta fra una discesa e l'altra (parte di salvataggio `barrows`): porte già aperte coi sigilli, discese senza un
## oggetto unico, record delle profondità. La discesa in corso non si salva: chi esce dal gioco si ritrova davanti alla porta.

const PITY := 5                        ## discese al massimo prima di un oggetto unico: 20% la prima, 40% la seconda…

static var open_doors: Array[StringName] = []      ## tumuli aperti: si rientra senza sigilli finché il loro re non cade
static var dry_runs: Dictionary[StringName, int] = {}   ## re abbattuti di fila senza un oggetto unico, per tumulo
static var depth_record := 0
static var go_deeper := false          ## la prossima discesa è nel tumulo senza fondo (lo dice la modale della mappa)
static var _ready := false


## Si aggancia al salvataggio la prima volta che serve (mappa del mondo o tumulo).
static func ensure() -> void:
	if _ready:
		return
	_ready = true
	SaveGame.register_part(&"barrows", _save, _load)
	SaveGame.register_part(&"depths", func() -> Dictionary: return {"record": depth_record},
			func(state: Dictionary) -> void: depth_record = maxi(int(state.get("record", 0)), 0))


static func is_open(place: PlaceData) -> bool:
	ensure()
	return place.id in open_doors


## «Apri ed entra»: la prima volta spende i sigilli, poi la porta resta aperta finché il re è in piedi.
static func open_door(place: PlaceData) -> bool:
	ensure()
	if place.id in open_doors:
		return true
	if not Progress.open_barrow(place):
		return false
	open_doors.append(place.id)
	SaveGame.save_soon()
	return true


## Il re è caduto: la prossima volta la porta chiede di nuovo un sigillo.
static func close_door(id: StringName) -> void:
	open_doors.erase(id)
	SaveGame.save_soon()


## Tocca un oggetto unico? La probabilità sale a ogni discesa a vuoto (`roll` fra 0 e 1), sicuro alla quinta.
static func unique_due(id: StringName, roll: float, trials := 0) -> bool:
	var odds := unique_odds(id, trials)
	var due := roll * PITY < odds or odds == PITY
	dry_runs[id] = 0 if due else odds
	return due


## Quante probabilità ha su `PITY` chi scende adesso: ogni braciere acceso vale una discesa a vuoto in più.
static func unique_odds(id: StringName, trials := 0) -> int:
	ensure()
	return mini(dry_runs.get(id, 0) + 1 + trials, PITY)


static func reached(depth: int) -> void:
	ensure()
	if depth > depth_record:
		depth_record = depth
		SaveGame.save_soon()


static func _save() -> Dictionary:
	var dry := {}
	for id in dry_runs:
		dry[String(id)] = dry_runs[id]
	return {"open": open_doors.map(func(id: StringName) -> String: return String(id)), "dry": dry}


static func _load(state: Dictionary) -> void:
	open_doors.clear()
	dry_runs.clear()
	var open: Variant = state.get("open")
	if open is Array:
		for id: Variant in open:
			if id is String:
				open_doors.append(StringName(id))
	var dry: Variant = state.get("dry")
	if dry is Dictionary:
		for id: Variant in dry:
			dry_runs[StringName(str(id))] = int(dry[id])
