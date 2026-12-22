class_name Raid
extends Node3D
## L'assalto (docs/gameplay.md → «Assalto»): il giocatore suona il corno quando è pronto, i morti vengono a spegnere il fuoco
## in tre ondate e bisogna tenerlo acceso. Un nodo della base (gruppo `raid`): corno, ondate, vita del fuoco, premi. Dei muri si
## occupa RaidWalls, di luce, tamburi e fiaccole RaidMood; chi marcia lo fa Enemy (`march_to`).
## Non si perde mai niente: perso o vinto i muri tornano su, i nemici spariscono, nel salvataggio resta solo chi si è vinto
## (parte `raid`) e il baule non ancora svuotato. Uscire dalla base o chiudere il gioco = l'assalto finisce lì.

signal changed                                 ## fase, ondata o nemici: la barra dell'HUD si rinfresca
signal fire_changed(left: float)               ## il fuoco è stato colpito, ne resta 0–1

enum Phase { OFF, READY, WAVE, PAUSE }

const GROUP := &"raid"
const DIR := "res://data/raids/"
const FROM_HEARTH := 2                         ## gradino del focolare da cui il corno sta in piedi
const READY_TIME := 15.0
const PAUSE_TIME := 12.0
const BREATH := 0.3                            ## quota di vita che il fuoco ridà quando un'ondata è respinta
const WAVES := 3
const MOST := 6                                ## vivi insieme
const MOST_HUMANOIDS := 4                      ## di cui con lo scheletro del PG
const BLOWS := 40.0                            ## colpi che spengono il fuoco
const LEADER_BLOW := 2.0                       ## quelli del capo valgono di più
const HUNTERS := 2                             ## quanti alla volta lasciano la strada per il PG appena lo vedono: gli altri pensano al fuoco
const SHY := 2.2                               ## metri a cui si girano gli altri: solo se è fra i piedi
const LIFE := 0.4                              ## vita dei nemici: questa quota…
const LIFE_STEP := 0.07                        ## …più questa a livello
const BORDER := 29.0                           ## metri dal centro della base a cui sbucano, dentro la nebbia
const SPREAD := 9.0                            ## e quanto si allargano sul lato
const SPAWN_EVERY := 1.4
const FLAMES: PackedFloat32Array = [0.0, 0.3, 0.6]   ## fiamme accese: sopra queste quote di fuoco
const FLAME_SHARE: PackedFloat32Array = [0.0, 0.5, 0.75, 1.0]   ## quanto del baule, per fiamme accese
const FAME_FIRST := Vector2i(150, 50)          ## Fama della prima vittoria: fissa, a livello
const FAME_AGAIN := Vector2i(100, 25)
const OFFER_EVERY := 4                         ## uscite tra un invito e l'altro
const EMBER_TIME := 40.0                       ## perso, il fuoco riprende in tanti secondi
const SIDES := {&"nord": Vector3.FORWARD, &"sud": Vector3.BACK, &"est": Vector3.RIGHT, &"ovest": Vector3.LEFT}
const FROM := {&"nord": "da nord", &"sud": "da sud", &"est": "da est", &"ovest": "da ovest"}
const ICON := preload("res://assets/ui/icons/ui_war_horn_base_icon_v01.svg")
const CHEST := preload("res://game/world/ruins/ruin_chest.tscn")

@export var plot: BasePlot
@export var horn: Node3D
@export var walls: RaidWalls
@export var mood: RaidMood
@export var enemies: Node3D                    ## chi viene sta sotto qui: mai nel salvataggio della base

var phase := Phase.OFF
var data: RaidData                             ## l'assalto in corso
var wave := 0
var fire := 1.0
var sides: Array[StringName] = []              ## da dove arriva l'ondata annunciata o in corso
var won: Array[int] = []                       ## livelli già vinti
var _won_day := -1                             ## giornata dell'ultima vittoria: una sola per ritorno
var _offer_day := 0                            ## giornata dell'ultimo invito, o dell'ultimo assalto
var _all: Array[RaidData] = []
var _left := 0.0                               ## secondi che mancano nella fase
var _to_come: Array[PackedScene] = []
var _ready_one: Enemy                          ## il prossimo, già pronto: aspetta che ci sia posto
var _send_in := 0.0
var _sent := 0
var _alive: Array[Enemy] = []
var _leader: Enemy
var _chest: Node3D
var _saved_chest := {}
var _exit := Node3D.new()                      ## dove se ne vanno a cose finite
var _asked := false                            ## ha già risposto «Resto» in questa visita alla nebbia


