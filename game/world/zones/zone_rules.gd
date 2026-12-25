class_name ZoneRules
## Cosa cambia in una zona prima che si disponga a caso (docs/progression.md → «Le terre», docs/world.md): le prime visite,
## chi porta il sigillo, la neve, gli eventi, i luoghi della saga. Ogni sistema aggiunge la sua regola una volta (nel _ready del suo
## autoload); main le applica tutte fra la creazione della mappa e il suo ingresso nella scena.
##   ZoneRules.add(func(props: ZoneProps, place: PlaceData) -> void: props.landmarks.append(STONE))

static var _rules: Array[Callable] = []


static func add(rule: Callable) -> void:
	_rules.append(rule)


static func prepare(map: Node, place: PlaceData) -> void:
	var props := map.get_node_or_null(^"Props") as ZoneProps
	if not props:
		return
	props.place = place
	for rule in _rules:
		if rule.is_valid():
			rule.call(props, place)
	ZoneFinds.lay(props, place)   # per ultimi: prendono il posto che resta


## Quanti nemici in più o in meno di quel tipo a visita (indice trovato dal nome del file della scena).
static func change_enemies(props: ZoneProps, scene_name: String, add_count: int) -> void:
	for i in props.enemies.size():
		if props.enemies[i].resource_path.get_file().get_basename() == scene_name:
			props.enemy_counts = props.enemy_counts.duplicate()
			props.enemy_counts[i] = (props.enemy_counts[i] + Vector2i.ONE * add_count).max(Vector2i.ZERO)


## Moltiplica i nemici di ogni tipo (almeno uno per tipo resta), o solo quelli per cui `who` dice di sì (nome della scena → bool).
static func scale_enemies(props: ZoneProps, factor: float, who := Callable()) -> void:
	props.enemy_counts = props.enemy_counts.duplicate()
	for i in props.enemy_counts.size():
		if who.is_valid() and not who.call(props.enemies[i].resource_path.get_file().get_basename()):
			continue
		var count := props.enemy_counts[i]
		props.enemy_counts[i] = Vector2i(maxi(roundi(count.x * factor), mini(count.x, 1)), maxi(roundi(count.y * factor), mini(count.y, 1)))


## Nemici più deboli o più forti in tutta la zona: vita e danni (le prime uscite di una partita nuova).
static func weaken_enemies(props: ZoneProps, factor: float) -> void:
	props.enemy_might *= factor
