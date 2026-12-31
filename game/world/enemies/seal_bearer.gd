class_name SealBearer
extends MeshInstance3D
## Il portasigillo (docs/progression.md → «Le terre»): a ogni uscita, dalla seconda in un anello, un nemico forte della terra
## ha con sé un pezzo del sigillo che apre il tumulo di quell'anello. Sta lontano dall'arrivo con una guardia (due nelle terre rosse); si
## riconosce dal suo segno sulla minimappa e dal chiarore ghiaccio ai piedi (questo nodo, figlio suo). Abbattuto, il sigillo è
## del PG: non passa dal bottino e non si perde.
## Prende il posto di uno dei nemici già disposti nella zona: quanti sono in tutto non cambia.

const GROUP := &"seal_bearer"          ## chi ce l'ha ancora addosso, in questa mappa
const SCENE := "res://game/world/enemies/%s.tscn"
const STRONG := {                      ## chi prende il posto di chi: il più forte della sua gente
	"wolf": "wolf_alpha", "draugr": "draugr_axe", "raider": "raider_chief", "undead_guard": "guard_chief"}
const BARROWS := {                     ## il tumulo che i sigilli di quell'anello aprono
	PlaceData.Difficulty.EASY: &"place_barrow_hunter", PlaceData.Difficulty.MEDIUM: &"place_barrow_smith",
	PlaceData.Difficulty.HARD: &"place_barrow_frost"}
const FAR := 28.0                      ## metri dall'arrivo (se la zona è piccola, il più lontano)
const GUARDS := {PlaceData.Difficulty.EASY: 1, PlaceData.Difficulty.MEDIUM: 1, PlaceData.Difficulty.HARD: 2}   ## due addosso insieme a lui sono già un muro, prima dell'abito del guardiano
const GUARD_AT := Vector2(2.4, 3.8)    ## metri a cui gli stanno le guardie
const CLOSE_ENOUGH := 6.0              ## una guardia già così vicina resta dov'è
const SIZE := 2.8                      ## diametro del chiarore (m)
const LIFT := 0.06
const FADE := 1.2
const MAP_ICON := preload("res://data/map_icons/map_icon_seal.tres")
const NOTICE_ICON := preload("res://assets/ui/icons/ui_seal.tres")
const SHADER := preload("res://game/world/enemies/seal_glow.gdshader")

static var _registered := false

var land: PlaceData                    ## da dove viene il sigillo che porta

var _bearer: Enemy
var _terrain: Terrain3D


## Una volta sola (Progress): da qui in poi ogni zona sceglie chi porta il sigillo.
static func register() -> void:
	if not _registered:
		_registered = true
		ZoneRules.add(_dress)          # una funzione col nome: una lambda statica corromperebbe la memoria chiudendo il gioco


## In quel luogo, alla prossima uscita, qualcuno porterà il sigillo?
static func expected(place: PlaceData) -> bool:
	return BARROWS.has(place.difficulty) and place.kind != PlaceData.Kind.BARROW and Progress.firsts.has("ring:%d" % place.difficulty)


## Cosa manca a quella porta, una frase per cosa: il focolare, i sigilli. Vuoto = si apre, o è già aperta.
static func needs(barrow: PlaceData) -> PackedStringArray:
	var out := PackedStringArray()
	if BarrowLog.is_open(barrow):
		return out
	if Progress.hearth_missing(barrow):
		out.append("La porta vuole il focolare al gradino %d." % barrow.hearth_needed)
	if Progress.seals_counted(barrow) < Progress.seals_needed(barrow):
		out.append(_where(barrow))
	return out


## Da chi e dove si prendono i sigilli che mancano: «Un sigillo a uscita dal nemico più forte: Bosco di pini o Pietraia.», o le
## terre da cui la porta ne aspetta ancora uno. Sta nelle due righe del segnalatore (SagaTracker.HINT_MOST).
static func _where(barrow: PlaceData) -> String:
	var from: Array = Progress.lands_missing(barrow).values()
	var left := Progress.seals_needed(barrow) - Progress.seals_counted(barrow)
	if from.size() > 1:
		return "Almeno un sigillo %s." % " e uno ".join(from)
	if from.size() == 1:
		return "Ne manca uno %s: ce l'ha il nemico più forte." % from[0] if left == 1 \
				else "Ne mancano due, almeno uno %s: li ha il nemico più forte." % from[0]
	var lands := Catalog.places().filter(func(place: PlaceData) -> bool:
		return place.difficulty == barrow.difficulty and place.kind != PlaceData.Kind.BARROW and Progress.is_open(place))
	return "Un sigillo a uscita dal nemico più forte: %s." % " o ".join(lands.map(func(place: PlaceData) -> String: return place.title))


