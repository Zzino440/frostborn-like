class_name ChestLoot
## Cosa c'è nei bauli delle terre (docs/balance.md → «Bottino delle rovine»). Tre tipi: SIMPLE (semplice), GUARDED (sorvegliato),
## GOOD (buono); più SACK, i sacchi dimenticati. Le tabelle della terra stanno in ZoneProps (`chest_*`, `rich_*`); qui c'è
## quello che segue il giocatore: un materiale per la prossima cosa che può fare, fra quelli che la terra dà (`needed_items`:
## le assi nel bosco, l'acciaio sui Picchi, mai tutto ovunque), e ogni tanto un pezzo d'equipaggiamento
## già pronto, di solito un grado indietro. Un'arma o un attrezzo trovati sono consumati; la casacca non si trova mai (è
## il traguardo della saga), e nessun pezzo che si ha già, o migliore di così, si ripete.
## `reach` = dov'è arrivato chi gioca: `now()`, o una scritta a mano nelle prove.

enum Kind { SIMPLE, GUARDED, GOOD, SACK }

const RESOURCES := "res://data/items/resources/res_%s.tres"
const SILVER := preload("res://data/items/resources/res_silver_barrow.tres")
const TIER_WEAR := [[], ["hunter"], ["studded", "bulwark", "seer"], ["explorer", "raven", "stag"], ["wolf", "jarl", "cinder"]]   ## outfit di ogni grado: più d'uno = si sceglie
const WEAR := {                        ## pezzo → casella del corpo
	"helmet": ItemData.Slot.HEAD, "bracers": ItemData.Slot.HANDS, "trousers": ItemData.Slot.LEGS, "boots": ItemData.Slot.FEET}
const GEAR := [                        ## armi e attrezzi di ogni grado (0 = i primi, di legno e pietra)
	["weapons/weapon_spear_base", "tools/tool_axe_base", "tools/tool_pickaxe_base"],
	["weapons/weapon_spear_bone", "weapons/weapon_bow_base", "weapons/weapon_staff_base"],
	["weapons/weapon_sword_steel", "weapons/weapon_seax_iron", "weapons/weapon_axe_war", "weapons/weapon_bow_horn", "weapons/weapon_staff_seer", "tools/tool_axe_iron", "tools/tool_pickaxe_iron"],
	["weapons/weapon_sword_raven", "weapons/weapon_bow_raven", "weapons/weapon_staff_stag", "tools/tool_axe_hard", "tools/tool_pickaxe_hard"],
	["weapons/weapon_staff_cinder"],   ## le altre armi del grado 4 sono da rifare (TODO.md → «Scala di progressione da rifare»)
]
const TIER_LEVEL := [1, 2, 8, 13, 19]  ## da questo livello di Fama il grado è a portata…
const TIER_KINGS := [0, 0, 0, 1, 2]    ## …e dopo tanti re: come le terre che ne danno i materiali
const SAME_TIER := 0.2                 ## probabilità che il pezzo sia del grado a portata e non di quello prima
const WEAR_SETS := 2.0                 ## i vestiti di un grado contano come due outfit al massimo: uno in più (il mago) dà più scelta, non meno armi e attrezzi
const WORN := Vector2(0.55, 0.8)       ## quanto è già consumato quello che si trova
const FIND_GEAR := {Kind.SIMPLE: 0.0, Kind.GUARDED: 0.03, Kind.GOOD: 0.35, Kind.SACK: 0.0}
const FIND_WANTED := {Kind.SIMPLE: 0.0, Kind.GUARDED: 0.35, Kind.GOOD: 1.0, Kind.SACK: 0.0}
const WANTED := {                      ## i materiali di `needed_items` → quanti, da–a
	"rope_base": Vector2i(1, 2), "plank_base": Vector2i(2, 3), "nail_iron_base": Vector2i(1, 2), "leather_strip_base": Vector2i(1, 2),
	"cloth_base": Vector2i(2, 3), "ingot_iron_base": Vector2i(1, 1), "plank_hard": Vector2i(1, 2), "ingot_copper_base": Vector2i(1, 1),
	"ingot_steel_base": Vector2i(1, 1), "rune_shard": Vector2i(1, 1), "ring_iron": Vector2i(1, 1)}
const SILVER_COUNT := [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)]   ## per PlaceData.Difficulty
const SACK_ITEMS := {                  ## roba da poco: oggetto → [quanti, probabilità]
	"resources/res_fiber_base": [Vector2i(1, 2), 0.6], "resources/res_berry_base": [Vector2i(1, 2), 0.5], "resources/res_rope_base": [Vector2i(1, 1), 0.25],
	"consumables/con_salve_base": [Vector2i(1, 1), 0.15]}


## Dov'è arrivato chi gioca adesso. Senza partita (prove di una terra sola) è l'inizio.
static func now() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var out := {level = 1, kings = 0, best = {}, made = {}}
	var progress := tree.root.get_node_or_null(^"Progress")
	if progress:
		out.level = progress.level
		out.kings = progress.kings.size()
		for key: String in progress.firsts:
			if key.begins_with("made:"):
				out.made[StringName(key.trim_prefix("made:"))] = true
	var player := tree.get_first_node_in_group(&"player")
	if player:
		var mine: Array = player.equipment.worn.values()
		for slot in player.inventory.slots:
			mine.append(slot.item)
		for item: ItemData in mine:
			if item and item.can_wear():
				out.best[item.slot] = maxi(out.best.get(item.slot, 0), item.power)
	return out


