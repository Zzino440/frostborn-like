class_name Wanderers
extends Node
## Chi altro gira per le terre (docs/gameplay.md → «Viandanti»): quanti ne arrivano a ogni visita, chi sono, cosa portano, cosa
## dicono, e cosa succede a chi ne ammazza uno che non gli aveva fatto niente. Figlio dell'autoload Seasons: `Seasons.wanderers`.
##   Seasons.wanderers.line(&"greet")      Seasons.wanderers.is_outlaw()

const SCENE := "res://game/world/wanderers/wanderer.tscn"   ## caricata con la prima terra: qui sarebbe un giro (Wanderer usa Seasons)
const ICON := preload("res://assets/third_party/game_icons/crossed_swords.svg")
const ITEM := "res://data/items/%s.tres"
const HAIR := "res://assets/characters/human/hair/char_hair_%s.glb"
const BEARD := "res://assets/characters/human/beard/char_beard_%s.glb"
const BODY := "res://assets/characters/human/body/char_body_%s_profile.tres"

## Per anello di terre (PlaceData.Difficulty): probabilità che ce ne sia almeno uno, e due; quanti ce l'hanno col PG da subito; quanto
## valgono in vita e danni; la Fama di chi ha attaccato lui.
const LANDS := {
	PlaceData.Difficulty.EASY: {one = 0.7, two = 0.15, foes = 0.1, might = 0.62, fame = 30},
	PlaceData.Difficulty.MEDIUM: {one = 0.45, two = 0.0, foes = 0.3, might = 1.0, fame = 50},
	PlaceData.Difficulty.HARD: {one = 0.35, two = 0.0, foes = 0.45, might = 1.2, fame = 80},
}
const LATER := Vector2(50.0, 140.0)    ## secondi dopo cui arriva il secondo, dalla nebbia
const FROM_HERO := 22.0                ## metri dal PG a cui comincia, o entra
const FROM_FOES := 8.0
const OUTLAW_DAYS := 3
const CURE := 0.4                      ## quanti hanno con sé un unguento o una benda
const GEAR := 0.1                      ## e quanti un pezzo d'equipaggiamento di scorta

const WEAPONS := {
	PlaceData.Difficulty.EASY: ["weapon_spear_base", "weapon_spear_bone"],
	PlaceData.Difficulty.MEDIUM: ["weapon_sword_steel", "weapon_seax_iron", "weapon_axe_war"],
	PlaceData.Difficulty.HARD: ["weapon_spear_warden", "weapon_sword_warden", "weapon_axe_warden"],
}
const TOOLS := {PlaceData.Difficulty.EASY: "base", PlaceData.Difficulty.MEDIUM: "iron", PlaceData.Difficulty.HARD: "hard"}
const OUTFITS := {
	PlaceData.Difficulty.EASY: ["hunter"], PlaceData.Difficulty.MEDIUM: ["studded", "bulwark"], PlaceData.Difficulty.HARD: ["explorer", "raven", "wolf"]}
const MAYBE := {"helmet": 0.45, "bracers": 0.6}   ## gli altri pezzi li hanno tutti
const DYES: Array[Color] = [Color.WHITE, Color.WHITE, Color(0.8, 0.86, 0.96), Color(0.96, 0.82, 0.68), Color(0.8, 0.9, 0.76)]

const MEN: Array[String] = ["Ulf", "Leif", "Sigurd", "Halvar", "Orm", "Sten", "Vidar", "Asgeir", "Brand", "Eskil", "Ivar", "Hakon"]
const WOMEN: Array[String] = ["Sigrid", "Freydis", "Runa", "Solveig", "Liv", "Hild", "Aud", "Gro", "Thora", "Ragnhild"]
const HOMES: Array[String] = ["Hvam", "Nes", "Vik", "Dal", "Lund", "Haug", "Eid", "Borg"]
const CUTS: Array[Array] = [           ## capelli e barba degli uomini; non quelli del PG
	["short_model_v04", "short_model_v01"], ["short_model_v04", ""], ["tail_model_v01", "short_model_v01"], ["tail_model_v01", "braided_model_v01"],
	["tail_model_v01", ""], ["long_model_v01", "long_model_v01"], ["long_model_v01", "boxed_model_v04"], ["long_model_v01", ""]]
