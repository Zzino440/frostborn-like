class_name ItemTooltip
extends PanelContainer
## Scheda dell'oggetto che appare tenendo premuta una casella (docs/ui.md → «Scheda dell'oggetto»):
## nome nel colore della rarità, rarità e tipo, descrizione, numeri utili col confronto con quello che si ha addosso (verde =
## meglio, rosso = peggio), a cosa serve e dove si trova. Resta finché il dito è giù. `show_text`: la stessa per una cosa che non è
## un oggetto (le tacche di una terra).

const RARITY_NAMES := { ItemData.Rarity.COMMON: "Comune", ItemData.Rarity.UNCOMMON: "Non comune", ItemData.Rarity.RARE: "Raro", ItemData.Rarity.EPIC: "Epico" }
const KIND_NAMES := { ItemData.Kind.RESOURCE: "Materiale", ItemData.Kind.TOOL: "Attrezzo", ItemData.Kind.WEAPON: "Arma", ItemData.Kind.WEAR: "Da indossare" }
const BETTER := Color("9cc27a")
const WORSE := Color("e0705a")
const WIDTH := 330.0
const GAP := 10.0                       ## distanza dalla casella
const HAND := 110.0                     ## e quando deve stare per forza a destra, accanto alla mano

static var wearer: Node                 ## il PG: con lui si confrontano armi e vestiti (lo dice lo Zaino)

var _name := Label.new()
var _sub := Label.new()
var _desc := Label.new()
var _stats := GridContainer.new()       ## nome, numero, differenza con quello addosso
var _kind: Array[Label] = [Label.new(), Label.new(), Label.new()]   ## tipo di armatura: quanti capi, cosa danno 3 e 5
var _uses := Label.new()
var _found := Label.new()
var _shown := 0                         ## conta le aperture: scarta la misura di una scheda già sostituita


func _init() -> void:
	theme_type_variation = &"DetailPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	custom_minimum_size.x = WIDTH
	visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_name.theme_type_variation = &"NameLabel"
	_name.add_theme_font_size_override(&"font_size", 24)
	_sub.theme_type_variation = &"DimLabel"
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_font_size_override(&"font_size", 19)
	_stats.columns = 3
	_stats.add_theme_constant_override(&"h_separation", 14)
	_stats.add_theme_constant_override(&"v_separation", 0)
	for label: Label in _kind + [_uses, _found]:
		label.theme_type_variation = &"DimLabel"
		label.add_theme_font_size_override(&"font_size", 19)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for part: Control in [_name, _sub, _desc, _stats] + _kind + [_uses, _found]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(part)


func show_for(item: ItemData, slot: Control) -> void:
	_name.text = item.display_name
	if item.rarity == ItemData.Rarity.COMMON:
		_name.remove_theme_color_override(&"font_color")
	else:
		var key: StringName = ItemSlot.RARITY_KEYS[item.rarity]
		_name.add_theme_color_override(&"font_color", get_theme_color(StringName(key + "_line"), &"Rarity").lightened(0.25))
	_sub.text = "%s · %s" % [RARITY_NAMES[item.rarity], kind_name(item)]
	_desc.text = item.description
	_desc.visible = item.description != ""
	_fill_stats(item)
	_fill_kind(item)
	var uses := ItemUses.text(item)
	_uses.text = "Serve per: %s" % uses
	_uses.visible = uses != ""
	_found.text = "Si trova: %s" % item.found
	_found.visible = item.found != ""
	_put_beside(slot)


func show_text(title: String, sub: String, text: String, slot: Control) -> void:
	_name.text = title
	_name.remove_theme_color_override(&"font_color")
	_sub.text = sub
	_desc.text = text
	_desc.show()
	for part: Control in [_stats] + _kind + [_uses, _found]:
		part.hide()
	_put_beside(slot)


## Accanto a `slot`, dove non c'è la mano: a sinistra, e cresce verso l'alto (il dito e il palmo coprono destra e sotto). Se a
## sinistra non ci sta, a destra ma tutta sopra la casella; se nemmeno sopra ci sta, a destra ma più in là della mano.
func _put_beside(slot: Control) -> void:
	size = Vector2(WIDTH, 0)
	reset_size()
	_shown += 1
	var token := _shown
	modulate.a = 0.0                                 # invisibile finché non è misurata e al suo posto: niente salto
	show()
	await get_tree().process_frame                   # misura vera dopo l'a capo
	if token != _shown or not visible:               # già chiusa o riaperta su un'altra casella
		return
	reset_size()                                     # riprende l'altezza giusta: prima dell'a capo la descrizione era una parola per riga
	var r := slot.get_global_rect()
	var screen := get_viewport_rect().size
	var left := r.position.x - GAP - size.x >= 8.0
	var above := r.position.y - GAP - size.y >= 8.0
	var x := r.position.x - GAP - size.x if left else minf(r.end.x + (GAP if above else HAND), screen.x - size.x - 8.0)
	var y := clampf((r.end.y if left else r.position.y - GAP) - size.y, 8.0, screen.y - size.y - 8.0)
	global_position = Vector2(x, y)
	modulate.a = 1.0


