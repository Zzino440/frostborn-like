class_name ItemToasts
extends VBoxContainer
## Notifiche «oggetto ricevuto» in alto al centro dell'HUD, sopra i pannelli (docs/ui.md → "Notifica di creazione"):
## icona dell'oggetto, scritta piccola («Creato», «Raccolto»), nome e quantità in ambra (variante Toast del tema).
## Compare (dissolvenza e un piccolo ingrandimento), resta HOLD s, svanisce; al massimo MAX insieme, la più vecchia
## se ne va subito. Stesso oggetto e stessa scritta mentre è a schermo = si somma lì («+2» → «+4»), sobbalza e
## riparte il tempo: tenendo premuto Raccogli resta una notifica sola. Non prende i tocchi.
## Presi insieme quattro oggetti diversi o più (`collect`: un «Prendi tutto»), i comuni stanno in un avviso solo, una fila di
## caselle, così se ne vedono sempre tre avvisi e nessun oggetto si perde. Un pezzo raro da indossare, da impugnare o da
## appendere (ItemData.is_treasure) ha il nome del suo colore, un riflesso che passa, resta PRIZE_HOLD s e non lo caccia nessuno: trovato
## o creato, non ripreso da un baule di casa o dal proprio sacco (`mark_found`).
## La chiama chi sa cosa è successo (Crafting a creazione finita, Player.gathered), non ogni aggiunta allo zaino:
## anche togliersi un vestito aggiunge allo zaino.

const MAX := 3
const HOLD := 2.0      ## secondi a schermo, dopo la comparsa
const PRIZE_HOLD := 3.2
const MANY := 4        ## tipi insieme da cui i comuni si raggruppano
const ROW := 6         ## caselle della fila; oltre, «+N»
const SWEEP := 0.7     ## durata del riflesso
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
	var prize := false   ## pezzo raro: resta di più e non si toglie per far posto


static var _beam: GradientTexture2D        ## il riflesso, uno per tutti

var _arriving: Dictionary[ItemData, int] = {}   ## presi in questo fotogramma
var _found: Dictionary[ItemData, bool] = {}     ## di quelli, bottino e prodotti: non roba già sua


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Oggetti raccolti o presi: quelli dello stesso fotogramma si mostrano insieme.
func collect(item: ItemData, quantity: int) -> void:
	if _arriving.is_empty():
		_show_arrived.call_deferred()
	_arriving[item] = _arriving.get(item, 0) + quantity


## È bottino o un prodotto (GameEvents.looted, produced): arriva subito dopo `collect`, nello stesso fotogramma.
func mark_found(item: ItemData, _quantity: int) -> void:
	_found[item] = true


## Pochi tipi: un avviso l'uno. Tanti: un avviso ai due più rari (mai ai comuni), gli altri tutti nella fila.
## I pezzi rari ancora a schermo tengono il loro posto: meno avvisi a parte, o caccerebbero la fila.
func _show_arrived() -> void:
	var here := _arriving
	_arriving = {}
	var found := _found
	_found = {}
	var items := here.keys()
	if items.size() >= MANY:
		items.sort_custom(func(a: ItemData, b: ItemData) -> bool:
			return [a.is_treasure(), a.rarity, here[a], a.id] > [b.is_treasure(), b.rarity, here[b], b.id])
		var held := get_children().filter(func(child: Node) -> bool: return (child as Toast).prize and not (child as Toast).item in items).size()
		var alone := items.slice(0, maxi(MAX - 1 - held, 0)).filter(func(item: ItemData) -> bool: return item.rarity != ItemData.Rarity.COMMON)
		_show_row(items.slice(alone.size()), here)
		items = alone
	for item: ItemData in items:
		show_item(item, here[item], "Raccolto", true, found.has(item))


func _show_row(items: Array, quantities: Dictionary[ItemData, int]) -> void:
	_make_space()
	var toast := _make(null, "Raccolto", " ")
	toast.text = "row"
	toast.slot.hide()
	var row := toast.amount.get_parent()
	row.get_child(0).hide()
	(row as BoxContainer).add_theme_constant_override(&"separation", 6)
	(row.get_parent() as BoxContainer).add_theme_constant_override(&"separation", 3)
	add_child(toast)
	for item: ItemData in items.slice(0, ROW):
		var slot := _slot()
		row.add_child(slot)
		slot.show_item(item, quantities[item], false)
	toast.quantity = maxi(items.size() - ROW, 0)
	toast.plus = true
	row.move_child(toast.amount, -1)
	toast.modulate.a = 0.0
	_play(toast)


