class_name BarrowTale
## Cosa è successo in questa stanza (docs/dungeon.md → «Le scene»): i morti e la loro roba, messi a mano nei posti che la pianta segna con
## 4, 5… Quali scene ci stanno lo dice la stanza (`BarrowRoom.tales`); se ne sceglie una, mai due uguali nella stessa discesa. Si cuce tutto
## nelle mesh della stanza, quindi non costa draw call. Ha i suoi numeri a caso: bottino e nemici non cambiano.

const MARKS := "4567"
const ODDS := 0.8                      ## una scena c'è sempre; gli altri posti della stanza a volte restano vuoti
const COURT := "court"                 ## e chi ha giurato al re, davanti alla sua porta, non manca mai

## Scena → pezzi: [pezzo, x, z, gradi, grandezza]. Metri verso est e verso sud dal centro delle sue caselle; per quelle di WALLED dal filo
## del muro: x lungo il muro, z verso la stanza.
const TALES: Dictionary[StringName, Array] = {
	# ingresso: chi voleva tornare alla scala; chi si è seduto un momento
	&"fled": [[&"dead_prone", 0.0, 0.0, 117.0], [&"sword_down", 0.75, -0.8, 40.0], [&"torch_spent", -1.45, 0.35, 25.0]],
	&"camp": [[&"dead_seated", 0.0, 0.05, 0.0], [&"sack_open", 0.8, 0.6, -20.0], [&"torch_spent", -0.8, 0.95, 70.0]],
	# trappole: cosa fanno, prima di arrivarci
	&"pierced": [[&"dead_pierced", 0.0, -0.2, 0.0]],
	&"halved": [[&"dead_torso", 0.1, 0.3, 14.0], [&"dead_legs", -0.15, 3.05, -10.0], [&"sword_down", 0.65, -0.75, 75.0]],
	&"burnt": [[&"dead_burnt_0", 0.0, -0.15, -12.0]],
	&"singed": [[&"dead_burnt_1", 0.15, -0.05, 100.0], [&"shield_down_1", -0.6, -0.7, 0.0]],
	&"rushed": [[&"dead_burnt_1", 0.0, 0.1, 10.0], [&"shield_down_0", 0.85, -0.35, 30.0], [&"spear_broken", -0.75, 0.35, 100.0]],
	&"clipped": [[&"dead_legs", 0.05, 0.25, 20.0], [&"shield_down_0", -0.7, -0.55, 0.0]],
	&"ambushed": [[&"dead_prone", 0.0, 0.0, 200.0], [&"shield_down_1", -0.8, 0.45, 0.0], [&"spear_stuck", 0.75, -0.5, 30.0]],
	&"robber": [[&"dead_prone", 0.0, 0.0, 30.0], [&"sack_open", 0.85, 0.4, -20.0], [&"torch_spent", -0.9, 0.5, 60.0]],
	# stanze
	&"buried": [[&"dead_out", 0.0, -0.65, 0.0]],
	&"stand": [[&"dead_seated", -0.03, 0.0, -70.0], [&"dead_seated", 0.03, 0.0, 110.0], [&"shield_down_0", -1.35, 0.55, 30.0],
			[&"shield_down_1", 1.3, 0.8, 200.0], [&"spear_stuck", 0.4, -0.85, 0.0], [&"spear_stuck", -0.65, -1.0, 215.0],
			[&"sword_down", 1.15, -0.6, 60.0], [&"spear_broken", -1.35, -0.75, 125.0]],
	&"boat": [[&"ship", 0.0, 0.1, -86.0]],
	&"feast": [[&"feast_table", 0.0, 0.45, 0.0], [&"bench", -0.7, -0.25, 0.0], [&"bench", 0.75, -0.25, 2.0], [&"dead_slumped_0", -0.68, -0.25, 0.0],
			[&"dead_slumped_1", 0.72, -0.25, 0.0]],
	&"waited": [[&"dead_seated", 0.45, 0.05, 0.0], [&"tally", -0.55, 1.0, 0.0], [&"candles", -0.45, 0.35, 0.0]],
	&"thief": [[&"dead_thief", 0.0, -0.1, 0.0], [&"urn_0", 0.0, 0.1, 0.0, 1.1], [&"sack_open", 0.85, 0.35, -30.0]],
	&"chained": [[&"dead_chained", 0.0, 0.0, 0.0]],
	&"fallen": [[&"shield_down_1", -0.4, 0.35, 0.0], [&"sword_down", 0.45, 0.0, 35.0], [&"spear_broken", 0.05, -0.6, 80.0]],
	# il re di questo tumulo (`king_*`): come combatte
	&"king_hunter": [[&"dead_speared", 0.0, 0.0, 0.0], [&"dead_hound", -1.3, 0.35, 20.0], [&"dead_hound", 1.35, -0.3, 200.0]],
	&"king_smith": [[&"blow_ring", 0.0, 0.0, 0.0], [&"dead_crushed", 0.0, 0.0, 20.0]],
	&"king_frost": [[&"dead_fire", 0.0, 0.1, 0.0], [&"dead_huddled", 0.05, -1.1, 0.0], [&"dead_huddled", -1.2, 0.35, 95.0],
			[&"dead_huddled", 1.2, 0.3, -80.0], [&"ice_spikes", 1.0, -1.15, 0.0, 0.5], [&"ice_spikes", -1.35, -0.75, 130.0, 0.4]],
	&"king_nameless": [[&"dead_duel", 0.0, 0.0, 30.0], [&"shield_down_0", -1.15, 0.7, 0.0], [&"shield_down_0", 1.2, -0.55, 160.0]],
	# davanti alla sua porta (`court_*`): chi gli ha giurato
	&"court_hunter": [[&"kneel_hunter", -2.2, 1.9, 65.0], [&"kneel_hunter", 2.2, 1.9, -65.0], [&"kneel_hunter", -2.2, -1.9, 65.0], [&"kneel_hunter", 2.2, -1.9, -65.0]],
	&"court_smith": [[&"kneel_smith", -2.2, 1.9, 65.0], [&"kneel_smith", 2.2, 1.9, -65.0], [&"kneel_smith", -2.2, -1.9, 65.0], [&"kneel_smith", 2.2, -1.9, -65.0]],
	&"court_frost": [[&"kneel_frost", -2.2, 1.9, 65.0], [&"kneel_frost", 2.2, 1.9, -65.0], [&"kneel_frost", -2.2, -1.9, 65.0], [&"kneel_frost", 2.2, -1.9, -65.0]],
	&"court_nameless": [[&"kneel_nameless", -2.2, 1.9, 65.0], [&"kneel_nameless", 2.2, 1.9, -65.0], [&"kneel_nameless", -2.2, -1.9, 65.0], [&"kneel_nameless", 2.2, -1.9, -65.0]],
	# in fondo a una cripta
	&"vigil": [[&"kneel_nameless", -4.2, 0.0, 70.0], [&"kneel_nameless", 4.2, 0.0, -70.0], [&"candles", -4.5, -0.9, 0.0], [&"candles", 4.5, -0.9, 90.0]],
}
const WALLED: Array[StringName] = [&"camp", &"waited", &"chained"]
const MOONLIT: Array[StringName] = [&"boat", &"king_nameless"]       ## ci cade sopra un fascio di luna
const INWARD: Dictionary[StringName, float] = {&"buried": 0.55, &"feast": 0.45}      ## metri verso il mezzo della stanza: fra loro e il muro il PG ci deve passare
const FLIPPED: Dictionary[StringName, float] = {&"fled": 126.0, &"pierced": 180.0}     ## gradi in più nelle stanze specchiate: chi guarda da una parte precisa
const STEADY: Array[StringName] = [&"feast_table", &"bench", &"dead_slumped_0", &"dead_slumped_1", &"urn_0", &"dead_thief", &"blow_ring"]    ## combaciano con gli altri pezzi: non si girano a caso