const FACES: Array[Array] = [["folk_yrsa", "pony_model_v01"], ["folk_hallbera", "braid_model_v01"], ["folk_ingunn", "crown_model_v01"]]
const HAIR_COLORS: Array[Color] = [Color(0.33, 0.23, 0.17), Color(0.62, 0.43, 0.22), Color(0.55, 0.21, 0.09), Color(0.17, 0.13, 0.11),
	Color(0.8, 0.66, 0.42), Color(0.58, 0.55, 0.52)]
const SKINS: Array[Color] = [Color(0.94, 0.84, 0.77), Color(0.97, 0.86, 0.79), Color(0.88, 0.75, 0.66)]
const WOMAN_BUILD := Vector3(0.9, 0.95, 0.92)
const WOMAN_PITCH := 1.22

const LINES := {
	greet = ["Un vivo. Due, contando me.", "Credevo fossi un albero.", "C'è legna per tutti e due. Quasi.", "Sei tu quello del fuoco? Si vede da tre valli.",
		"Faccio due rami e vado.", "Se cerchi rogne, io no.", "Fa meno freddo, in due."],
	aimed = ["Abbassala. Ho una cena che mi aspetta.", "Quella punta la guardo io, tu guarda altrove.", "Ho capito che è affilata. Mettila via.",
		"Pensaci. Ho poco, e picchio forte."],
	struck = ["Ah. È così.", "E io che ti avevo salutato.", "Per due rami? Sul serio?", "Te la sei cercata."],
	attack = ["Qui raccolgo io.", "Lascia giù la borsa.", "Niente di personale. Mi serve la tua roba.", "Hai l'aria di uno con la borsa piena."],
	outlaw = ["Sei tu. Quello che ammazza chi saluta.", "So chi sei. Ti hanno descritto bene.", "Questo è per chi non è tornato a casa."],
	flee = ["Basta così. Tieniti la valle.", "Non ne vale la pena!", "No, no, no."],
	hunt = ["Hai sentito? Io me ne vado.", "È il branco. Corri anche tu.", "Quando ululano così, la legna aspetta."],
	leave = ["Borsa piena. Stammi bene.", "Per oggi basta. Buona strada.", "Torno a casa, finché la trovo."],
	fight = ["Eccolo. Stai largo.", "Ci penso io.", "Questo è mio."],
	together = ["In due è un'altra cosa.", "Bel colpo."],
	thanks = ["Da solo non ce la facevo. Tieni.", "Te ne devo una. Anzi no, eccola."],
}
const TOWARDS: Array[String] = ["a nord", "a nord-est", "a est", "a sud-est", "a sud", "a sud-ovest", "a ovest", "a nord-ovest"]
const CHEST := "Ho visto un baule %s. Ho già la borsa piena."
const CHEST_GUARDED := "C'è un baule %s. Non è da solo."
const STRONG := "Stai largo, %s. Ce n'è uno grosso."

var _met := 0                          ## quanti ne ha già incontrati: il primo è sempre in pace
var _outlaw_to := -1                   ## fuorilegge fino a questa giornata compresa
var _said := {}                        ## l'ultima frase di ogni genere: non due volte di fila


func _ready() -> void:
	SaveGame.register_part(&"wanderers", func() -> Dictionary: return {"met": _met, "outlaw": _outlaw_to}, _load)
	ZoneRules.add(_dress)


func line(kind: StringName) -> String:
	var lines: Array = LINES[kind].filter(func(words: String) -> bool: return words != _said.get(kind))
	_said[kind] = lines.pick_random()
	return _said[kind]


## Quello che ha visto lui e il PG forse no: un baule ancora chiuso, o un nemico forte. Vuoto = niente.
func hint(who: Wanderer) -> String:
	var chest := _nearest(who, get_tree().get_nodes_in_group(LootContainer.GROUP).filter(func(body: Node3D) -> bool:
		return body.get(&"announced") and not LootContainer.of(body).opened))
	if chest:
		return (CHEST_GUARDED if chest.kind == ChestLoot.Kind.GUARDED else CHEST) % _towards(chest.global_position - who.global_position)
	var foe := _nearest(who, get_tree().get_nodes_in_group(&"enemies").filter(func(body: Node3D) -> bool:
		return body is Enemy and body.state != Enemy.State.DEAD and body.data.rank == EnemyData.Rank.ELITE))
	return STRONG % _towards(foe.global_position - who.global_position) if foe else ""


