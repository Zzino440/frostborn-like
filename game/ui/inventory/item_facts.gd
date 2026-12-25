class_name ItemFacts
## I numeri di un pezzo in targhette («Forza 5 » 9»), per la scheda del Crafting e quella dello Zaino: azzurre quelle che
## migliorano rispetto al pezzo di adesso, rosse quelle che peggiorano.

const BETTER := Color("#8fd6f2")
const WORSE := Color("#e0705a")


## Riempie `box` coi numeri di `item`, confrontati con `old` (null = niente confronto). `bag_slots`: caselle dello
## zaino di adesso; `width` > 0: una riga sola, larga al massimo così.
static func show(box: Control, item: ItemData, old: ItemData, bag_slots := 0, width := 0.0) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	if item.armor != ItemData.Armor.NONE and is_instance_valid(ItemTooltip.wearer):
		_chip(box, ArmorKind.tally(ItemTooltip.wearer.equipment, item.armor))
	if item.power > 0:
		_add(box, "Forza", item.power, old.power if old else 0)
	if item.attack:
		_add(box, "Danno", item.attack.damage, old.attack.damage if old and old.attack else 0.0)
	for modifier in item.modifiers:
		var before := 0.0
		if old:
			for other in old.modifiers:
				before += other.value if other.stat == modifier.stat else 0.0
		var label: Array = StatModifier.LABELS[modifier.stat]
		_add(box, label[0], modifier.value * (100.0 if label[1] else 1.0), before * (100.0 if label[1] else 1.0), "%" if label[1] else "")
	if item.wears_out():   # un'arma ne dà, un vestito ne prende
		_add(box, "Regge" if item.can_wear() else "Colpi", item.durability, old.durability if old else 0, " colpi" if item.can_wear() else "")
	if item.heal > 0.0:
		_add(box, "Cura", item.heal, 0.0, " in %d s" % item.heal_time if item.heal_time > 0.0 else "")
	if item.bag_size > 0:
		_add(box, "Caselle", item.bag_size, bag_slots)
	if width > 0.0:
		_fit(box, width)
	box.visible = box.get_child_count() > 0


## Una riga sola: le targhette che non ci stanno si saltano, i numeri interi sono nella scheda a pressione lunga.
static func _fit(box: Control, width: float) -> void:
	var gap := box.get_theme_constant(&"separation")
	var used := float(-gap)
	for chip: Label in box.get_children():
		chip.text = chip.text.replace("Riduzione danni", "Riduzione").replace("Recupero urli e mosse", "Recupero")
		var needed := chip.get_minimum_size().x + gap
		chip.visible = used + needed <= width
		used += needed if chip.visible else 0.0


static func _add(box: Control, label: String, value: float, before: float, unit := "") -> void:
	var changed := before > 0.0 and not is_equal_approx(before, value)
	var chip := _chip(box, "%s %s%s%s" % [label, "%s » " % _number(before) if changed else "", _number(value), unit])
	if changed:
		chip.add_theme_color_override(&"font_color", BETTER if value > before else WORSE)


static func _chip(box: Control, text: String) -> Label:
	var chip := Label.new()
	chip.text = text
	chip.theme_type_variation = &"FactLabel"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(chip)
	return chip


static func _number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value).replace(".", ",")
