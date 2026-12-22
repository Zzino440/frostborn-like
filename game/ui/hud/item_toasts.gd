class_name ItemToasts
extends VBoxContainer
## Notifiche «oggetto ricevuto» in alto al centro dell'HUD, sopra i pannelli (docs/ui.md → "Notifica di creazione"):
## icona dell'oggetto, scritta piccola («Creato», «Raccolto»), nome e quantità in ambra (variante Toast del tema).
## Compare (dissolvenza e un piccolo ingrandimento), resta HOLD s, svanisce; al massimo MAX insieme, la più vecchia
## se ne va subito. Stesso oggetto e stessa scritta mentre è a schermo = si somma lì («+2» → «+4»), sobbalza e
## riparte il tempo: tenendo premuto Raccogli resta una notifica sola. Non prende i tocchi.
## La chiama chi sa cosa è successo (Crafting a creazione finita, Player.gathered), non ogni aggiunta allo zaino:
## anche togliersi un vestito aggiunge allo zaino.

const MAX := 3
const HOLD := 2.0      ## secondi a schermo, dopo la comparsa
const SHOW := 0.2
const FADE := 0.35


class Toast extends PanelContainer:
	var item: ItemData
	var caption := ""
	var quantity := 0
	var plus := false
	var text := ""        ## avvisi senza oggetto (show_message)
	var slot: ItemSlot
	var amount: Label
	var tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## plus: quantità come «+N» (raccolta, si somma a vista) invece di «×N» (creazione).
func show_item(item: ItemData, quantity: int, caption: String, plus := false) -> void:
	for child in get_children():
		var old := child as Toast
		if old.item == item and old.caption == caption and not old.is_queued_for_deletion():
			old.quantity += quantity
			_play(old)
			return
	if get_child_count() >= MAX:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var toast := _make(item, caption)
	toast.quantity = quantity
	toast.plus = plus
	add_child(toast)
	toast.slot.show_item(item, 1, false)   # dentro l'albero: i colori della rarità vengono dal tema
	toast.modulate.a = 0.0
	_play(toast)


## Avviso senza quantità (es. «Troppo duro» / «Serve un piccone migliore» con l'icona dell'attrezzo che si ha):
## lo stesso avviso mentre è a schermo sobbalza e riparte il tempo.
func show_notice(item: ItemData, caption: String, text: String) -> void:
	for child in get_children():
		var old := child as Toast
		if old.item == item and old.caption == caption and not old.is_queued_for_deletion():
			_play(old)
			return
	if get_child_count() >= MAX:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var toast := _make(item, caption, text)
	add_child(toast)
	toast.slot.show_item(item, 1, false)
	toast.modulate.a = 0.0
	_play(toast)


## Avviso senza oggetto (livello, obiettivo, stagione): icona facoltativa, scritta piccola e testo (GameEvents.notice). Lo
## stesso avviso mentre è a schermo sobbalza; testi diversi con la stessa scritta sono avvisi diversi. Senza testo («Zaino
## pieno») la scritta è l'unica riga, grande.
func show_message(icon: Texture2D, caption: String, text: String) -> void:
	for child in get_children():
		var old := child as Toast
		if old.item == null and old.caption == caption and old.text == text and not old.is_queued_for_deletion():
			_play(old)
			return
	if get_child_count() >= MAX:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var toast := _make(null, caption, text) if text else _make(null, "", caption)
	toast.caption = caption
	toast.text = text
	add_child(toast)
	toast.slot.show_item(null, 1, false)
	toast.slot.icon = icon                 # dopo show_item, che la azzera
	toast.slot.visible = icon != null
	if not icon:
		(toast.get_child(0) as BoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	toast.modulate.a = 0.0
	_play(toast)


## (Ri)parte: scrive la quantità, compare (o sobbalza se c'era già), resta HOLD s e svanisce.
func _play(toast: Toast) -> void:
	toast.amount.text = "" if toast.quantity == 0 else ("+%d" if toast.plus else "×%d") % toast.quantity   # 0 = avviso
	if toast.tween:
		toast.tween.kill()
	toast.scale = Vector2(0.9, 0.9) if toast.modulate.a < 0.5 else Vector2(1.08, 1.08)
	toast.tween = toast.create_tween()
	toast.tween.tween_property(toast, ^"modulate:a", 1.0, SHOW)
	toast.tween.parallel().tween_property(toast, ^"scale", Vector2.ONE, SHOW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	toast.tween.tween_interval(HOLD)
	toast.tween.tween_property(toast, ^"modulate:a", 0.0, FADE)
	toast.tween.tween_callback(toast.queue_free)


func _make(item: ItemData, caption: String, title := "") -> Toast:
	var toast := Toast.new()
	toast.item = item
	toast.caption = caption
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
	toast.slot = slot
	var text := _box(VBoxContainer.new(), -2)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	if caption:
		text.add_child(_label(caption, &"DimLabel"))
	var line := _box(HBoxContainer.new(), 6)
	text.add_child(line)
	line.add_child(_label(title if title else item.display_name, &"NameLabel"))
	toast.amount = _label("", &"AccentLabel")
	line.add_child(toast.amount)
	return toast


func _box(box: BoxContainer, separation: int) -> BoxContainer:
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", separation)
	return box


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label