func met() -> void:
	_met += 1
	SaveGame.save_soon()


## Il PG ne ha ammazzato uno in pace: per qualche giornata chi lo incontra lo sa.
func outlaw() -> void:
	_outlaw_to = Seasons.days + OUTLAW_DAYS
	SaveGame.save_soon()
	GameEvents.notice.emit(ICON, "Fuorilegge", "Non ti aveva fatto niente. Per tre giornate nelle terre non ti saluta nessuno.")


func is_outlaw() -> bool:
	return Seasons.days <= _outlaw_to


## Non dove si impara ancora: come la caccia del branco (Hunt.begin).
func _dress(props: ZoneProps, place: PlaceData) -> void:
	var learning := Seasons.PACKS_FROM if Progress.kings.is_empty() and Seasons.FIRST_VISITS.has(place.id) else 1
	if LANDS.has(place.difficulty) and Saga.tally(&"place", place.id) >= learning:
		props.ready.connect(_send.bind(props, place), CONNECT_ONE_SHOT)


## La zona è disposta: chi c'è già sta lavorando da qualche parte, il secondo arriva dopo.
func _send(props: ZoneProps, place: PlaceData) -> void:
	var luck := randf()
	if luck >= LANDS[place.difficulty].one:
		return
	var foe: bool = randf() < LANDS[place.difficulty].foes
	add(props, place, foe, _at_work(props))
	if luck < LANDS[place.difficulty].two:
		var late := add(props, place, false)
		var timer := Timer.new()
		timer.one_shot = true
		timer.wait_time = randf_range(LATER.x, LATER.y)
		timer.autostart = true
		timer.timeout.connect(_let_in.bind(late, props))
		late.get_parent().add_child(timer)


## Uno nuovo nella terra di `props`, in `at`; senza un punto aspetta fuori (`Wanderer.arrive`). Il primo che si incontra è sempre in
## pace; con un fuorilegge ce l'hanno tutti.
func add(props: ZoneProps, place: PlaceData, foe: bool, at := Vector3.INF) -> Wanderer:
	var ring: int = place.difficulty
	foe = is_outlaw() or (foe and _met > 0)
	var woman := randf() < 0.4
	var who: Wanderer = load(SCENE).instantiate()
	var title := "%s di %s" % [(WOMEN if woman else MEN).filter(func(name_: String) -> bool: return name_ != Saga.hero_name).pick_random(), HOMES.pick_random()]
	var weapon: ItemData = load(ITEM % ("weapons/" + WEAPONS[ring].pick_random()))
	who.become(title, _look(woman, who.get_node(^"Model")), _outfit(ring), weapon, LANDS[ring].might * props.enemy_might, foe,
			LANDS[ring].fame if foe and not is_outlaw() else 0)
	if woman:
		who.data.voice_pitch = WOMAN_PITCH
	who.tools = {ItemData.ToolFamily.AXE: load(ITEM % "tools/tool_axe_%s" % TOOLS[ring]), ItemData.ToolFamily.PICKAXE: load(ITEM % "tools/tool_pickaxe_%s" % TOOLS[ring])}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var found := pack(props, ring, ChestLoot.now(), rng)
	who.bag = found.items
	who.worn = found.worn
	var group := props.get_node_or_null(^"Wanderers") as Node3D
	if not group:
		group = Node3D.new()
		group.name = "Wanderers"
		props.add_child(group)
	if at.is_finite():
		who.position = at                  # prima di entrare: un corpo che salta si porta dietro chi ha sopra
	group.add_child(who)
	if not at.is_finite():
		who.wait_outside()
	return who


func _let_in(who: Wanderer, props: ZoneProps) -> void:
	var hunt := get_tree().get_first_node_in_group(Hunt.GROUP) as Hunt
	if hunt and hunt.phase != Hunt.Phase.QUIET:
		who.queue_free()                   # col branco in giro non entra nessuno
		return
	who.hostile = is_outlaw()
	who.arrive(gate(props, get_tree().get_first_node_in_group(&"player").global_position))