## Il contenuto di un baule: {items = {oggetto: quanti}, worn = {oggetto: quota già consumata}}. Mai vuoto.
static func contents(kind: Kind, props: ZoneProps, ring: int, reach: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := {items = {}, worn = {}}
	if kind == Kind.SACK:
		for path: String in SACK_ITEMS:
			if rng.randf() < SACK_ITEMS[path][1]:
				_put(out.items, load("res://data/items/%s.tres" % path), SACK_ITEMS[path][0], rng)
		if out.items.is_empty():
			_put(out.items, load("res://data/items/resources/res_fiber_base.tres"), Vector2i(2, 3), rng)
		return out
	var rich := kind != Kind.SIMPLE and not props.rich_items.is_empty()
	out.items = ZoneProps.roll(rng, props.rich_items, props.rich_counts, props.rich_odds) if rich \
			else ZoneProps.roll(rng, props.chest_items, props.chest_counts, props.chest_odds)
	if rng.randf() < FIND_WANTED[kind]:
		var item := wanted(props.needed_items, reach, rng)
		if item:
			_put(out.items, item, WANTED[item.id.trim_prefix("res_")], rng)
	var gear: ItemData = find_gear(ring, reach, rng) if rng.randf() < FIND_GEAR[kind] else null
	if gear:
		out.items[gear] = 1
		if gear.wears_out():
			out.worn[gear] = rng.randf_range(WORN.x, WORN.y)
	elif kind == Kind.GOOD:            # il baule buono vale sempre il viaggio
		_put(out.items, SILVER, SILVER_COUNT[ring], rng)
	if out.items.is_empty() and not props.chest_items.is_empty():
		out.items[props.chest_items[0]] = maxi(props.chest_counts[0].y, 1)
	return out


static func _put(items: Dictionary, item: ItemData, count: Vector2i, rng: RandomNumberGenerator) -> void:
	items[item] = items.get(item, 0) + rng.randi_range(count.x, count.y)


## Il grado di equipaggiamento a portata di chi gioca, in quell'anello di terre (una terra verde non dà mai roba rara).
static func tier_of(ring: int, reach: Dictionary) -> int:
	var tier := 0
	for t in TIER_LEVEL.size():
		if reach.level >= TIER_LEVEL[t] and reach.kings >= TIER_KINGS[t] and t <= maxi(ring, 1) + 1:
			tier = t
	return tier


## Un pezzo d'equipaggiamento già pronto; null = niente che valga la pena.
static func find_gear(ring: int, reach: Dictionary, rng: RandomNumberGenerator) -> ItemData:
	var top := tier_of(ring, reach)
	var tier := top if top <= 1 or rng.randf() < SAME_TIER else top - 1   # del primo grado non c'è un «prima» che serva
	var found := gear_of(tier, reach)
	if found.is_empty():
		return null
	var wear := minf(1.0, WEAR_SETS / TIER_WEAR[tier].size())
	var afar := 1.0 / maxi(found.filter(_from_afar).size(), 1)      # arco e bastone si dividono un posto: chi non è mago né cacciatore non ne trova il doppio
	var weights := PackedFloat32Array(found.map(func(item: ItemData) -> float: return wear if item.can_wear() else (afar if _from_afar(item) else 1.0)))
	return found[rng.rand_weighted(weights)]


static func _from_afar(item: ItemData) -> bool:
	return item.bow != null or item.staff != null


## Tutto quello che quel grado può dare a chi è arrivato lì.
static func gear_of(tier: int, reach: Dictionary) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for path: String in GEAR[tier]:
		var item: ItemData = load("res://data/items/%s.tres" % path)
		if _open(item, reach):
			out.append(item)
	for outfit: String in TIER_WEAR[tier]:
		for piece: String in WEAR:
			var item: ItemData = load("res://data/items/wear/wear_%s_%s.tres" % [piece, outfit])
			if item.power > reach.best.get(item.slot, 0) and not reach.made.has(item.id) and _open(item, reach):
				out.append(item)
	return out


## Saprebbe già farselo, o non si fa (una scheggia): un baule non anticipa mai una ricetta.
static func _open(item: ItemData, reach: Dictionary) -> bool:
	var ways := RecipeBook.making(item)
	return ways.is_empty() or ways.any(func(r: RecipeData) -> bool: return r.level <= reach.level)


## Un materiale, tra quelli che la terra dà (`from`), che serve a qualcosa che il giocatore può fare e non ha ancora fatto: più
## cose lo chiedono, più è facile che esca. Le ricette più recenti contano di più. null = qui non c'è niente che gli manca.
static func wanted(from: Array[ItemData], reach: Dictionary, rng: RandomNumberGenerator) -> ItemData:
	var weights := {}
	for recipe in RecipeBook.by_hand():
		if recipe.level > reach.level or recipe.level < reach.level - 8 or reach.made.has(recipe.result.id):
			continue
		for item: ItemData in recipe.ingredients:
			if item in from and _open(item, reach):
				weights[item] = weights.get(item, 0) + 1 + maxi(recipe.level - reach.level + 4, 0)
	var total := 0
	for item: ItemData in weights:
		total += weights[item]
	if total == 0:
		return null
	var at := rng.randi() % total
	for item: ItemData in weights:
		at -= weights[item]
		if at < 0:
			return item
	return null