## Pezzo → ingombri tondi: x, z, raggio. Gli altri non fermano nessuno.
const POSTS: Dictionary[StringName, Array] = {
	&"ship": [Vector3(0.0, 0.0, 0.62), Vector3(0.0, 0.85, 0.56), Vector3(0.0, -0.85, 0.56), Vector3(0.0, 1.6, 0.38), Vector3(0.0, -1.6, 0.38)],
	&"feast_table": [Vector3(-0.9, 0.0, 0.42), Vector3(0.0, 0.0, 0.42), Vector3(0.9, 0.0, 0.42)],
	&"dead_out": [Vector3(0.0, 0.55, 0.45), Vector3(0.0, 1.5, 0.42)],
	&"dead_fire": [Vector3(0.0, 0.0, 0.5)],
	&"kneel_hunter": [Vector3(0.0, 0.0, 0.34)],
	&"kneel_smith": [Vector3(0.0, 0.0, 0.34)],
	&"kneel_frost": [Vector3(0.0, 0.0, 0.4)],
	&"kneel_nameless": [Vector3(0.0, 0.0, 0.34)],
}
const FLAMES: Dictionary[StringName, Array] = {       ## pezzo → da dove fa luce (le fiammelle: BarrowRoom.WICKS)
	&"feast_table": [Vector3(-0.02, 0.92, 0.21), Vector3(0.72, 0.95, -0.02)],
	&"candles": [Vector3(0.0, 0.36, 0.0)],
}

