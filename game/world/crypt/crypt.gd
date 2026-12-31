class_name Crypt
extends Barrow
## Una cripta (docs/dungeon.md → «Cripte»): una discesa corta con le stanze dei tumuli, e in fondo un morto che ha ancora il suo nome.
## Sta dentro la mappa di una terra, lontano da tutto (CryptEntrance): per main si è ancora in quella terra, quindi morire, uscire dal
## gioco e salvare seguono le sue regole. Resta la stessa per tutta la visita: chi risale e riscende trova quello che ha lasciato.

const VAULT := preload("res://game/world/crypt/crypt_vault.tscn")
## La stanza di chi non è un morto come gli altri: si capisce di chi è prima che la bara si apra.
const VAULTS := {
	CryptDeadData.Build.SHIELDED: preload("res://game/world/crypt/crypt_vault_doors.tscn"),
	CryptDeadData.Build.GAUNT: preload("res://game/world/crypt/crypt_vault_den.tscn"),
	CryptDeadData.Build.SWATHED: preload("res://game/world/crypt/crypt_vault_wake.tscn"),
	CryptDeadData.Build.BOUND: preload("res://game/world/crypt/crypt_vault_chains.tscn"),
}
const BY_RING := {
	PlaceData.Difficulty.EASY: preload("res://data/crypts/crypt_easy.tres"),
	PlaceData.Difficulty.MEDIUM: preload("res://data/crypts/crypt_medium.tres"),
	PlaceData.Difficulty.HARD: preload("res://data/crypts/crypt_hard.tres"),
}
const HOMELY_ODDS := 0.25              ## una cosa per la casa nel suo baule
const NO_SEAL := 1                     ## argento al posto del sigillo, quando ce ne sono già abbastanza

var land: PlaceData                    ## la terra che ci sta sopra
var might := 1.0                       ## le prime uscite i nemici valgono meno (ZoneProps.enemy_might): anche qui sotto
var who: CryptDeadData                 ## chi c'è in fondo; vuoto = lo sceglie CryptLog
var vault: CryptVault


func _enter_tree() -> void:
	super()
	# Luce sua: l'Environment di Ambience è uno solo per tutte le mappe, e qui sopra c'è ancora la terra. Lo indossa la camera (`wear_dark`).
	var sky: WorldEnvironment = $Ambience/WorldEnvironment
	sky.environment = sky.environment.duplicate(true)


func _exit_tree() -> void:
	super()
	wear_dark(false)


## Chi esce lo accompagna l'ingresso nella terra (CryptEntrance.come_up).
func _leave() -> void:
	exit_reached.emit()


## La camera vede il buio della cripta al posto della luce della terra.
func wear_dark(on: bool) -> void:
	Settings.set_underground(on)
	var camera := get_viewport().get_camera_3d() if get_viewport() else null
	if camera:
		camera.environment = ($Ambience/WorldEnvironment as WorldEnvironment).environment if on else null


func _prepare() -> void:
	place = land
	data = BY_RING[land.difficulty]
	if who == null:
		who = CryptLog.pick(_rng)
	(data as CryptData).tomb = (CryptDeadData.Attitude.find_key(who.attitude) as String).to_lower()


func most_sides() -> int:
	return 1


func _spreads() -> bool:
	return false


## Una stanza in cui ci si batte c'è sempre: morti nelle nicchie, anche fra le trappole, o due di guardia e un'ascia. Le altre a caso, prima
## o dopo.
func _pick_rooms() -> Array[PackedScene]:
	var ring := data as CryptData
	var middle: Array[PackedScene] = [ring.fights[_rng.randi_range(0, ring.fights.size() - 1)]]
	var quiet := ring.deck.duplicate()
	while middle.size() < ring.rooms and not quiet.is_empty():
		middle.append(quiet.pop_at(_rng.randi_range(0, quiet.size() - 1)))
	if _rng.randf() < 0.5:
		middle.reverse()
	return ([ENTRANCE] as Array[PackedScene]) + middle


func _build_end(holder: Node3D, at: Vector3) -> void:
	vault = VAULTS.get(who.build, VAULT).instantiate()
	holder.add_child(vault)
	vault.position = at
	vault.prepare(who, data, might)
	vault.build(_rng.randi(), _rng.randf() < 0.5)
	vault.fell.connect(_on_dead_fell)
	rooms.append(vault)
	vault.door.opening.connect(_know.bind(rooms.size()))
	for i in rooms.size() - 1:
		_fill(i)
	vault.loot = _without_aside(_dead_loot())
	_exits.append(vault.to_global(vault.way_out))


## Mai tutte le nicchie: una cripta è piccola.
func _graves(room: BarrowRoom) -> Array:
	var all := room.spot("N").duplicate()
	var out := []
	while out.size() < (data as CryptData).niches and not all.is_empty():
		out.append(all.pop_at(_rng.randi_range(0, all.size() - 1)))
	return out


## Chi è rimasto chiuso nella cameretta sapeva chi c'è in fondo: quello che ha graffiato nel muro dice come combatte.
func _plan_side(side: BarrowSide, graves: Array) -> void:
	side.clue = "«%s»" % who.line
	super(side, graves)


func _toughen(enemy: Node, own := data.strength) -> void:
	super(enemy, own * might)


func _enter_room() -> void:
	super()
	if rooms[here] == vault and vault.keeps_shut():
		_shut_behind()


func _dead_loot() -> Dictionary:
	var ring := data as CryptData
	var items := {SILVER: _rng.randi_range(ring.silver.x, ring.silver.y) + (0 if CryptLog.wants_seal(land) else NO_SEAL)}
	items.merge(ring.king_loot)
	if _rng.randf() < HOMELY_ODDS and not ring.homely.is_empty():
		items[ring.homely[_rng.randi_range(0, ring.homely.size() - 1)]] = 1
	var gear: ItemData = ChestLoot.find_gear(land.difficulty, ChestLoot.now(), _rng) if _rng.randf() < ring.gear_odds else null
	if gear:
		items[gear] = 1
		if gear.wears_out():
			vault.worn[gear] = _rng.randf_range(ChestLoot.WORN.x, ChestLoot.WORN.y)
	return items


func _on_dead_fell() -> void:
	if _grate:
		_grate.open()                      # si può tornare a prendere quello che si è lasciato
	CryptLog.beaten(land, who)
