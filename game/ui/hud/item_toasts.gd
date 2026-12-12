class_name ItemToasts
extends VBoxContainer
## Notifiche «oggetto ricevuto» in alto al centro dell'HUD, sopra i pannelli (docs/ui.md → "Notifica di creazione"):
## icona dell'oggetto, scritta piccola (es. «Creato»), nome e «×N» in ambra (variante Toast del tema).
## Compare (dissolvenza e un piccolo ingrandimento), resta HOLD s, svanisce; al massimo MAX insieme, la più vecchia
## se ne va subito. Non prende i tocchi. La chiama chi sa cosa è successo (Crafting a creazione finita; più avanti
## raccolta e bottino), non ogni aggiunta allo zaino: anche togliersi un vestito aggiunge allo zaino.

const MAX := 3
const HOLD := 2.0      ## secondi a schermo, dopo la comparsa
const SHOW := 0.2
const FADE := 0.35


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_item(item: ItemData, quantity: int, caption: String) -> void:
	if get_child_count() >= MAX:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var toast := PanelContainer.new()
	toast.theme_type_variation = &"Toast"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toast.custom_minimum_size.x = 200      # pila ordinata anche con nomi corti
	toast.resized.connect(func(): toast.pivot_offset = toast.size / 2)
	var row := _box(HBoxContainer.new(), 10)
	toast.add_child(row)
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(44, 44)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(slot)
	var text := _box(VBoxContainer.new(), -2)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	text.add_child(_label(caption, &"DimLabel"))
	var line := _box(HBoxContainer.new(), 6)
	text.add_child(line)
	line.add_child(_label(item.display_name, &"NameLabel"))
	line.add_child(_label("×%d" % quantity, &"AccentLabel"))
	add_child(toast)
	slot.show_item(item, 1, false)   # dentro l'albero: i colori della rarità vengono dal tema
	toast.modulate.a = 0.0
	toast.scale = Vector2(0.9, 0.9)
	var tween := toast.create_tween()
	tween.tween_property(toast, ^"modulate:a", 1.0, SHOW)
	tween.parallel().tween_property(toast, ^"scale", Vector2.ONE, SHOW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(HOLD)
	tween.tween_property(toast, ^"modulate:a", 0.0, FADE)
	tween.tween_callback(toast.queue_free)


func _box(box: BoxContainer, separation: int) -> BoxContainer:
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", separation)
	return box


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label