func _ready() -> void:
	add_to_group(GROUP)
	add_child(_exit)
	for file in ResourceLoader.list_directory(DIR):
		if file.ends_with(".tres"):
			_all.append(load(DIR + file))
	_all.sort_custom(func(a: RaidData, b: RaidData) -> bool: return a.level < b.level)
	enemies.child_entered_tree.connect(func(node: Node) -> void:
		if node is Enemy:
			_enlist.call_deferred(node))
	Hearth.changed.connect(_place_horn)
	GameEvents.player_died.connect(func(_place: PlaceData) -> void: lose(true))
	GameEvents.place_entered.connect(func(_place: PlaceData) -> void: _offer())
	SaveGame.register_part(&"raid", _save, _load)
	set_physics_process(false)
	_place_horn.call_deferred()                # dopo BasePlot, che mette il focolare


func _exit_tree() -> void:
	SaveGame.unregister_part(&"raid")


## L'assalto della mappa di adesso è in corso (Costruzione e uscita ne tengono conto).
static func running(tree: SceneTree) -> bool:
	var raid := tree.get_first_node_in_group(GROUP) as Raid
	return raid != null and raid.is_running()


func is_running() -> bool:
	return phase != Phase.OFF


func levels() -> Array[RaidData]:
	return _all


func is_known() -> bool:
	return Hearth.level >= FROM_HEARTH


## Perché adesso no, in una riga; "" = si può suonare.
func why_not(raid: RaidData) -> String:
	if is_running():
		return "Stanno già arrivando"
	if raid.level > Hearth.level:
		return "Focolare %d" % raid.level
	if _won_day == Seasons.days:
		return "Dopo la prossima uscita"
	return ""


## Quello che si propone da sé: il primo mai vinto, o il più alto.
func suggested() -> RaidData:
	var best := _all[0]
	for raid in _all:
		if raid.level <= Hearth.level:
			best = raid
			if not raid.level in won:
				break
	return best


## Fiamme ancora accese, 0–3.
func flames() -> int:
	return Array(FLAMES).filter(func(from: float) -> bool: return fire > from).size()


## Chi è in piedi adesso.
func alive() -> Array[Enemy]:
	return _alive


func enemies_left() -> int:
	return _alive.size() + _to_come.size() + int(_ready_one != null)


## Secondi al prossimo arrivo (attesa iniziale e pause).
func seconds_left() -> int:
	return ceili(_left)


## Da dove sbucano, per la freccia sullo schermo e la minimappa.
func entrances() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for side in sides:
		out.append(_on_side(side, 0.0))
	return out


# --- il corso dell'assalto ------------------------------------------------

func start(raid: RaidData) -> void:
	if why_not(raid) != "":
		return
	data = raid
	wave = 0
	fire = 1.0
	_asked = false
	_offer_day = Seasons.days
	_leader = null
	phase = Phase.READY
	_left = READY_TIME
	horn.sound()
	horn.use.active = false
	walls.rise(plot)
	mood.begin(sides_of_next())
	GameEvents.announced.emit("Arrivano %s" % _words(), "Tieni acceso il fuoco per tre ondate")
	get_tree().call_group(&"raid_bar", &"follow", self)
	set_physics_process(true)
	changed.emit()


## Sceglie i lati della prossima ondata: mai lo stesso di prima, due nell'ultima.
func sides_of_next() -> Array[StringName]:
	var free: Array = SIDES.keys().filter(func(side: StringName) -> bool: return not side in sides)
	free.shuffle()
	sides.assign(free.slice(0, 2 if wave == WAVES - 1 else 1))
	return sides


func _words() -> String:
	return " e ".join(sides.map(func(side: StringName) -> String: return FROM[side]))


func _physics_process(delta: float) -> void:
	_watch_exit()
	match phase:
		Phase.READY, Phase.PAUSE:
			_left -= delta
			if _left <= 0.0:
				_begin_wave()
		Phase.WAVE:
			_send_in -= delta
			if _send_in <= 0.0:
				_send()
			if _to_come.is_empty() and not _ready_one and _alive.is_empty():
				_end_wave()


func _begin_wave() -> void:
	wave += 1
	phase = Phase.WAVE
	_to_come = data.wave(wave)
	_send_in = 0.0
	_sent = 0
	mood.wave(wave)
	changed.emit()


func _end_wave() -> void:
	if wave == WAVES:
		_win()
		return
	phase = Phase.PAUSE
	_left = PAUSE_TIME
	var player := get_tree().get_first_node_in_group(&"player")
	if player and Health.of(player).is_alive():
		Health.of(player).heal(Health.of(player).max_health * BREATH)
	mood.show_sides(sides_of_next())
	GameEvents.announced.emit("Ondata respinta", ("L'ultima arriva %s" if wave == WAVES - 1 else "La prossima arriva %s") % _words())
	changed.emit()