static func _dress(props: ZoneProps, place: PlaceData) -> void:
	if expected(place):
		props.ready.connect(_appoint.bind(props, place), CONNECT_ONE_SHOT)
	elif BARROWS.has(place.difficulty) and place.kind != PlaceData.Kind.BARROW:
		Progress.first("ring:%d" % place.difficulty)   # la prima uscita nell'anello: si impara la terra, il sigillo dopo


## La zona è disposta: uno dei nemici lontani lascia il posto al più forte della sua gente, i più vicini gli fanno la guardia.
static func _appoint(props: ZoneProps, place: PlaceData) -> void:
	var group := props.get_node_or_null(^"Enemies")
	if not group:
		return
	var spawn: Vector3 = props.get_parent().get_node(^"SpawnPoint").position
	var far := {}                          # gente → chi di loro è abbastanza lontano
	var chosen: Enemy = null               # se nessuno lo è: il più lontano
	for enemy: Enemy in group.get_children():
		var kind := enemy.scene_file_path.get_file().get_basename()
		if not STRONG.has(kind):
			continue
		var away := Enemy._flat(enemy.position - spawn).length()
		if away >= FAR:
			far.get_or_add(kind, []).append(enemy)
		if not chosen or away > Enemy._flat(chosen.position - spawn).length():
			chosen = enemy
	if not far.is_empty():
		chosen = (far.values().pick_random() as Array).pick_random()   # prima la gente, poi uno di loro: il capobranco quanto il draugr
	if not chosen:
		return
	var strong := (load(SCENE % STRONG[chosen.scene_file_path.get_file().get_basename()]) as PackedScene).instantiate() as Enemy
	strong.transform = chosen.transform
	strong.might *= props.enemy_might      # come tutti gli altri della terra
	group.remove_child(chosen)
	chosen.queue_free()
	group.add_child(strong)
	var seal := SealBearer.new()
	seal.land = place
	strong.add_child(seal)
	_gather_guards(props, group, strong, GUARDS[place.difficulty])


## Le guardie: i nemici comuni più vicini, spostati accanto a lui dove non c'è niente in mezzo. Se era in un branco, chi è di
## troppo va per conto suo.
static func _gather_guards(props: ZoneProps, group: Node, strong: Enemy, count: int) -> void:
	var others: Array[Node] = group.get_children().filter(func(n: Node) -> bool:   # chi guarda un baule resta lì, gli orsi stanno soli
		return n != strong and n.data.rank == EnemyData.Rank.COMMON and n.data.id != ZoneProps.LONER and not n.has_meta(ZoneProps.GUARD))
	others.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.position.distance_squared_to(strong.position) < b.position.distance_squared_to(strong.position))
	for guard: Enemy in others.slice(0, count):
		if guard.position.distance_to(strong.position) <= CLOSE_ENOUGH:
			continue
		for k in 24:
			var at := strong.position + Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * randf_range(GUARD_AT.x, GUARD_AT.y)
			if _free(props, at, guard):
				guard.position = Vector3(at.x, strong.position.y, at.z)   # la quota giusta la prende al primo passo
				guard.home = guard.global_position
				break
	for extra: Enemy in others.slice(count):
		if extra.position.distance_to(strong.position) <= CLOSE_ENOUGH:
			_send_away(props, group, extra)


