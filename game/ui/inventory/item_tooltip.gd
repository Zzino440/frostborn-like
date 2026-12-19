class_name ItemTooltip
extends PanelContainer
## Scheda dell'oggetto che appare tenendo premuta una casella (docs/ui.md → «Scheda dell'oggetto»):
## nome nel colore della rarità, rarità e tipo, descrizione e numeri utili. Resta finché il dito è giù.

const RARITY_NAMES := { ItemData.Rarity.COMMON: "Comune", ItemData.Rarity.UNCOMMON: "Non comune", ItemData.Rarity.RARE: "Raro", ItemData.Rarity.EPIC: "Epico" }
const KIND_NAMES := { ItemData.Kind.RESOURCE: "Materiale", ItemData.Kind.TOOL: "Attrezzo", ItemData.Kind.WEAPON: "Arma", ItemData.Kind.WEAR: "Da indossare" }
const WIDTH := 300.0
const GAP := 10.0                       ## distanza dalla casella

var _name := Label.new()
var _sub := Label.new()
var _desc := Label.new()
var _stats := Label.new()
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
	_name.add_theme_font_size_override(&"font_size", 20)
	_sub.theme_type_variation = &"DimLabel"
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_font_size_override(&"font_size", 16)
	_stats.theme_type_variation = &"NameLabel"
	_stats.add_theme_font_size_override(&"font_size", 16)
	for label: Label in [_name, _sub, _desc, _stats]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label)


## Mostra la scheda di `item` accanto a `slot`: a destra se c'è spazio, se no a sinistra; dentro lo schermo.
func show_for(item: ItemData, slot: Control) -> void:
	_name.text = item.display_name
	if item.rarity == ItemData.Rarity.COMMON:
		_name.remove_theme_color_override(&"font_color")
	else:
		var key: StringName = ItemSlot.RARITY_KEYS[item.rarity]
		_name.add_theme_color_override(&"font_color", get_theme_color(StringName(key + "_line"), &"Rarity").lightened(0.25))
	_sub.text = "%s · %s" % [RARITY_NAMES[item.rarity], KIND_NAMES[item.kind]]
	_desc.text = item.description
	_desc.visible = item.description != ""
	_stats.text = "\n".join(_stat_lines(item))
	_stats.visible = _stats.text != ""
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
	var x := r.end.x + GAP if r.end.x + GAP + size.x <= screen.x else r.position.x - GAP - size.x
	var y := clampf(r.position.y, 8.0, screen.y - size.y - 8.0)
	global_position = Vector2(x, y)
	modulate.a = 1.0


func _stat_lines(item: ItemData) -> PackedStringArray:
	var lines := PackedStringArray()
	if item.attack:
		lines.append("Danno %d" % roundi(item.attack.damage))
	if item.tool_family != ItemData.ToolFamily.NONE:
		lines.append("Livello %d" % item.tool_tier)
	for m in item.modifiers:
		if m.stat == StatModifier.Stat.DEFENSE:
			lines.append("Difesa +%d" % roundi(m.value))
		elif m.stat == StatModifier.Stat.DAMAGE_REDUCTION:
			lines.append("Riduzione +%d%%" % roundi(m.value * 100.0))
	if item.heal > 0.0:
		lines.append("Cura %d" % roundi(item.heal))
	if item.bag_size > 0:
		lines.append("Zaino da %d caselle" % item.bag_size)
	if item.max_stack > 1:
		lines.append("Pila fino a %d" % item.max_stack)
	return lines