## Cos'è, a parole: i consumabili non sono «materiali».
static func kind_name(item: ItemData) -> String:
	if item.is_furniture():
		return "Arredo"
	if item.bag_size > 0:
		return "Zaino"
	if item.can_use():
		return "Cibo" if item.is_food else "Cura"
	return KIND_NAMES[item.kind]


## «Guerriero 3/5» e cosa dà: accese le righe che valgono già, coi capi addosso adesso.
func _fill_kind(item: ItemData) -> void:
	var shown := item.armor != ItemData.Armor.NONE and is_instance_valid(wearer)
	for label in _kind:
		label.visible = shown
	if not shown:
		return
	var pieces := ArmorKind.count(wearer.equipment, item.armor)
	var words := ArmorKind.words(item.armor)
	_kind[0].text = ArmorKind.tally(wearer.equipment, item.armor)
	_kind[1].text = words[0]
	_kind[2].text = words[1]
	for i in 2:
		if pieces >= [ArmorKind.SOME, ArmorKind.FULL][i]:
			_kind[i + 1].add_theme_color_override(&"font_color", BETTER)
		else:
			_kind[i + 1].remove_theme_color_override(&"font_color")


func _fill_stats(item: ItemData) -> void:
	for child in _stats.get_children():
		_stats.remove_child(child)
		child.queue_free()
	var rows := _rows(item)
	var other := compared(item)
	var others := _rows(other) if other else {}
	for title: String in others:           # quello addosso ha qualcosa che questo non dà
		if not rows.has(title):
			rows[title] = [0.0, others[title][1]]
	for title: String in rows:
		var row: Array = rows[title]
		var name_label := _cell(title, &"DimLabel")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cell(row[1] % _shown_number(row), &"NameLabel")
		var change: float = row[0] - (others[title][0] if others.has(title) else 0.0) if other else 0.0
		var diff := _cell("" if is_zero_approx(change) else ("+" if change > 0.0 else "") + row[1] % _shown_number([change, row[1]]), &"NameLabel")
		diff.add_theme_color_override(&"font_color", BETTER if change > 0.0 else WORSE)
	_stats.visible = not rows.is_empty()


func _cell(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.add_theme_font_size_override(&"font_size", 19)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.add_child(label)
	return label


static func _shown_number(row: Array) -> int:
	return roundi(row[0] * 100.0) if row[1].ends_with("%%") else roundi(row[0])


## Quello che si porta adesso allo stesso posto; null = posto vuoto, o oggetto che non si porta.
static func in_use(item: ItemData) -> ItemData:
	if not is_instance_valid(wearer):
		return null
	if item.can_wear():
		return wearer.equipment.get_item(item.slot)
	return wearer.held if item.can_equip() and wearer.held and wearer.held.can_equip() else null


## Quello che si porta adesso allo stesso posto, da confrontare; null se è lo stesso o non si confronta.
static func compared(item: ItemData) -> ItemData:
	var now := in_use(item)
	return now if now != item else null


## Più Forza di quello che si porta adesso, o uno zaino più grande: la freccia sulle caselle (ItemSlot.show_better). Gli attrezzi mai.
static func is_better(item: ItemData) -> bool:
	if item == null or not is_instance_valid(wearer) or not (item.can_wear() or item.can_equip()):
		return false
	var now := in_use(item)
	return item.power > (now.power if now else 0) or item.bag_size > (now.bag_size if now else 0)


## Numeri utili: nome → [valore, forma].
static func _rows(item: ItemData) -> Dictionary:
	var rows := {}
	if item.power > 0:
		rows["Forza"] = [item.power, "%d"]
	if item.attack:
		rows["Danno"] = [item.attack.damage, "%d"]
	if item.tool_family != ItemData.ToolFamily.NONE:
		rows["Gradino"] = [item.tool_tier, "%d"]
	for m in item.modifiers + item.buffs:
		var label: Array = StatModifier.LABELS[m.stat]
		rows[label[0]] = [m.value, "%d%%" if label[1] else "%d"]
	if item.heal > 0.0:
		rows["Cura"] = [item.heal, "%%d in %d s" % item.heal_time if item.heal_time > 0.0 else "%d"]
	if item.buff_time > 0.0 and not item.buffs.is_empty():
		var saga := (Engine.get_main_loop() as SceneTree).root.get_node(^"Saga")   # per nome: le prove compilano questo script prima degli autoload
		rows["Durata in minuti"] = [saga.feats.buff_time(item) / 60.0, "%d"]
	if item.bag_size > 0:
		rows["Caselle dello zaino"] = [item.bag_size, "%d"]
	if item.durability > 0:
		rows["Colpi che regge" if item.can_wear() else "Usi"] = [item.durability, "%d"]
	return rows