static var asked: Array[StringName] = []      ## per le foto: queste scene, dove ci stanno


static func tell(room: BarrowRoom, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "scena"])
	var places := range(room.tales.size())
	if rng.randf() < 0.5:
		places.reverse()
	var some := false
	for i: int in places:
		var cells := room.spot(MARKS[i])
		var tale := _pick(room, room.tales[i], rng) if not some or not asked.is_empty() or rng.randf() < ODDS or room.tales[i].begins_with(COURT) else &""
		if cells.is_empty() or tale == &"":
			for cell: Vector2i in cells:   # torna pavimento: lo veste BarrowDecor
				room.cells[cell] = "."
			continue
		some = true
		room.told[tale] = true
		_lay_out(room, tale, cells, rng)


## Una scena fra quelle divise da `|`, non ancora raccontata. `*` = il re di questo tumulo: dove non c'è un re quella si salta.
static func _pick(room: BarrowRoom, options: String, rng: RandomNumberGenerator) -> StringName:
	var fit: Array[StringName] = []
	for option in options.split("|"):
		var tale := StringName(option.replace("*", BarrowKit.look.tale))
		if TALES.has(tale) and not room.told.has(tale):
			fit.append(tale)
	if fit.is_empty():
		return &""
	for tale in asked:
		if tale in fit:
			return tale
	return fit[rng.randi_range(0, fit.size() - 1)]


static func _lay_out(room: BarrowRoom, tale: StringName, cells: Array, rng: RandomNumberGenerator) -> void:
	var place := Transform3D()
	if tale in WALLED:
		for side: Vector2i in [BarrowRoom.NORTH, BarrowRoom.EAST, BarrowRoom.WEST]:
			if room.cells.get(cells[0] + side, "#") == "#":
				place = room.wall_at(cells[0], side)
	else:
		for one: Vector2i in cells:
			place.origin += room.at(one) / cells.size()
		place.origin.x -= signf(place.origin.x) * INWARD.get(tale, 0.0)
		if room.flipped:
			place.basis = Basis(Vector3.UP, deg_to_rad(FLIPPED.get(tale, 0.0)))
	room.shown[tale] = place
	var turn := rad_to_deg(place.basis.get_euler().y)
	for thing: Array in TALES[tale]:
		var piece: StringName = thing[0]
		var size: float = thing[4] if thing.size() > 4 else 1.0
		var angle: float = turn + thing[3] + (0.0 if piece in STEADY else rng.randf_range(-6.0, 6.0))
		var stand := Transform3D(Basis(Vector3.UP, deg_to_rad(angle)).scaled(Vector3.ONE * size), place * Vector3(thing[1], 0.0, thing[2]))
		room.add_piece(piece, stand.origin, angle, false, size, true)
		if piece.begins_with("dead_") or piece.begins_with("kneel_"):
			room.shades.append(Vector4(stand.origin.x, stand.origin.z, 0.38, 0.0))
		for post: Vector3 in POSTS.get(piece, []):
			room.add_post(stand * Vector3(post.x, 0.0, post.y), post.z * size, 1.2, false)
		for flame: Vector3 in FLAMES.get(piece, []):
			room.add_glim(stand * flame, 0.6, 0.0)
		room.add_wicks(piece, stand)
	if tale in MOONLIT:
		BarrowDecor.moonlight(room, place.origin, rng)