## Il prossimo entra se c'è posto: al massimo MOST vivi, e MOST_HUMANOIDS con lo scheletro del PG.
func _send() -> void:
	_send_in = SPAWN_EVERY
	if not _ready_one:
		if _to_come.is_empty():
			return
		_ready_one = _to_come.pop_front().instantiate()
	var human := _ready_one.get_node(^"Model") is HumanoidModel
	if _alive.size() >= MOST or (human and _alive.filter(func(e: Enemy) -> bool: return e.get_node(^"Model") is HumanoidModel).size() >= MOST_HUMANOIDS):
		return
	var enemy := _ready_one
	_ready_one = null
	enemy.position = _entry(sides[_sent % sides.size()])
	_sent += 1
	if wave == WAVES and data.leader and _to_come.is_empty():
		_leader = enemy
	enemies.add_child(enemy)


## Chi entra (anche i compagni chiamati da un capo) prende la vita del livello e marcia verso il fuoco.
func _enlist(enemy: Enemy) -> void:
	if not is_running() or enemy in _alive:
		return
	enemy.spoils = false
	enemy.health.max_health = roundf(enemy.data.max_health * (LIFE + LIFE_STEP * data.level))
	enemy.health.health = enemy.health.max_health
	enemy.struck.connect(_on_struck.bind(enemy))
	enemy.health.died.connect(func() -> void:
		_alive.erase(enemy)
		_share_out()
		changed.emit())
	_alive.append(enemy)
	_share_out()
	enemy.march_to(plot.hearth, walls.road)
	mood.maybe_torch(enemy)
	changed.emit()


func _share_out() -> void:
	for i in _alive.size():
		_alive[i].march_sight = Enemy.MARCH_SIGHT if i < HUNTERS else SHY


func _on_struck(what: Node3D, damage: float, by: Enemy) -> void:
	if not is_running():
		return
	if what != plot.hearth:
		walls.hit(what, damage, by.global_position)
		return
	fire = maxf(fire - (LEADER_BLOW if by == _leader else 1.0) / BLOWS, 0.0)
	plot.hearth.take_blow(fire)
	mood.hearth_struck(plot.hearth.global_position)
	fire_changed.emit(fire)
	if fire <= 0.0:
		lose(false)


func _win() -> void:
	var first := not data.level in won
	var lit := flames()
	_won_day = Seasons.days
	mood.won()
	_finish()
	if first:
		won.append(data.level)
		Progress.add(FAME_FIRST.x + FAME_FIRST.y * data.level, "Assalto respinto")
		Saga.give(data.first_prize)
	else:
		Progress.add(FAME_AGAIN.x + FAME_AGAIN.y * data.level, "Assalto respinto")
		_put_chest(data, lit)
	GameEvents.announced.emit("Il fuoco ha tenuto", "Uno stendardo da appendere in casa" if first
			else "Il baule accanto al fuoco è tuo" if lit == 3 else "Il baule accanto al fuoco è tuo: più fiamme accese, più roba")
	GameEvents.happened.emit(&"raid", StringName(str(data.level)))
	plot.hearth.strength = 1.0
	SaveGame.save_soon()


## Il fuoco è spento, o il PG è a terra: chi è rimasto se ne va ridendo. Si può risuonare quando si vuole.
func lose(died: bool) -> void:
	if not is_running():
		return
	mood.lost(plot.hearth.global_position)
	var leaving := _alive.duplicate()
	_exit.global_position = _on_side(sides[0], 0.0) + SIDES[sides[0]] * 8.0
	_finish()
	for enemy: Enemy in leaving:
		enemy.truce = true
		enemy.march_to(_exit)
		get_tree().create_timer(6.0, false).timeout.connect(func() -> void:
			if is_instance_valid(enemy) and enemy.state != Enemy.State.DEAD:
				enemy.fade_away())
	_smoulder()
	var player := get_tree().get_first_node_in_group(&"player")
	if player:
		player.stats.remove_buff(Hearth.RESTED)
	if not died:
		GameEvents.announced.emit("Il fuoco è spento", "Se ne vanno ridendo. I muri tornano su: il legno è ancora lì")


## Il fuoco riprende da solo dalla brace.
func _smoulder() -> void:
	plot.hearth.strength = 0.0
	plot.hearth.create_tween().tween_property(plot.hearth, ^"strength", 1.0, EMBER_TIME)


## Se ne va dalla base nel mezzo: niente premio, tutto come prima.
func call_off() -> void:
	if not is_running():
		return
	for enemy in _alive.duplicate():
		enemy.queue_free()
	mood.calm()
	_finish()
	plot.hearth.strength = 1.0


func _finish() -> void:
	phase = Phase.OFF
	set_physics_process(false)
	_to_come.clear()
	if _ready_one:
		_ready_one.free()
		_ready_one = null
	_alive.clear()
	walls.restore()
	horn.use.active = true
	changed.emit()


# --- da dove arrivano -----------------------------------------------------