## Un altro posto della zona, lontano da tutti quanto lo è un branco (ZoneProps); se proprio non c'è, quanto chi sta da solo.
static func _send_away(props: ZoneProps, group: Node, enemy: Enemy) -> void:
	var spawn: Vector3 = props.get_parent().get_node(^"SpawnPoint").position
	var reach := props.half - props.enemy_edge
	for k in 600:
		var gap := ZoneProps.PACK_GAP if k < 500 else props.enemy_gap
		var at := Vector3(randf_range(-reach, reach), 0.0, randf_range(-reach, reach))
		if Enemy._flat(at - spawn).length() < props.enemy_clear or group.get_children().any(func(other: Node3D) -> bool:
				return other != enemy and Enemy._flat(other.position - at).length() < gap) or not _free(props, at, enemy):
			continue
		enemy.position = Vector3(at.x, Ground.height(props._data, at), at.z)
		enemy.home = enemy.global_position
		return


static func _free(props: ZoneProps, at: Vector3, guard: Node3D) -> bool:
	if props._blocked(at, 0.9):
		return false
	for things: StringName in [&"Trees", &"Rocks", &"Decor", &"Enemies"]:
		var group := props.get_node_or_null(NodePath(things))
		for thing: Node3D in group.get_children() if group else []:
			if thing != guard and Enemy._flat(thing.position - at).length() < 1.7:
				return false
	return true


func _ready() -> void:
	name = &"SealBearer"
	add_to_group(GROUP)
	_bearer = get_parent()
	top_level = true                       # a terra, non inclinato né girato con lui
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * SIZE
	var glow := ShaderMaterial.new()
	glow.shader = SHADER
	plane.material = glow
	mesh = plane
	(_bearer.get_node(^"MapMarker") as MapMarker).icon = MAP_ICON
	_bearer.health.died.connect(_on_died)


func _process(_delta: float) -> void:
	if not _terrain:
		var map := get_tree().get_first_node_in_group(&"game_map") as GameMap
		_terrain = map.terrain if map else null
	var at := _bearer.global_position
	global_transform = Transform3D(Ground.lie(_terrain.data, at, 0.0) if _terrain else Basis.IDENTITY, at + Vector3.UP * LIFT)


func _on_died() -> void:
	set_process(false)
	remove_from_group(GROUP)
	hand_over(land)
	GameEvents.happened.emit(&"bearer", _bearer.data.id)
	var tween := create_tween()
	tween.tween_property(self, ^"scale", Vector3.ONE * 0.01, FADE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


## La porta a cui servono adesso i sigilli di quell'anello: la prima ancora da aprire fra quelle a cui si arriva (caduto Skarde, il
## tumulo senza nome); aperte tutte, quella che si riapre.
static func door(ring: PlaceData.Difficulty) -> PlaceData:
	for place in Catalog.places():
		if place.kind == PlaceData.Kind.BARROW and place.difficulty == ring and Progress.is_open(place) \
				and not Progress.firsts.has("open:" + place.id):
			return place
	return Catalog.place(BARROWS[ring])


## Un pezzo di sigillo passa al PG, da chi lo portava o da una cripta: si conta e si dice quanti ne mancano. Quello che apre un
## tumulo per la prima volta si annuncia in grande.
static func hand_over(from: PlaceData) -> void:
	var barrow := door(from.difficulty)
	var could := Progress.can_open(barrow)
	Progress.add_seal(from.difficulty, from.id)
	var all := Progress.seals_of(from.difficulty)
	var have := Progress.seals_counted(barrow)
	var need := Progress.seals_needed(barrow)
	var again := Progress.firsts.has("open:" + barrow.id)
	var text := "Il %s si può %s" % [barrow.title, "riaprire" if again else "aprire"]
	if have < need:
		var one := need - have == 1
		var lands: Array = Progress.lands_missing(barrow).values()
		var where_from: String = "" if lands.is_empty() else " " + lands[0] if one else ", almeno uno %s," % lands[0]
		text = "Ancora %s%s e si apre il %s" % ["uno" if one else "due", where_from, barrow.title]
	elif Progress.hearth_missing(barrow):
		text = "Per il %s manca il focolare %d" % [barrow.title, barrow.hearth_needed]
	GameEvents.notice.emit(NOTICE_ICON, "Sigillo %d/%d" % [have, need] if have < need or all == need else "Hai %d sigilli" % all, text)
	if Progress.can_open(barrow) and not could and not again:
		GameEvents.announced.emit("Si apre il %s" % barrow.title,
				"Toccalo sulla mappa del mondo: in fondo ti aspetta %s" % Saga.king_name(barrow.king))