## Una stazione ha finito: «Pronto · Fucina» e quanto c'è da ritirare. Se è già a schermo si aggiorna lì;
## `fresh` falso = lo si è appena detto: se non è più a schermo si tace.
func show_ready(title: String, item: ItemData, quantity: int, fresh := true) -> void:
	var caption := "Pronto · " + title
	for child in get_children():
		var old := child as Toast
		if old.item == item and old.caption == caption and not old.is_queued_for_deletion():
			old.quantity = quantity
			_play(old)
			return
	if fresh:
		show_item(item, quantity, caption)


## plus: quantità come «+N» (raccolta, si somma a vista) invece di «×N» (creazione). feast: è appena
## diventato suo; se è raro, il suo avviso è una festa.
func show_item(item: ItemData, quantity: int, caption: String, plus := false, feast := true) -> void:
	for child in get_children():
		var old := child as Toast
		if old.item == item and old.caption == caption and not old.is_queued_for_deletion():
			old.quantity += quantity
			_play(old)
			return
	_make_space()
	var toast := _make(item, caption)
	toast.quantity = quantity
	toast.plus = plus
	toast.prize = feast and item.is_treasure()
	add_child(toast)
	if toast.prize:
		_shine(toast)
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
	_make_space()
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
	_make_space()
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


## Posto per un avviso in più: va via il più vecchio, mai un pezzo raro (a meno che siano rari tutti e tre).
func _make_space() -> void:
	if get_child_count() < MAX:
		return
	var others := get_children().filter(func(child: Node) -> bool: return not (child as Toast).prize)
	var oldest: Node = others[0] if others else get_child(0)
	remove_child(oldest)
	oldest.queue_free()


## Pezzo raro: il nome del suo colore e un riflesso che passa una volta.
func _shine(toast: Toast) -> void:
	var key: StringName = ItemSlot.RARITY_KEYS[toast.item.rarity] + "_line"
	(toast.amount.get_parent().get_child(0) as Label).add_theme_color_override(&"font_color", get_theme_color(key, &"Rarity").lightened(0.25))
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(clip)
	var beam := TextureRect.new()
	beam.texture = _beam_texture()
	beam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beam.size = Vector2(90, 90)
	beam.position.x = -90.0
	clip.add_child(beam)
	var tween := toast.create_tween()
	tween.tween_interval(SHOW)
	tween.tween_method(func(t: float) -> void: beam.position = Vector2(lerpf(-90.0, clip.size.x, t), (clip.size.y - 90.0) * 0.5), 0.0, 1.0, SWEEP) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(clip.queue_free)


static func _beam_texture() -> Texture2D:
	if not _beam:
		_beam = GradientTexture2D.new()
		_beam.gradient = Gradient.new()
		_beam.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		_beam.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0)])
		_beam.width = 64
		_beam.height = 64
		_beam.fill_from = Vector2(0.2, 0.35)   # un po' di traverso, come la luce su una lama
		_beam.fill_to = Vector2(0.8, 0.65)
	return _beam


## (Ri)parte: scrive la quantità, compare (o sobbalza se c'era già), resta HOLD s e svanisce.
func _play(toast: Toast) -> void:
	toast.amount.text = "" if toast.quantity == 0 else ("+%d" if toast.plus else "×%d") % toast.quantity   # 0 = avviso
	if toast.tween:
		toast.tween.kill()
	toast.scale = Vector2(0.9, 0.9) if toast.modulate.a < 0.5 else Vector2(1.08, 1.08)
	toast.tween = toast.create_tween()
	toast.tween.tween_property(toast, ^"modulate:a", 1.0, SHOW)
	toast.tween.parallel().tween_property(toast, ^"scale", Vector2.ONE, SHOW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	toast.tween.tween_interval(PRIZE_HOLD if toast.prize else HOLD)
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
	var slot := _slot()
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


func _slot() -> ItemSlot:
	var slot := ItemSlot.new()
	slot.custom_minimum_size = Vector2(44, 44)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return slot


func _box(box: BoxContainer, separation: int) -> BoxContainer:
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", separation)
	return box


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label