func _on_side(side: StringName, along: float) -> Vector3:
	var out: Vector3 = SIDES[side]
	var hearth := plot.hearth.global_position
	var p := out * BORDER + (Vector3(hearth.x + along, 0, 0) if out.x == 0.0 else Vector3(0, 0, hearth.z + along))
	var height := Ground.height((get_parent() as GameMap).terrain.data, p)
	return Vector3(p.x, height if is_finite(height) else hearth.y, p.z)


## Un posto libero su quel lato: niente tronchi né massi sotto i piedi.
func _entry(side: StringName) -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	query.shape = ball
	query.collision_mask = 1
	var at := _on_side(side, 0.0)
	for i in 14:
		at = _on_side(side, randf_range(-SPREAD, SPREAD))
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.2)
		if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			break
	return at


# --- uscire dalla base ----------------------------------------------------

## Vero = si può uscire. Durante l'assalto prima si chiede (main): «Vado via» lo chiude senza premio.
func lets_leave() -> bool:
	if not is_running():
		return true
	if not _asked:
		_asked = true
		get_tree().call_group(&"raid_bar", &"ask_to_leave", self)
	return false


func _watch_exit() -> void:
	if not _asked:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var edge := get_parent().get_node(^"MapEdge") as MapEdge
	if player and maxf(absf(player.global_position.x), absf(player.global_position.z)) < edge.exit_at - 1.5:
		_asked = false


# --- il corno e l'invito --------------------------------------------------

func _place_horn() -> void:
	horn.stand(plot.hearth.global_position, is_known())


## Ogni tanto, tornando a casa, un avviso solo: non scade e non costa niente ignorarlo.
func _offer() -> void:
	if not is_known() or is_running() or Seasons.days - _offer_day < OFFER_EVERY:
		return
	_offer_day = Seasons.days
	SaveGame.save_soon()
	GameEvents.notice.emit(ICON, "Vogliono il fuoco", "Si vede da lontano. Quando sei pronto, suona il corno")


# --- il baule e il salvataggio --------------------------------------------

func _put_chest(raid: RaidData, lit: int) -> void:
	var items := {}
	for item in raid.spoils:
		items[item] = maxi(roundi(raid.spoils[item] * FLAME_SHARE[lit]), 1)
	_chest_at(_free_spot())
	_chest.fill(items)
	_watch_chest()


func _chest_at(at: Vector3) -> void:
	if not is_instance_valid(_chest):
		_chest = CHEST.instantiate()
		add_child(_chest)
	_chest.global_position = at
	_chest.look_at(Vector3(plot.hearth.global_position.x, at.y, plot.hearth.global_position.z), Vector3.UP, true)


func _watch_chest() -> void:
	var loot := LootContainer.of(_chest)
	loot.changed.connect(SaveGame.save_soon)
	loot.emptied.connect(func() -> void:
		var chest := _chest
		_chest = null
		SaveGame.save_soon()
		var tween := chest.create_tween()
		tween.tween_interval(1.5)
		tween.tween_property(chest, ^"position:y", chest.position.y - 0.9, 1.0)
		tween.tween_callback(chest.queue_free))


## Un posto libero a due passi dal fuoco.
func _free_spot() -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.55
	query.shape = ball
	query.collision_mask = 1
	var hearth := plot.hearth.global_position
	for ring: float in [2.0, 2.8, 3.6, 4.6]:
		for i in 8:
			var at := hearth + Vector3.BACK.rotated(Vector3.UP, i * TAU / 8.0 + 0.4) * ring
			query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.75)
			if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				return at
	return hearth + Vector3.BACK * 2.0


func _save() -> Dictionary:
	var out := {"won": won, "won_day": _won_day, "offer_day": _offer_day}
	if is_instance_valid(_chest):
		out["chest"] = {"at": [_chest.global_position.x, _chest.global_position.z], "loot": LootContainer.of(_chest).to_save()}
	elif not _saved_chest.is_empty():
		out["chest"] = _saved_chest
	return out


func _load(saved: Dictionary) -> void:
	won.clear()
	for level in saved.get("won", []) if saved.get("won") is Array else []:
		won.append(int(level))
	_won_day = int(saved.get("won_day", -1))
	_offer_day = int(saved.get("offer_day", 0))
	if is_instance_valid(_chest):
		_chest.queue_free()
		_chest = null
	_saved_chest = saved.get("chest", {}) if saved.get("chest") is Dictionary else {}
	if not _saved_chest.is_empty():
		_restore_chest.call_deferred()


func _restore_chest() -> void:
	var at: Array = _saved_chest.get("at", [])
	var loot: Variant = _saved_chest.get("loot")
	if at.size() == 2 and loot is Array and is_inside_tree():
		_chest_at(Vector3(float(at[0]), plot.hearth.global_position.y, float(at[1])))
		_chest.fill({})
		LootContainer.of(_chest).load_saved(loot)
		_watch_chest()
	_saved_chest = {}