## Vicino a qualcosa da raccogliere, lontano dall'ingresso e dai nemici.
func _at_work(props: ZoneProps) -> Vector3:
	var spawn: Vector3 = props.get_parent().get_node(^"SpawnPoint").position
	var foes := props.get_node(^"Enemies").get_children() if props.has_node(^"Enemies") else []
	var spots: Array[Vector3] = []
	for part: NodePath in [^"Trees", ^"Rocks", ^"Pickups"]:
		for node: Node3D in props.get_node(part).get_children() if props.has_node(part) else []:
			var at := node.position + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 2.2
			if node is ResourceNode and node.drop and node.drop.id in Wanderer.TAKES and _flat(at - spawn) > FROM_HERO and not props._blocked(at, 0.9) \
					and foes.all(func(foe: Node3D) -> bool: return _flat(at - foe.position) > FROM_FOES):
				spots.append(at)
	return spots.pick_random() if not spots.is_empty() else gate(props, spawn)


## Un punto nella nebbia da cui si entra a piedi, lontano da `from`.
func gate(props: ZoneProps, from: Vector3) -> Vector3:
	var edge: float = props.get_parent().get_node(^"MapEdge").exit_at
	var best := Vector3.INF
	for i in 40:
		var side: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD].pick_random()
		var at := side * (edge + 0.5) + side.cross(Vector3.UP) * randf_range(-0.8, 0.8) * edge
		if not props._blocked(at - side * 4.0, 0.9) and (not best.is_finite() or _flat(at - from) > _flat(best - from)):
			best = at
			if _flat(at - from) > FROM_HERO and i > 4:
				break
	return best if best.is_finite() else Vector3(edge, 0.0, 0.0)


func _look(woman: bool, model: Node3D) -> CharacterAppearance:
	var look := CharacterAppearance.new()
	var head: Array = (FACES if woman else CUTS).pick_random()
	look.body = load(BODY % (head[0] if woman else "base_male"))
	look.hair = load(HAIR % (head[1] if woman else head[0]))
	if not woman and head[1]:
		look.beard = load(BEARD % head[1])
	look.hair_color = HAIR_COLORS.pick_random()
	look.skin_color = SKINS.pick_random()
	model.wear_tint = DYES.pick_random()
	if woman:
		model.scale = WOMAN_BUILD
	return look


func _outfit(ring: int) -> Array[ItemData]:
	var out: Array[ItemData] = []
	var kind: String = OUTFITS[ring].pick_random()
	for piece: String in ["trousers", "boots", "coat", "bracers", "helmet"]:
		if randf() < MAYBE.get(piece, 1.0):
			out.append(load(ITEM % "wear/wear_%s_%s" % [piece, kind]))
	return out


## Quello che ha trovato prima di arrivare qui: un baule semplice di quella terra, a volte una cura e un pezzo di scorta. Quanto vale su
## una visita lo misura balance_report.gd.
static func pack(props: ZoneProps, ring: int, reach: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := ChestLoot.contents(ChestLoot.Kind.SIMPLE, props, ring, reach, rng)
	if rng.randf() < CURE:
		out.items[load(ITEM % ("consumables/con_salve_base" if ring == PlaceData.Difficulty.EASY else "consumables/con_bandage_base"))] = 1
	var gear := ChestLoot.find_gear(ring, reach, rng) if rng.randf() < GEAR else null
	if gear and not out.items.has(gear):
		out.items[gear] = 1
		if gear.wears_out():
			out.worn[gear] = rng.randf_range(ChestLoot.WORN.x, ChestLoot.WORN.y)
	return out


func _nearest(who: Node3D, bodies: Array[Node]) -> Node3D:
	bodies.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(who.global_position) < b.global_position.distance_squared_to(who.global_position))
	return bodies[0] if not bodies.is_empty() else null


static func _towards(way: Vector3) -> String:
	return TOWARDS[posmod(roundi(atan2(way.x, -way.z) / (PI / 4.0)), TOWARDS.size())]


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _load(saved: Dictionary) -> void:
	_met = int(saved.get("met", 0))
	_outlaw_to = int(saved.get("outlaw", -1))
